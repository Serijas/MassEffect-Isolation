# Draws the ship set: floors, walls, seats, holo monitors, furniture and lights.
# Needs Python with Pillow and numpy, and is run in the ME5 folder:
#
#   python Tools\draw_ship.py                    draws only what is still missing
#   python Tools\draw_ship.py pilot table_5      draws these pictures again, over what is there
#   python Tools\draw_ship.py everything         draws all of it again
#
# Whatever is in the files already stays, also what was painted by hand. Ship.dm says what
# each picture is for. In here, rows are counted from the top like in Aseprite.
import math, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, PngImagePlugin

def ramp(text): return [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in text.split()]
# From dark to bright.
METAL = ramp('#10161c #19222a #242f39 #31404b #415460 #587080 #8099a6 #b2c6cc')
SHELL = ramp('#1d2429 #39444a #566369 #77868b #9aa8ab #bccacb #dde7e6 #f6faf9')
STEEL = ramp('#121a24 #1c2937 #2a3c4f #3b546b #527089 #7291a8 #9dbaca #cfe2e8')
BROWN = ramp('#130e0c #211814 #32241d #473429 #5f4838 #7c614c #a08468 #c9b094')
CLOTH = ramp('#0f0e14 #191721 #252230 #343042 #474257 #5e5870 #7d778e #a7a2b2')
SLAB = ramp('#0e1114 #181c20 #23282d #30363c #3f464d #545d65 #727c85 #a1abb3')
HOLO = ramp('#5a1c06 #a83c0a #e8741a #ffa838 #ffdc8c')
INK = (9, 12, 16)

DIRS4 = ['S', 'N', 'E', 'W']
DIRS8 = DIRS4 + ['SE', 'SW', 'NE', 'NW']

# ---- Reading and writing .dmi. A picture is a list of frames[frame][direction].

def read_dmi(path):
    picture = Image.open(path)
    text = picture.text['Description']
    picture = picture.convert('RGBA')
    wide, high = int(re.search(r'width = (\d+)', text)[1]), int(re.search(r'height = (\d+)', text)[1])
    states, number, columns = {}, 0, picture.width // wide
    for part in text.split('state = ')[1:]:
        name = re.match(r'"(.*?)"', part)[1]
        dirs, frames = int(re.search(r'dirs = (\d+)', part)[1]), int(re.search(r'frames = (\d+)', part)[1])
        delay = re.search(r'delay = ([\d.,]+)', part)
        shots = []
        for _ in range(frames):
            shot = []
            for _ in range(dirs):
                x, y = number % columns * wide, number // columns * high
                shot.append(np.array(picture.crop((x, y, x + wide, y + high))))
                number += 1
            shots.append(shot)
        states[name] = (shots, [float(d) for d in delay[1].split(',')] if delay else None)
    return states

def write_dmi(path, states, wide, high):
    pictures = [d for name in states for shot in states[name][0] for d in shot]
    columns = max(1, math.ceil(math.sqrt(len(pictures) * high / wide)))
    sheet = Image.new('RGBA', (columns * wide, -(-len(pictures) // columns) * high))
    for i, one in enumerate(pictures):
        sheet.paste(Image.fromarray(one), (i % columns * wide, i // columns * high))
    text = '# BEGIN DMI\nversion = 4.0\n\twidth = %d\n\theight = %d\n' % (wide, high)
    for name, (shots, delays) in states.items():
        text += 'state = "%s"\n\tdirs = %d\n\tframes = %d\n' % (name, len(shots[0]), len(shots))
        if delays:
            text += '\tdelay = %s\n' % ','.join('%g' % d for d in delays)
    info = PngImagePlugin.PngInfo()
    info.add_text('Description', text + '# END DMI\n', zip=True)
    sheet.save(path, 'PNG', pnginfo=info)

FILES = {}
def add(file, name, frames, size, delays=None):
    """frames: one picture, a list of directions, or with delays a list of frames of those."""
    if not isinstance(frames, list):
        frames = [frames]
    if not delays:
        frames = [frames]
    frames = [f if isinstance(f, list) else [f] for f in frames]
    FILES.setdefault(file, (size, {}))[1][name] = ([[np.array(p.im if isinstance(p, Pad) else p) for p in f] for f in frames], delays)

# ---- The pencil

class Pad:
    def __init__(self, wide=64, high=128):
        self.im = Image.new('RGBA', (wide, high))
        self.wide, self.high = wide, high

    def mask(self, kind, place):
        m = Image.new('L', (self.wide, self.high))
        d = ImageDraw.Draw(m)
        if kind == 'poly': d.polygon(place, fill=255)
        elif kind == 'oval': d.ellipse(place, fill=255)
        elif kind == 'round': d.rounded_rectangle(place[0], place[1], fill=255)
        else: d.rectangle(place, fill=255)
        return np.array(m) > 0

    # A solid piece: a color for its middle, one step brighter where light from above and
    # from the left hits its edge, one darker at the other edges, and a dark outline.
    def solid(self, m, colors, tone, outline=True, fall=0, edge=1):
        a = np.array(self.im)
        if outline:
            g = m.copy()
            g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]
            a[g & ~m] = INK + (255,)
        rows = np.nonzero(m.any(1))[0]
        if not len(rows): return m
        tones = np.full(m.shape, tone)
        if fall:
            # Darker towards the bottom, in flat steps.
            y = (np.arange(self.high) - rows[0]) / max(1, rows[-1] - rows[0])
            tones -= np.clip((y * (fall + 1)).astype(int), 0, fall)[:, None]
        def moved(dy, dx):
            s = np.zeros_like(m)
            h, w = m.shape
            s[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = m[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
            return s
        if edge:
            tones[m & ~moved(-1, 0)] -= edge
            tones[m & ~moved(0, -1)] -= edge
            tones[m & ~moved(0, 1)] += edge
            tones[m & ~moved(1, 0)] += edge + 1
        table = np.array([c + (255,) for c in colors], np.uint8)
        a[m] = table[np.clip(tones, 0, len(colors) - 1)][m]
        self.im = Image.fromarray(a)
        return m

    def poly(self, points, colors, tone, **more): return self.solid(self.mask('poly', points), colors, tone, **more)
    def box(self, place, colors, tone, **more): return self.solid(self.mask('box', place), colors, tone, **more)
    def oval(self, place, colors, tone, **more): return self.solid(self.mask('oval', place), colors, tone, **more)
    def rounded(self, place, radius, colors, tone, **more): return self.solid(self.mask('round', (place, radius)), colors, tone, **more)

    def line(self, points, color, width=1):
        ImageDraw.Draw(self.im).line(points, fill=tuple(color) + ((255,) if len(color) == 3 else ()), width=width)
    def fill(self, place, color):
        ImageDraw.Draw(self.im).rectangle(place, fill=tuple(color) + ((255,) if len(color) == 3 else ()))
    # Half transparent, on top of what is there.
    def glaze(self, m, color):
        layer = np.zeros((self.high, self.wide, 4), np.uint8)
        layer[m] = color
        self.im = Image.alpha_composite(self.im, Image.fromarray(layer))
    def lay(self, other):
        self.im = Image.alpha_composite(self.im, other.im)
        return self
    def flipped(self):
        p = Pad(self.wide, self.high)
        p.im = self.im.transpose(Image.FLIP_LEFT_RIGHT)
        return p
    def only(self, m):
        a = np.array(self.im); a[~m] = 0
        self.im = Image.fromarray(a)
        return self

# ==== Floors

def plate(d, x0, y0, x1, y1):
    """One sunken plate in its bright frame."""
    d.fill((x0, y0, x1, y1), METAL[3])
    d.line([(x0, y1), (x1, y1), (x1, y0)], METAL[1])
    d.line([(x0, y1), (x0, y0), (x1, y0)], METAL[4])
    d.fill((x0 + 2, y0 + 2, x1 - 2, y1 - 2), INK)
    d.fill((x0 + 3, y0 + 3, x1 - 3, y1 - 3), METAL[2])
    d.line([(x0 + 3, y1 - 3), (x1 - 3, y1 - 3)], METAL[3])
    # Two worn corners, so a large floor does not look like graph paper.
    d.line([(x0 + 5, y0 + 5), (x0 + 9, y0 + 5)], METAL[3])
    d.line([(x1 - 9, y1 - 6), (x1 - 5, y1 - 6)], METAL[1])

def floors():
    size = (64, 64)
    def one(*plates):
        p = Pad(64, 64)
        for place in plates: plate(p, *place)
        return p
    add('ShipFloors.dmi', 'tiled', one((0, 0, 63, 63)), size)
    add('ShipFloors.dmi', 'tiled_long', one((0, 0, 63, 31), (0, 32, 63, 63)), size)
    add('ShipFloors.dmi', 'tiled_wide', one((0, 0, 31, 63), (32, 0, 63, 63)), size)
    p = Pad(64, 64)
    p.fill((0, 0, 63, 63), METAL[1])
    for x in range(4):
        for y in range(4):
            q = (x * 16, y * 16)
            p.fill((q[0], q[1], q[0] + 14, q[1] + 14), METAL[2])
            p.line([(q[0], q[1] + 14), (q[0], q[1]), (q[0] + 14, q[1])], METAL[3])
    add('ShipFloors.dmi', 'tiled_small', p, size)
    p = Pad(64, 64)
    plate(p, 0, 0, 63, 63)
    p.fill((4, 4, 59, 59), INK)
    for y in range(5, 59, 5):
        p.fill((5, y, 58, y + 2), METAL[2])
        p.line([(5, y), (58, y)], METAL[4])
    p.fill((30, 4, 33, 59), METAL[3]); p.line([(30, 4), (30, 59)], METAL[4]); p.line([(33, 4), (33, 59)], METAL[1])
    add('ShipFloors.dmi', 'grate_long', p, size)
    q = Pad(64, 64); q.im = p.im.transpose(Image.TRANSPOSE)
    add('ShipFloors.dmi', 'grate_wide', q, size)
    # Slate: 4 x 4 tiles that fit together without a seam. The waves have whole periods in
    # 256 pixels, stretched sideways like split stone.
    rn = np.random.default_rng(2206)
    y, x = np.mgrid[0:256, 0:256] / 256 * 2 * math.pi
    height = np.zeros((256, 256))
    for _ in range(60):
        a, b = rn.integers(-3, 4), rn.integers(1, 8)
        height += np.sin(a * x + b * y + rn.random() * 7 + np.sin(x + rn.random() * 6)) / (1 + abs(a) + b * .6)
    height = (height - height.mean()) / height.std()
    base = np.array(METAL[2], float) * .5 + np.array(METAL[3], float) * .5
    # Soft steps that melt into each other, and a few short, faint scratches along the stone.
    stone = base + (np.round(np.clip(height, -2, 2) * 2 + (rn.random((256, 256)) - .5) * .9) * 1.6)[..., None]
    for _ in range(90):
        cx, cy, long = int(rn.integers(256)), int(rn.integers(256)), int(rn.integers(4, 16))
        for i in range(long): stone[(cy + i // 9) % 256, (cx + i) % 256] += float(rn.choice([5, 6, -6]))
    stone = np.dstack([np.clip(stone, 0, 255), np.full((256, 256), 255)]).astype(np.uint8)
    for i in range(16):
        cx, cy = i % 4 * 64, i // 4 * 64
        add('ShipFloors.dmi', 'slate%d' % i, stone[cy:cy + 64, cx:cx + 64], size)

# ==== Walls. Every piece is one tile of 64 x 64 and fits to all others on every side.

SPARE = 16      # Drawn this far beyond the tile and cut off, so nothing has an edge at the seams.

def back(high=64):
    """The dark panels behind everything."""
    p = Pad(64, high + 2 * SPARE)
    p.fill((0, 0, 63, high + 2 * SPARE), METAL[2])
    for y in range(SPARE - 32, high + 2 * SPARE, 32):
        p.line([(0, y - 1), (63, y - 1)], METAL[1]); p.line([(0, y), (63, y)], METAL[3])
    return p

def cut(p, part=0):
    """The tile without the spare rows."""
    q = Pad(64, 64)
    q.im = p.im.crop((0, SPARE + part * 64, 64, SPARE + part * 64 + 64))
    return q

def bends(p, m, path, tones):
    """Each bend of a pillar catches the light differently."""
    a = np.array(p.im)
    for (y0, x0), (y1, x1) in zip(path, path[1:]):
        if x0 == x1: continue
        part = np.zeros_like(m); part[y0 + 1:y1] = True
        a[part & m & (a[..., :3] == METAL[4]).all(-1)] = METAL[tones[1 if x1 > x0 else -1]] + (255,)
    p.im = Image.fromarray(a)

# What is at the two ends of a pillar, first the upper one: "c" closed, nothing goes on there,
# "s" the same kind goes on, "j" another kind goes on. All kinds are equal where "j" meets "j".
ENDS = [a + b for a in 'csj' for b in 'csj']

# Every slope is exactly 45 degrees, one pixel to the side for each row (Serijas, 30 December):
# a bend is as many rows long as it goes to the side.
def pillar_path(ends, closed, other, far):
    """(row, place) of every bend, from the top to the bottom. The lower half mirrors the upper."""
    def half(end, long):
        """From the end of the tile to its middle, rows counted from that end."""
        if end == 's': return [(-SPARE, far)]
        place = closed if end == 'c' else other
        start = 20 if long else 10 if abs(place - far) > 12 else 14
        return [(5 if end == 'c' else -SPARE, place), (start, place), (start + abs(place - far), far)]
    path = half(ends[0], ends[1] == 's') + [(63 - y, x) for y, x in reversed(half(ends[1], ends[0] == 's'))]
    return [(y + SPARE, x) for y, x in path]

def places(path):
    """The place in every row, row by row, so no line drawing rounds anything."""
    rows = {}
    for (y0, x0), (y1, x1) in zip(path, path[1:]):
        step = (x1 > x0) - (x1 < x0)
        for y in range(y0, y1 + 1): rows[y] = x0 + step * (y - y0)
    return rows

def rows_mask(p, rows):
    """rows: for each row the first and the last pixel."""
    m = np.zeros((p.high, p.wide), bool)
    for y, (x0, x1) in rows.items(): m[y, x0:x1 + 1] = True
    return m

def caps(p, ends, left, right):
    """The bracket at a closed end, 4 pixels away from the edge of the tile."""
    if ends[0] == 'c': p.box((left - 2, SPARE + 4, right + 2, SPARE + 9), METAL, 5)
    if ends[1] == 'c': p.box((left - 2, SPARE + 54, right + 2, SPARE + 59), METAL, 4)

def bolts(ends, middle):
    return [y + SPARE for y in ([middle] if 's' not in ends else [y for y, end in ((10, 0), (52, 1)) if ends[end] == 's'])]

def before_wall(p, free):
    """The wall behind a pillar. free: the side without one, 'left', 'right' or 'both'."""
    if free == 'both': return p
    wall = np.array(back().im)
    drawn = np.array(p.im)[..., 3] > 0
    rows = np.nonzero(drawn.any(1))[0]
    for y in range(p.high):
        # Above and below a closed end, the wall is as long as the bracket.
        x = np.nonzero(drawn[min(max(y, rows[0] + 1), rows[-1] - 1)])[0]
        if free == 'left': wall[y, :x[0]] = 0
        if free == 'right': wall[y, x[-1] + 1:] = 0
    q = Pad(p.wide, p.high)
    q.im = Image.fromarray(wall)
    return q.lay(p)

# No shadows on the wall behind a pillar (Serijas, 30 December): they jumped from one side to the
# other where different kinds meet. Light always comes from the left, also on the right kind.
def zigzag(ends, right=False, free=None):
    """Bends to the left or to the right. Only the shape is mirrored, not the light."""
    p = Pad(64, 64 + 2 * SPARE)
    path, wide = pillar_path(ends, 25, 19, 7), 25
    if right: path = [(y, 63 - wide - x) for y, x in path]
    rows = places(path)
    m = p.solid(rows_mask(p, {y: (x, x + wide) for y, x in rows.items()}), METAL, 4)
    bends(p, m, path, {-1: 3, 1: 5} if right else {-1: 5, 1: 3})
    # The groove along its middle, where it meets the groove of the other kinds.
    for y, x in rows.items(): p.fill((x + 11, y, x + 12, y), METAL[1]); p.fill((x + 13, y, x + 13, y), METAL[5])
    at = 50 if right else 11
    for y in bolts(ends, 31): p.fill((at, y, at + 2, y + 2), METAL[1]); p.fill((at, y, at + 1, y), METAL[6])
    caps(p, ends, *((13, 38) if right else (25, 50)))
    return cut(before_wall(p, free))

def pillar(ends, free=None):
    """The same pillar from the front: it bends to both sides."""
    p = Pad(64, 64 + 2 * SPARE)
    # Half of its width: closed end, where another kind goes on, and the middle. Slim (Serijas).
    path = pillar_path(ends, 11, 13, 18)
    rows = places(path)
    whole = p.solid(rows_mask(p, {y: (32 - x, 31 + x) for y, x in rows.items()}), METAL, 4)
    # The two side faces begin halfway up a slope, so their edges are straight or 45 degrees too.
    m = rows_mask(p, {y: (32 - min(x, 13), 31 + min(x, 13)) for y, x in rows.items()})
    a = np.array(p.im)
    a[whole & ~m & (a[..., :3] == METAL[4]).all(-1)] = METAL[3] + (255,)
    p.im = Image.fromarray(a)
    bends(p, m, path, {-1: 3, 1: 5})
    for y in rows: p.fill((30, y, 31, y), METAL[1]); p.fill((32, y, 32, y), METAL[5])
    for y in bolts(ends, 31):
        for x in (20, 41): p.fill((x, y, x + 2, y + 2), METAL[1]); p.fill((x, y, x + 1, y), METAL[6])
    caps(p, ends, 21, 42)
    return cut(before_wall(p, free))

def glass(p, x0, y0, x1, y1, stars, seed=0, flat=False):
    # Space is black, glass in front of a room a dim blue.
    for y in range(y0, y1 + 1):
        t = .5 if flat else (y - y0) / max(1, y1 - y0)
        near, far = ((5, 8, 15), (13, 22, 36)) if stars else ((24, 38, 50), (40, 60, 74))
        p.line([(x0, y), (x1, y)], [round(a + (b - a) * t) for a, b in zip(near, far)])
    if stars:
        rn = np.random.default_rng(seed)
        for _ in range(max(3, (x1 - x0) * (y1 - y0) // 110)):
            x, y, c = int(rn.integers(x0, x1 + 1)), int(rn.integers(y0, y1 + 1)), int(rn.choice([70, 110, 170, 235]))
            p.fill((x, y, x, y), (c, c, min(255, c + 20)))

def frame(p, x0, y0, x1, y1, left=True, right=True):
    p.line([(x0, y0 - 1), (x1, y0 - 1)], INK); p.line([(x0, y0 - 2), (x1, y0 - 2)], METAL[3]); p.line([(x0, y0 - 3), (x1, y0 - 3)], METAL[5])
    p.line([(x0, y1 + 1), (x1, y1 + 1)], METAL[6]); p.line([(x0, y1 + 2), (x1, y1 + 2)], METAL[4]); p.line([(x0, y1 + 3), (x1, y1 + 3)], METAL[1])
    if left: p.fill((x0 - 3, y0 - 3, x0 - 1, y1 + 3), METAL[4]); p.line([(x0 - 3, y0 - 3), (x0 - 3, y1 + 3)], METAL[5]); p.line([(x0 - 1, y0), (x0 - 1, y1)], INK)
    if right: p.fill((x1 + 1, y0 - 3, x1 + 3, y1 + 3), METAL[4]); p.line([(x1 + 3, y0 - 3), (x1 + 3, y1 + 3)], METAL[1]); p.line([(x1 + 1, y0), (x1 + 1, y1)], INK)

def window(ends, seed):
    """The long, slim window. ends: 1 closes it on the left, 2 on the right."""
    p = back()
    y0, y1 = SPARE + 18, SPARE + 46
    x0, x1 = (9 if ends & 1 else 0), (54 if ends & 2 else 63)
    glass(p, x0, y0, x1, y1, True, seed)
    # A slanted reflection, always at the same place of a tile.
    m = p.mask('poly', [(26, y0), (36, y0), (22, y1), (12, y1)]) | p.mask('poly', [(40, y0), (43, y0), (29, y1), (26, y1)])
    p.glaze(m, (150, 200, 225, 26))
    frame(p, x0, y0, x1, y1, bool(ends & 1), bool(ends & 2))
    return cut(p)

def upright(ends, seed):
    """Two tall, slim windows. ends: 1 closes them at the top, 2 at the bottom."""
    p = back()
    y0, y1 = (SPARE + 14 if ends & 1 else -9), (SPARE + 49 if ends & 2 else 105)
    for i, x in enumerate((11, 42)):
        p.box((x - 5, y0 - 5, x + 15, y1 + 5), METAL, 3)
        glass(p, x, max(0, y0), x + 10, min(95, y1), True, seed + i, True)
        p.glaze(p.mask('poly', [(x, SPARE + 34), (x + 10, SPARE + 24), (x + 10, SPARE + 29), (x, SPARE + 39)]), (150, 200, 225, 34))
        frame(p, x, y0, x + 10, y1)
    return cut(p)

# ---- Caps for the ends of a wall that are no pillars. left: the open side is on the left.

CAP = 22        # Where the wall ends, as far as the bracket of the pillars.
BEHIND = 28     # Lights end here, behind the pillar at every height.

def wall_end(p, left, at=CAP):
    """Takes away what is on the open side and closes the wall with a dark line."""
    a = np.array(p.im)
    if left: a[:, :at] = 0; a[a[:, at, 3] > 0, at] = INK + (255,)
    else: a[:, 64 - at:] = 0; a[a[:, 63 - at, 3] > 0, 63 - at] = INK + (255,)
    p.im = Image.fromarray(a)
    return p

def plain_cap(left):
    """A slim beam closes the plates."""
    p = back()
    x = CAP + 1 if left else 54 - CAP
    p.box((x, -9, x + 8, 105), METAL, 4)
    p.fill((x + 9, 0, x + 9, 95) if left else (x - 1, 0, x - 1, 95), INK)
    return cut(wall_end(p, left))

def long_cap(left, closed, seed):
    """The frame of a long window closes the wall. closed: the window ends on this tile."""
    p = back()
    y0, y1 = SPARE + 18, SPARE + 46
    x0, x1 = (28, 54 if closed else 63) if left else (9 if closed else 0, 35)
    glass(p, x0, y0, x1, y1, True, seed)
    m = p.mask('poly', [(26, y0), (36, y0), (22, y1), (12, y1)]) | p.mask('poly', [(40, y0), (43, y0), (29, y1), (26, y1)])
    p.glaze(m & p.mask('box', (x0, y0, x1, y1)), (150, 200, 225, 26))
    frame(p, x0, y0, x1, y1, left or closed, not left or closed)
    return cut(wall_end(p, left))

def upright_cap(left, ends, seed):
    """One tall, slim window. ends: 1 closes it at the top, 2 at the bottom."""
    p = back()
    y0, y1 = (SPARE + 14 if ends & 1 else -9), (SPARE + 49 if ends & 2 else 105)
    x = 30 if left else 23
    p.box((x - 5, y0 - 5, x + 15, y1 + 5), METAL, 3)
    glass(p, x, max(0, y0), x + 10, min(95, y1), True, seed, True)
    p.glaze(p.mask('poly', [(x, SPARE + 34), (x + 10, SPARE + 24), (x + 10, SPARE + 29), (x, SPARE + 39)]), (150, 200, 225, 34))
    frame(p, x, y0, x + 10, y1)
    return cut(wall_end(p, left))

def caps_of_walls():
    size, f = (64, 64), 'ShipPillars.dmi'
    def over(name, picture, x0, y0, x1, y1):
        """The part of a wallcap that lies over the lights: all but the plates."""
        q = Pad(64, 64); q.im = picture.im.copy()
        add(f, name, q.only(q.mask('box', (x0, y0, x1, y1))), size)
    for left in (True, False):
        side = 'left' if left else 'right'
        flip = lambda x0, x1: (x0, x1) if left else (63 - x1, 63 - x0)
        x0, x1 = flip(CAP, CAP + 10); over('over_plain_' + side, plain_cap(left), x0, 0, x1, 63)
        for closed in (0, 1):
            x0, x1 = flip(CAP, 57 if closed else 63)
            over('over_long_%s_%d' % (side, closed), long_cap(left, closed, 60 + closed + 2 * left), x0, 15, x1, 49)
        for ends in range(4):
            x0, x1 = flip(CAP, 46)
            over('over_upright_%s_%d' % (side, ends), upright_cap(left, ends, 70 + ends + 4 * left), x0, 8 if ends & 1 else 0, x1, 55 if ends & 2 else 63)
        add(f, 'cap_plain_' + side, plain_cap(left), size)
        for closed in (0, 1): add(f, 'cap_long_%s_%d' % (side, closed), long_cap(left, closed, 60 + closed + 2 * left), size)
        for ends in range(4): add(f, 'cap_upright_%s_%d' % (side, ends), upright_cap(left, ends, 70 + ends + 4 * left), size)
        # What lies on a wall ends with it. The bracket of a pillar from the front is further out.
        for kind in ('top', 'base'):
            add(f, 'trim_%s_%s' % (kind, side), wall_end(trim(kind), left), size)
            add(f, 'trim_%s_front_%s' % (kind, side), wall_end(trim(kind), left, 18), size)

def vents():
    p = back()
    p.box((6, SPARE + 8, 57, SPARE + 22), METAL, 3)
    p.line([(12, SPARE + 15), (30, SPARE + 15)], METAL[1]); p.line([(12, SPARE + 16), (30, SPARE + 16)], METAL[4])
    for x in range(8, 58, 8): p.line([(x, SPARE + 37), (x, SPARE + 49)], METAL[1], 2); p.line([(x + 2, SPARE + 37), (x + 2, SPARE + 49)], METAL[3])
    return cut(p)

SIDES = ('north', 'south', 'east', 'west')

def rim(way):
    """The edge of a ceiling, for all four sides turned from the western one. Light from above."""
    p = Pad(64, 64)
    p.fill((0, 0, 9, 63), METAL[3])
    p.line([(0, 0), (0, 63)], METAL[{'south': 1}.get(way, 6)]); p.line([(1, 0), (1, 63)], METAL[{'south': 5}.get(way, 4)])
    p.fill((10, 0, 10, 63), INK)
    turn = {'west': None, 'north': Image.ROTATE_270, 'east': Image.ROTATE_180, 'south': Image.ROTATE_90}[way]
    if turn: p.im = p.im.transpose(turn)
    return p

def ceiling(edges):
    p = Pad(64, 64)
    p.fill((0, 0, 63, 63), METAL[1])
    for x in (20, 43): p.line([(x, 0), (x, 63)], METAL[0]); p.line([(x + 1, 0), (x + 1, 63)], METAL[2])
    p.line([(20, 31), (43, 31)], METAL[0]); p.line([(20, 32), (43, 32)], METAL[2])
    y, x = np.mgrid[0:64, 0:64]
    away = {'west': x, 'east': 63 - x, 'north': y, 'south': 63 - y}
    # In a corner, both edges meet in a miter.
    for way in edges:
        m = np.ones((64, 64), bool)
        for other in edges:
            if other != way: m &= away[way] <= away[other]
        p.lay(rim(way).only(m))
    return p

def ceiling_corner(a, b):
    """Two ceilings meet at a corner of the room: only the corner of the edges is seen."""
    y, x = np.mgrid[0:64, 0:64]
    away = {'west': x, 'east': 63 - x, 'north': y, 'south': 63 - y}
    p = Pad(64, 64)
    for one, other in ((a, b), (b, a)):
        p.lay(rim(one).only((away[one] >= away[other]) & (away[one] <= 10) & (away[other] <= 10)))
    return p
def trim(kind):
    p = Pad(64, 64)
    if kind == 'top':
        p.fill((0, 0, 63, 8), METAL[3]); p.line([(0, 0), (63, 0)], METAL[5]); p.line([(0, 8), (63, 8)], METAL[1]); p.line([(0, 9), (63, 9)], INK)
    else:
        p.fill((0, 54, 63, 63), METAL[1]); p.line([(0, 54), (63, 54)], METAL[4]); p.fill((0, 62, 63, 63), INK)
    return p

def walls():
    size, f = (64, 64), 'ShipWalls.dmi'
    for ends in ENDS:
        add(f, 'pillar_front_' + ends, pillar(ends), size)
        add(f, 'pillar_left_' + ends, zigzag(ends), size)
        add(f, 'pillar_right_' + ends, zigzag(ends, True), size)
        # Without a wall behind them, see /obj/ship/pillar and /obj/ship/wallcap.
        g = 'ShipPillars.dmi'
        add(g, 'solo_' + ends, pillar(ends, 'both'), size)
        add(g, 'cap_left_' + ends, zigzag(ends, False, 'left'), size)
        add(g, 'cap_right_' + ends, zigzag(ends, True, 'right'), size)
        # Only the pillar, to lay over the lights beside it.
        add(g, 'over_left_' + ends, zigzag(ends, False, 'both'), size)
        add(g, 'over_right_' + ends, zigzag(ends, True, 'both'), size)
        add(g, 'cap_front_left_' + ends, pillar(ends, 'left'), size)
        add(g, 'cap_front_right_' + ends, pillar(ends, 'right'), size)
    add(f, 'plain', cut(back()), size)
    add(f, 'vents', vents(), size)
    for ends in range(4):
        add(f, 'window%d' % ends, window(ends, 10 + ends), size)
        add(f, 'upright%d' % ends, upright(ends, 40 + ends * 2), size)
    # Named after the sides where nothing goes on.
    for number in range(16):
        edges = [way for i, way in enumerate(SIDES) if number >> i & 1]
        add(f, 'ceiling_' + ('_'.join(edges) or 'center'), ceiling(edges), size)
    for a in ('north', 'south'):
        for b in ('east', 'west'): add(f, 'ceiling_corner_%s_%s' % (a, b), ceiling_corner(a, b), size)
    for kind in ('top', 'base'): add(f, 'trim_' + kind, trim(kind), size)

# ==== Seats. The seat is 30 to 34 pixels above the floor and the headrest reaches the head of
# someone who sits: made for bodies of 64 x 128. "_front" is drawn over whoever is on it.

def shadow(p, x0, y0, x1, y1): p.glaze(p.mask('oval', (x0, y0, x1, y1)), (4, 6, 9, 110))

def ribs(p, points, colors, tone):
    for (x0, y0), (x1, y1) in points: p.line([(x0, y0), (x1, y1)], colors[tone - 2]); p.line([(x0, y0 + 1), (x1, y1 + 1)], colors[tone + 1])

def pedestal(p, c, colors):
    shadow(p, c - 20, 108, c + 20, 123)
    p.oval((c - 14, 109, c + 14, 119), colors, 3)
    p.box((c - 6, 96, c + 6, 112), METAL, 2)
    p.line([(c - 6, 103), (c + 6, 103)], METAL[0]); p.line([(c - 3, 97), (c - 3, 111)], METAL[4])

# After the first picture: a grey shell on a pedestal, winged headrest, dark leather with brown.
def council(way):
    back, front = Pad(), Pad()
    if way == 'S':
        pedestal(back, 32, SHELL)
        back.poly([(12, 94), (9, 62), (14, 34), (20, 28), (44, 28), (50, 34), (55, 62), (52, 94)], SHELL, 3, fall=1)
        back.poly([(17, 90), (16, 60), (20, 48), (44, 48), (48, 60), (47, 90)], CLOTH, 2)
        back.poly([(13, 46), (12, 34), (19, 31), (45, 31), (52, 34), (51, 46), (44, 50), (20, 50)], CLOTH, 3)
        back.poly([(25, 88), (25, 33), (39, 33), (39, 88)], BROWN, 3, outline=False)
        ribs(back, [((25, y), (39, y)) for y in (43, 54, 65, 76)], BROWN, 3)
        back.poly([(14, 98), (17, 84), (47, 84), (50, 98)], CLOTH, 3)
        back.poly([(26, 97), (27, 85), (37, 85), (38, 97)], BROWN, 4, outline=False)
        back.poly([(10, 94), (54, 94), (48, 102), (16, 102)], SHELL, 4, fall=1)
        for flip in (0, 1):
            a = Pad()
            a.poly([(4, 74), (11, 72), (13, 78), (13, 96), (9, 97), (5, 88)], SHELL, 4, fall=1)
            a.poly([(4, 73), (10, 70), (13, 73), (12, 77), (5, 78)], CLOTH, 3)
            front.lay(a.flipped() if flip else a)
    elif way == 'N':
        pedestal(back, 32, SHELL)
        for flip in (0, 1):
            a = Pad()
            a.poly([(4, 74), (11, 71), (13, 76), (13, 96), (8, 94)], SHELL, 3, fall=1)
            front.lay(a.flipped() if flip else a)
        front.poly([(12, 100), (8, 66), (13, 34), (20, 28), (44, 28), (51, 34), (56, 66), (52, 100), (46, 104), (18, 104)], SHELL, 4, fall=2)
        front.poly([(14, 45), (15, 35), (21, 31), (43, 31), (49, 35), (50, 45), (43, 50), (21, 50)], SHELL, 3)
        front.poly([(22, 98), (21, 58), (43, 58), (42, 98)], SHELL, 3, outline=False)
        ribs(front, [((27, y), (37, y)) for y in (66, 72, 78)], SHELL, 3)
        front.line([(22, 58), (22, 98)], SHELL[1]); front.line([(43, 58), (43, 98)], SHELL[5])
    else:
        pedestal(back, 30, SHELL)
        # Leaning back a little, the headrest comes forward again.
        back.poly([(12, 96), (5, 60), (7, 34), (13, 28), (22, 30), (21, 44), (17, 56), (24, 92)], SHELL, 4, fall=1)
        back.poly([(15, 58), (17, 45), (23, 32), (29, 34), (29, 46), (22, 52), (27, 86), (20, 88)], CLOTH, 3)
        ribs(back, [((18, y), (25, y + 1)) for y in (60, 68, 76)], CLOTH, 3)
        back.poly([(18, 92), (20, 84), (50, 84), (54, 90), (50, 96), (22, 96)], CLOTH, 3)
        back.poly([(12, 92), (22, 95), (52, 95), (54, 99), (44, 104), (18, 104)], SHELL, 4, fall=1)
        front.poly([(15, 80), (20, 72), (44, 74), (50, 78), (48, 84), (46, 97), (20, 97)], SHELL, 4, fall=1)
        front.poly([(19, 73), (22, 70), (46, 72), (51, 76), (47, 79), (21, 77)], CLOTH, 3)
        front.line([(22, 88), (43, 88)], SHELL[2])
    return back, front

# After the cockpit: slim, blue-grey, a headrest on its own and a folded metal foot.
def pilot(way):
    back, front = Pad(), Pad()
    def foot(p, c):
        shadow(p, c - 24, 108, c + 24, 123)
        p.poly([(c - 20, 119), (c - 9, 98), (c + 9, 98), (c + 20, 119), (c + 10, 119), (c + 3, 106), (c - 3, 106), (c - 10, 119)], STEEL, 2)
        p.box((c - 21, 116, c + 21, 120), STEEL, 3)
    if way == 'S':
        foot(back, 32)
        back.box((28, 40, 35, 56), STEEL, 2)
        back.poly([(20, 42), (18, 33), (22, 27), (42, 27), (46, 33), (44, 42), (38, 45), (26, 45)], STEEL, 5, fall=1)
        back.poly([(23, 40), (23, 32), (41, 32), (41, 40)], STEEL, 2, outline=False)
        back.poly([(17, 92), (15, 60), (20, 50), (44, 50), (49, 60), (47, 92)], STEEL, 4, fall=1)
        back.poly([(22, 88), (21, 62), (25, 55), (39, 55), (43, 62), (42, 88)], STEEL, 1)
        back.box((30, 60, 33, 82), STEEL, 2, outline=False)
        back.poly([(15, 97), (19, 85), (45, 85), (49, 97), (44, 102), (20, 102)], STEEL, 3)
        back.poly([(21, 95), (23, 87), (41, 87), (43, 95)], STEEL, 1, outline=False)
        for flip in (0, 1):
            a = Pad()
            a.poly([(7, 76), (13, 73), (14, 90), (9, 94)], STEEL, 4, fall=1)
            a.box((6, 73, 13, 76), STEEL, 6)
            front.lay(a.flipped() if flip else a)
    elif way == 'N':
        foot(back, 32)
        for flip in (0, 1):
            a = Pad()
            a.poly([(7, 76), (13, 73), (14, 92), (9, 92)], STEEL, 3)
            front.lay(a.flipped() if flip else a)
        front.box((28, 40, 35, 56), STEEL, 3)
        front.poly([(20, 42), (18, 33), (22, 27), (42, 27), (46, 33), (44, 42), (38, 45), (26, 45)], STEEL, 4, fall=1)
        front.line([(23, 36), (41, 36)], STEEL[1]); front.line([(23, 37), (41, 37)], STEEL[5])
        front.poly([(17, 98), (15, 60), (20, 50), (44, 50), (49, 60), (47, 98), (42, 102), (22, 102)], STEEL, 4, fall=2)
        front.poly([(26, 94), (25, 58), (39, 58), (38, 94)], STEEL, 2)
        ribs(front, [((28, y), (36, y)) for y in (64, 70, 76, 82)], STEEL, 3)
    else:
        foot(back, 30)
        back.poly([(11, 50), (13, 40), (18, 38), (18, 52)], STEEL, 2)
        back.poly([(10, 42), (9, 33), (14, 27), (28, 29), (31, 34), (28, 42), (18, 45)], STEEL, 5, fall=1)
        back.line([(20, 30), (19, 43)], STEEL[2])
        back.poly([(14, 94), (6, 66), (8, 52), (16, 48), (20, 52), (17, 64), (24, 90)], STEEL, 4, fall=1)
        back.poly([(18, 64), (20, 54), (24, 56), (23, 66), (29, 86), (24, 88)], STEEL, 1)
        back.poly([(14, 92), (22, 85), (52, 87), (57, 92), (52, 97), (44, 102), (20, 102)], STEEL, 3)
        back.poly([(26, 86), (51, 88), (54, 91), (26, 90)], STEEL, 1, outline=False)
        front.poly([(16, 78), (22, 74), (48, 75), (52, 78), (48, 82), (24, 81), (22, 92), (17, 92)], STEEL, 5, fall=1)
        front.line([(26, 78), (46, 79)], STEEL[2])
    return back, front

# After the mess: a round white tub on a dark foot.
def mess(way):
    back, front = Pad(), Pad()
    pedestal(back, 32, METAL)
    if way == 'S':
        back.poly([(7, 82), (8, 62), (16, 52), (48, 52), (56, 62), (57, 82), (50, 98), (14, 98)], SHELL, 5, fall=1)
        back.poly([(13, 82), (14, 65), (20, 58), (44, 58), (50, 65), (51, 82), (46, 88), (18, 88)], METAL, 2)
        back.oval((14, 80, 50, 95), METAL, 4)
        front.poly([(6, 72), (12, 68), (15, 80), (22, 92), (42, 92), (49, 80), (52, 68), (58, 72), (56, 92), (46, 104), (18, 104), (8, 92)], SHELL, 6, fall=2)
        front.line([(20, 97), (44, 97)], SHELL[3])
        # Only the arms are in front of the legs of whoever sits.
        legs = front.mask('box', (21, 0, 43, 127))
        part = Pad().lay(front).only(legs)
        back.lay(part); front.only(~legs)
    elif way == 'N':
        front.poly([(6, 72), (10, 60), (18, 52), (46, 52), (54, 60), (58, 72), (56, 92), (46, 104), (18, 104), (8, 92)], SHELL, 6, fall=2)
        front.line([(12, 74), (52, 74)], SHELL[3]); front.line([(12, 75), (52, 75)], SHELL[7])
        front.box((26, 84, 38, 88), METAL, 2)
    else:
        back.poly([(8, 82), (9, 60), (15, 52), (26, 52), (34, 66), (54, 70), (55, 84), (46, 96), (16, 96)], SHELL, 4)
        back.poly([(15, 82), (16, 62), (24, 57), (32, 70), (51, 74), (51, 84), (20, 90)], METAL, 2)
        back.oval((18, 80, 53, 95), METAL, 4)
        front.poly([(8, 66), (14, 70), (24, 82), (54, 84), (56, 90), (46, 104), (20, 104), (9, 94)], SHELL, 6, fall=2)
        front.line([(18, 92), (48, 93)], SHELL[3])
    return back, front

# The padded lounge sofa. Neighbors fit together, and each piece hides the lower part of the
# one behind it.
def sofa(way):
    back, front = Pad(), Pad()
    def cushions(p, x0, y0, x1, y1, tone, upright):
        """Soft rolls beside each other, 16 pixels wide like in the picture."""
        if upright:
            for x in range(0, 64, 16):
                a, b = max(x, x0), min(x + 15, x1)
                if a < b: p.box((a, y0, b, y1), CLOTH, tone, outline=False, fall=1)
        else:
            for y in range(y0, y1, 16): p.box((x0, y, x1, min(y1, y + 15)), CLOTH, tone, outline=False)
    if way == 'S':
        back.fill((0, 116, 63, 121), INK)
        back.box((0, 36, 63, 44), BROWN, 3, outline=False)
        back.line([(0, 35), (63, 35)], INK)
        cushions(back, 0, 45, 63, 70, 4, True)
        back.line([(0, 71), (63, 71)], INK)
        cushions(back, 0, 72, 63, 97, 5, True)
        back.box((0, 98, 63, 104), BROWN, 4, outline=False)
        back.box((0, 105, 63, 116), BROWN, 1, outline=False)
    elif way == 'N':
        front.line([(0, 47), (63, 47)], INK)
        cushions(front, 0, 48, 63, 58, 5, True)
        front.box((0, 59, 63, 112), BROWN, 3, outline=False, fall=2)
        for x in (0, 32): front.line([(x, 60), (x, 111)], BROWN[1]); front.line([(x + 1, 60), (x + 1, 111)], BROWN[4])
        front.fill((0, 113, 63, 118), INK)
    elif way == 'E':
        # The back is on the left. The front ends of a row are always drawn, the next piece covers them.
        back.fill((3, 118, 57, 122), INK)
        back.box((18, 34, 57, 97), CLOTH, 4)
        cushions(back, 19, 34, 53, 97, 5, False)
        back.box((54, 34, 57, 97), BROWN, 4, outline=False)
        back.box((18, 98, 57, 118), BROWN, 2, fall=1)
        back.box((3, 6, 17, 69), CLOTH, 4)
        cushions(back, 8, 6, 17, 69, 5, False)
        back.box((3, 6, 7, 69), BROWN, 4, outline=False)
        back.box((3, 70, 17, 118), BROWN, 3, fall=2)
    elif way == 'SE':
        # Round the corner, with the back in the north and the west.
        whole = Pad()
        whole.fill((3, 118, 63, 122), INK)
        whole.lay(Pad().lay(sofa('S')[0]).only(whole.mask('box', (18, 0, 63, 127))))
        whole.lay(Pad().lay(sofa('E')[0]).only(whole.mask('box', (0, 36, 18, 127))))
        whole.box((18, 98, 63, 104), BROWN, 4, outline=False)
        whole.box((18, 105, 63, 118), BROWN, 2, outline=False)
        whole.poly([(3, 70), (3, 48), (10, 39), (20, 36), (28, 36), (28, 44), (22, 46), (18, 52), (17, 70)], CLOTH, 5)
        whole.line([(3, 70), (3, 48), (10, 39), (20, 36), (28, 36)], BROWN[5], 2)
        whole.line([(17, 53), (28, 72)], CLOTH[1])
        back = whole
    elif way == 'NE':
        # The back in the south and the west.
        back.lay(Pad().lay(sofa('E')[0]).only(back.mask('box', (0, 0, 58, 97))))
        back.box((18, 34, 63, 60), CLOTH, 5, outline=False)
        front.lay(sofa('N')[1])
        front.only(front.mask('round', ((3, 40, 90, 122), 10)))
        front.line([(3, 57), (3, 118)], INK); front.line([(4, 56), (4, 112)], BROWN[5])
    return back, front

def sofa_middle():
    """Where the backs of four sofas meet: as high as they are, with a round button."""
    p = Pad()
    p.box((0, 70, 63, 118), BROWN, 2, outline=False, fall=2)
    p.box((0, 6, 63, 69), BROWN, 4, outline=False)
    p.box((5, 11, 58, 64), CLOTH, 4)
    for a, b, c, d in ((5, 11, 26, 32), (58, 11, 37, 32), (5, 64, 26, 43), (58, 64, 37, 43)): p.line([(a, b), (c, d)], CLOTH[1]); p.line([(a, b + 1), (c, d + 1)], CLOTH[6])
    p.rounded((22, 28, 41, 47), 6, CLOTH, 5)
    p.oval((29, 35, 34, 40), BROWN, 5)
    return p

def solid_part(p):
    """Without the shadow on the floor."""
    return Pad(p.wide, p.high).lay(p).only(np.array(p.im)[..., 3] == 255)

def by_ways(draw, corners=False):
    done = {'S': draw('S'), 'N': draw('N'), 'E': draw('E')}
    done['W'] = tuple(p.flipped() for p in done['E'])
    if corners:
        for a, b in (('SE', 'SW'), ('NE', 'NW')):
            done[a] = draw(a); done[b] = tuple(p.flipped() for p in done[a])
    ways = DIRS8 if corners else DIRS4
    return [done[w][0] for w in ways], [done[w][1] for w in ways]

def seats():
    for name, draw in (('council', council), ('pilot', pilot), ('mess', mess), ('sofa', sofa)):
        behind, before = by_ways(draw, name == 'sofa')
        # The seat itself is whole, so the map editor shows all of it.
        whole = [Pad().lay(a).lay(b) for a, b in zip(behind, before)]
        # The pilot seat is drawn over whoever is on it, only facing south it is behind them.
        if name == 'pilot': before = [Pad()] + [solid_part(p) for p in whole[1:]]
        add('ShipSeats.dmi', name, whole, (64, 128))
        add('ShipSeats.dmi', name + '_front', before, (64, 128))
    add('ShipSeats.dmi', 'sofa_middle', sofa_middle(), (64, 128))

# ==== Holo monitors. The body and the light are separate, so the light can glow.

def on_quad(p, quad, u, v):
    """A place on a slanted screen: u from left to right and v from top to bottom, 0 to 1."""
    (ax, ay), (bx, by), (cx, cy), (dx, dy) = quad
    x = (1 - v) * ((1 - u) * ax + u * bx) + v * ((1 - u) * dx + u * cx)
    y = (1 - v) * ((1 - u) * ay + u * by) + v * ((1 - u) * dy + u * cy)
    return round(x), round(y)

def screen(quad, step, strength=1.0, mirrored=False, simple=False):
    """An orange pane with a ring and rows of text. Only a thin line and one bar move."""
    p = Pad()
    m = p.mask('poly', quad)
    a = lambda n: int(n * strength)
    p.glaze(m, HOLO[2] + (a(105),))
    q = lambda u, v: on_quad(p, quad, 1 - u if mirrored else u, v)
    def bar(u0, v0, u1, v1, color, alpha):
        p.glaze(p.mask('poly', [q(u0, v0), q(u1, v0), q(u1, v1), q(u0, v1)]), color + (a(alpha),))
    bar(0, 0, 1, .09, HOLO[3], 120)
    bar(.05, .02, .3, .06, HOLO[4], 220)
    if not simple:
        ring = [q(.36 + .24 * math.cos(t / 12 * math.pi), .52 + .3 * math.sin(t / 12 * math.pi)) for t in range(25)]
        inner = [q(.36 + .11 * math.cos(t / 12 * math.pi), .52 + .14 * math.sin(t / 12 * math.pi)) for t in range(25)]
        d = ImageDraw.Draw(p.im)
        for i in range(24):
            # The gap in the ring wanders around once in a loop.
            if (i - step * 3) % 24 not in (0, 1, 2): d.line([ring[i], ring[i + 1]], fill=HOLO[3] + (a(245),), width=2)
            d.line([inner[i], inner[i + 1]], fill=HOLO[4] + (a(230),))
        for i, long in enumerate((.9, .8, .93, .74, .86)):
            if i == 2: long = .72 + .05 * abs(4 - step)
            bar(.68, .2 + i * .13, long, .25 + i * .13, HOLO[3 + i % 2], 225)
        bar(.06, .88, .6, .93, HOLO[1], 200); bar(.06, .88, .15 + .05 * step, .93, HOLO[4], 220)
    else:
        for i in range(5): bar(.2, .2 + i * .14, .6 + .2 * ((i * 3 + step // 4) % 2), .25 + i * .14, HOLO[3 + i % 2], 225)
    line = .1 + step / 8 * .88
    bar(0, line, 1, line + .035, HOLO[4], 90)
    ImageDraw.Draw(p.im).line(list(quad) + [quad[0]], fill=HOLO[3] + (a(255),))
    # Brighter corners.
    d = ImageDraw.Draw(p.im)
    for u, v in ((0, 0), (1, 0), (1, 1), (0, 1)):
        for s in (.12, ):
            d.line([q(u, v), q(abs(u - s), v)], fill=HOLO[4] + (a(255),)); d.line([q(u, v), q(u, abs(v - s))], fill=HOLO[4] + (a(255),))
    return p

def keys(p, quad, step):
    m = p.mask('poly', quad)
    p.glaze(m, HOLO[1] + (150,))
    d = ImageDraw.Draw(p.im)
    for row in range(3):
        for i in range(9):
            if (row, i) in ((1, 4), (2, 7)): continue
            u, v = .05 + i * .105, .14 + row * .29
            lit = (row * 5 + i) % 11 == step
            pts = [on_quad(p, quad, u, v), on_quad(p, quad, u + .07, v), on_quad(p, quad, u + .07, v + .14), on_quad(p, quad, u, v + .14)]
            d.polygon(pts, fill=(HOLO[4] if lit else HOLO[2]) + (235,))
    d.line(list(quad) + [quad[0]], fill=HOLO[3] + (255,))

def console(way):
    """A desk of the full width of a tile, so several stand side by side as one long console."""
    body = Pad()
    if way == 'S':
        body.fill((0, 118, 63, 122), INK)
        body.box((0, 60, 63, 67), METAL, 5, outline=False)
        body.poly([(0, 68), (63, 68), (63, 87), (0, 87)], METAL, 3, outline=False)
        body.fill((5, 70, 58, 85), INK)
        body.box((0, 88, 63, 95), METAL, 5, outline=False)
        body.box((0, 96, 63, 118), METAL, 2, outline=False)
        body.box((8, 100, 55, 113), METAL, 1)
        body.fill((36, 105, 50, 107), HOLO[2]); body.fill((36, 105, 40, 107), HOLO[4])
        body.line([(0, 59), (63, 59)], INK)
        lights = [screen([(7, 14), (56, 14), (54, 58), (9, 58)], s) for s in range(8)]
        for s, p in enumerate(lights): keys(p, [(7, 71), (56, 71), (57, 84), (6, 84)], s)
    elif way == 'N':
        # From behind: the screen shines through, mirrored.
        body.fill((0, 118, 63, 122), INK)
        body.box((0, 70, 63, 77), METAL, 5, outline=False)
        body.line([(0, 69), (63, 69)], INK)
        body.box((0, 78, 63, 118), METAL, 3, outline=False, fall=1)
        body.box((7, 84, 30, 111), METAL, 2); body.box((33, 84, 56, 111), METAL, 2)
        for y in (90, 95, 100, 105): body.line([(12, y), (25, y)], METAL[0]); body.line([(12, y + 1), (25, y + 1)], METAL[4])
        body.fill((38, 89, 50, 90), HOLO[2])
        lights = [screen([(7, 24), (56, 24), (54, 68), (9, 68)], s, .62, True) for s in range(8)]
    else:
        # The screen is on the left, the keys fall away to the right.
        body.fill((2, 118, 60, 122), INK)
        body.box((2, 50, 15, 113 - 32), METAL, 4)
        body.poly([(16, 52), (54, 66), (58, 66), (58, 98), (16, 84)], METAL, 3)
        body.poly([(20, 57), (50, 68), (50, 91), (20, 80)], INK and METAL, 0, outline=False, edge=0)
        body.poly([(2, 82), (16, 85), (58, 99), (58, 118), (2, 118)], METAL, 2)
        body.line([(2, 82), (16, 85), (58, 99)], METAL[5])
        body.poly([(8, 94), (18, 96), (44, 105), (44, 112), (8, 112)], METAL, 1)
        body.fill((13, 104, 24, 105), HOLO[2])
        lights = [screen([(4, 16), (15, 9), (15, 60), (4, 68)], s, 1, simple=True) for s in range(8)]
        for s, p in enumerate(lights): keys(p, [(21, 58), (49, 68), (49, 90), (21, 79)], s)
    return body, lights

def stand(way):
    """A slim foot with a monitor above it, after the three pedestals of the first picture."""
    body = Pad()
    shadow(body, 14, 109, 50, 123)
    body.poly([(21, 119), (24, 112), (40, 112), (43, 119)], METAL, 3)
    body.box((26, 76, 38, 113), METAL, 3, fall=1)
    body.fill((30, 84, 33, 106), INK); body.line([(34, 84), (34, 106)], METAL[5])
    if way in 'SN':
        body.poly([(17, 70), (47, 70), (50, 77), (14, 77)], METAL, 5)
        body.fill((26, 72, 38, 73), HOLO[3])
        quad = [(8, 20), (55, 20), (52, 66), (11, 66)]
        lights = [screen(quad, s, 1 if way == 'S' else .62, way == 'N') for s in range(8)]
    else:
        body.poly([(24, 68), (38, 72), (40, 78), (24, 78)], METAL, 5)
        body.fill((28, 72, 34, 73), HOLO[3])
        lights = [screen([(24, 22), (37, 14), (37, 60), (24, 68)], s, 1, simple=True) for s in range(8)]
    return body, lights

def holos():
    for name, draw in (('console', console), ('stand', stand)):
        done = {w: draw(w) for w in 'SNE'}
        done['W'] = (done['E'][0].flipped(), [p.flipped() for p in done['E'][1]])
        add('ShipHolo.dmi', name, [done[w][0] for w in DIRS4], (64, 128))
        add('ShipHolo.dmi', name + '_light', [[done[w][1][s] for w in DIRS4] for s in range(8)], (64, 128), [2.5] * 8)

# ==== Furniture that joins its neighbors. The number at the end of a name adds up the sides
# where it goes on: 1 north, 2 south, 4 east, 8 west, like the directions in BYOND.

HIGH = 40       # of tables and counters, in pixels
def table(style, mask):
    p = Pad()
    n, s, e, w = mask & 1, mask & 2, mask & 4, mask & 8
    colors = {'table': SLAB, 'mess_table': SHELL, 'counter': METAL}[style]
    side = {'table': METAL, 'mess_table': SHELL, 'counter': METAL}[style]
    x0, x1 = (0 if w else 3), (63 if e else 60)
    back = 127 - HIGH - (63 if n else 57)
    front = 127 - HIGH - (0 if s else 6)
    if not s:
        if style != 'counter':
            # Two feet below the middle, a counter is closed down to the floor.
            shadow(p, x0 + 2, 104, x1 - 2, 124)
            for x in ((14, 22), (41, 49)): p.box((x[0], front + 6, x[1], 118), METAL, 2)
            p.box((x0 + 5 if not w else 0, front + 1, x1 - 5 if not e else 63, front + 11), METAL, 1, outline=False)
        else:
            p.fill((x0, 119, x1, 122), INK)
            p.box((x0, front, x1, 118), side, 3, outline=False, fall=1)
            p.box((5, front + 9, 30, 113), side, 3); p.box((33, front + 9, 58, 113), side, 3)
            for x in (12, 40): p.line([(x, front + 14), (x + 11, front + 14)], side[6]); p.line([(x, front + 15), (x + 11, front + 15)], side[0])
        p.box((x0, front, x1, front + 5), side, 4, outline=False)
        p.line([(x0, front + 6), (x1, front + 6)], INK)
    # The top, with a bright rim only where it ends.
    p.fill((x0, back, x1, front), colors[3 if style != 'mess_table' else 5])
    if style == 'mess_table':
        for y in range(((back + 3) // 4) * 4, front, 4): p.line([(x0, y), (x1, y)], colors[4])
    elif style == 'table':
        # A soft reflection, always at the same place of a tile.
        m = p.mask('poly', [(20, back), (34, back), (18, front), (4, front)]) if not (n or s) else p.mask('box', (24, back, 33, front))
        p.glaze(m, (190, 200, 230, 14))
    else:
        p.line([(x0, back + 8), (x1, back + 8)], colors[4]) if not n else None
    light, dark = side[6], side[2]
    if not n: p.fill((x0, back, x1, back + 1), side[5]); p.line([(x0, back - 1), (x1, back - 1)], INK)
    if not s: p.fill((x0, front - 1, x1, front), light)
    if not w: p.fill((x0, back, x0 + 1, front), light); p.line([(x0 - 1, back), (x0 - 1, 118 if style == 'counter' and not s else front + (5 if not s else 0))], INK)
    if not e: p.fill((x1 - 1, back, x1, front), dark); p.line([(x1 + 1, back), (x1 + 1, 118 if style == 'counter' and not s else front + (5 if not s else 0))], INK)
    return p

def railing(mask):
    p = Pad()
    n, s, e, w = mask & 1, mask & 2, mask & 4, mask & 8
    rail = 48       # the row of the handrail in the middle of the tile
    def across(x0, x1):
        p.box((x0, 88, x1, 90), METAL, 2, outline=False)
        p.box((x0, rail - 3, x1, rail + 4), METAL, 5, outline=False)
        p.line([(x0, rail - 4), (x1, rail - 4)], INK); p.line([(x0, rail + 5), (x1, rail + 5)], INK)
    def post():
        shadow(p, 22, 90, 42, 101)
        p.box((28, rail, 35, 95), METAL, 3)
        p.box((25, 92, 38, 97), METAL, 4)
    if n: p.box((28, rail - 32, 35, rail), METAL, 4)
    post()
    if w or not (n or s or e): across(0 if w else 8, 32)
    if e or not (n or s or w): across(32, 63 if e else 55)
    if s: p.box((28, rail, 35, rail + 31), METAL, 4)
    p.box((26, rail - 4, 37, rail + 5), METAL, 5)
    red = (255, 86, 70)
    if w: p.fill((6, rail - 1, 13, rail + 1), red); p.fill((16, rail - 1, 23, rail + 1), red)
    if e: p.fill((40, rail - 1, 47, rail + 1), red); p.fill((50, rail - 1, 57, rail + 1), red)
    if n: p.fill((31, rail - 26, 32, rail - 19), red); p.fill((31, rail - 16, 32, rail - 9), red)
    if s: p.fill((31, rail + 10, 32, rail + 17), red); p.fill((31, rail + 20, 32, rail + 27), red)
    return p

def bookshelf(seed):
    p = Pad()
    rn = np.random.default_rng(seed)
    p.fill((1, 113, 62, 117), INK)
    p.box((1, 8, 62, 113), BROWN, 3)
    p.box((1, 8, 62, 15), BROWN, 5, outline=False)
    colors = [ramp(c) for c in ('#5a2f2a #7d443a #a0604c', '#2c4450 #3c5f6e #5c8494', '#5c5038 #82734f #ab9a6e', '#3a3a44 #55555f #787884')]
    for i, y in enumerate((18, 42, 66, 90)):
        p.fill((5, y, 58, y + 19), BROWN[0]); p.line([(5, y + 20), (58, y + 20)], BROWN[6])
        # The boards stand at different places, like in the picture.
        wall = (38, 24, 44, 30)[i]
        p.box((wall, y, wall + 2, y + 19), BROWN, 3, outline=False)
        for x0, x1 in ((6, wall - 1), (wall + 4, 57)):
            if rn.random() < .3: continue
            x, end = x0, x0 + int((x1 - x0) * rn.uniform(.5, 1))
            while x < end - 3:
                wide, high = int(rn.integers(2, 5)), int(rn.integers(11, 17))
                c = colors[int(rn.integers(4))]
                p.fill((x, y + 20 - high, x + wide - 1, y + 19), c[1]); p.line([(x, y + 20 - high), (x, y + 19)], c[2]); p.line([(x, y + 23 - high), (x + wide - 1, y + 23 - high)], c[0])
                x += wide + (rn.random() < .15)
    return p

def side_table():
    p = Pad()
    shadow(p, 16, 106, 48, 122)
    p.oval((21, 108, 43, 118), METAL, 3)
    p.box((29, 82, 35, 112), METAL, 3)
    p.oval((12, 74, 52, 95), SHELL, 3)
    p.oval((12, 71, 52, 91), SHELL, 5, edge=1)
    p.oval((17, 74, 47, 88), SHELL, 4, outline=False, edge=0)
    return p

def furniture():
    size = (64, 128)
    for mask in range(16):
        for style in ('table', 'mess_table', 'counter'): add('ShipFurniture.dmi', '%s_%d' % (style, mask), table(style, mask), size)
        add('ShipFurniture.dmi', 'railing_%d' % mask, railing(mask), size)
    for i in range(3): add('ShipFurniture.dmi', 'bookshelf%d' % i, bookshelf(70 + i), size)
    add('ShipFurniture.dmi', 'side_table', side_table(), size)

# ==== Lights. Housing and light are separate pictures. The light is white, light_color in Ship.dm
# gives it another color. The soft light on the surroundings is in ShipGlow.dmi.

IN = 5          # from the edge of the tile to the middle of a strip
def strip_mask(way, y, x, half):
    """The band along the edge or around the corner, with the way along it in pixels."""
    n, s, e, w = 'N' in way, 'S' in way, 'E' in way, 'W' in way
    away = [d for on, d in ((n, y), (s, 63 - y), (e, 63 - x), (w, x)) if on]
    return away

def lights():
    y, x = np.mgrid[0:64, 0:64]
    WHITE = np.array([255, 255, 255, 255], np.uint8)
    def strip(way, style, curved):
        base, light = np.zeros((64, 64, 4), np.uint8), np.zeros((64, 64, 4), np.uint8)
        sides = [d for c, d in (('N', y), ('S', 63 - y), ('E', 63 - x), ('W', x)) if c in way]
        if len(sides) == 1:
            off, along = sides[0], (x if way in 'NS' else y)
            total = 64
        elif not curved:
            # Two edges that meet: whichever is closer.
            off = np.minimum(*sides)
            along = np.where(sides[0] < sides[1], x if 'E' not in way else 63 - x, y if 'S' not in way else 63 - y)
            along = np.where(off == off, along, 0)
        else:
            cx, cy = (0 if 'E' in way else 63), (63 if 'N' in way else 0)
            far = np.hypot(x - cx, y - cy)
            off = np.round(63 - far)
            along = np.degrees(np.arctan2(abs(y - cy), abs(x - cx))) / 90 * 96
        band = (off >= 1) & (off <= 9)
        base[band] = METAL[3] + (255,)
        base[(off == 1)] = METAL[5] + (255,); base[(off == 9)] = METAL[1] + (255,)
        base[(off == 10) | (off == 0)] = INK + (255,)
        if style == 'strip': on = (along % 32 >= 2) & (along % 32 <= 29) & (off >= 4) & (off <= 7)
        else: on = (along % 16 >= 5) & (along % 16 <= 10) & (off >= 3) & (off <= 7)
        if len(sides) == 2 and not curved: on &= np.maximum(*sides) >= 12
        base[on] = METAL[1] + (255,)
        light[on] = WHITE
        # A little darker at the ends of each segment.
        if style == 'strip': light[on & ((along % 32 <= 3) | (along % 32 >= 28))] = (205, 215, 222, 255)
        return base, light
    for style in ('strip', 'dots'):
        for name, ways, curved in ((style, DIRS4, False), (style + '_corner', DIRS8, False), (style + '_curve', DIRS8, True)):
            pairs = [strip(w if len(w) > 1 or name == style else {'S': 'SE', 'N': 'NE', 'E': 'SE', 'W': 'SW'}[w], style, curved) for w in ways]
            add('ShipLights.dmi', name, [a for a, _ in pairs], (64, 64))
            add('ShipLights.dmi', name + '_light', [b for _, b in pairs], (64, 64))
    # On walls. Rows are those of a tile of 128 for tall walls and of the lower 64 for low ones.
    size = (64, 64)
    def tile(p): q = Pad(64, 64); q.im = p.im.crop((0, 64, 64, 128)); return q
    def pair(name, base, light): add('ShipWallLights.dmi', name, tile(base), size); add('ShipWallLights.dmi', name + '_light', tile(light), size)
    white = (255, 255, 255)
    def rail(left):
        """The part of a strip without light."""
        q = Pad()
        q.box((0, 79, 63, 86), METAL, 4, outline=False); q.line([(0, 87), (63, 87)], INK); q.line([(0, 78), (63, 78)], INK)
        q = tile(q)
        q.fill((33, 0, 63, 63) if left else (0, 0, 30, 63), (0, 0, 0, 0))
        return q
    for low in (1,):
        end = ''
        b, l = Pad(), Pad()
        row = 79 if low else 12
        b.box((0, row, 63, row + 7), METAL, 4, outline=False); b.line([(0, row + 8), (63, row + 8)], INK); b.line([(0, row - 1), (63, row - 1)], INK)
        for x0 in (3, 34): b.fill((x0, row + 2, x0 + 26, row + 5), METAL[1]); l.fill((x0, row + 2, x0 + 26, row + 5), white)
        pair('strip' + end, b, l)
        # On a wallcap, one half of it.
        for left in (True, False):
            side = 'left' if left else 'right'
            a = np.array(tile(l).im); a[:, :32] = 0
            if not left: a = np.array(tile(l).im); a[:, 32:] = 0
            q = tile(b)
            q.fill((0, 0, 32, 63) if left else (31, 0, 63, 63), (0, 0, 0, 0))
            q.lay(rail(left))
            add('ShipPillars.dmi', 'strip_' + side, wall_end(q, left, BEHIND), size)
            add('ShipPillars.dmi', 'strip_%s_light' % side, a, size)
        b, l = Pad(), Pad()
        y0, y1 = (81, 111) if low else (22, 104)
        b.rounded((26, y0, 37, y1), 3, METAL, 4)
        parts = 1 if low else 3
        step = (y1 - y0 - 4) // parts
        for i in range(parts):
            a = y0 + 3 + i * step
            b.fill((30, a, 33, a + step - 3), METAL[1]); l.fill((30, a, 33, a + step - 3), white)
        pair('upright' + end, b, l)
        # The panels full of small lights. Four pictures, in each only a few change.
        rn = np.random.default_rng(8)
        y0, y1 = (80, 113) if low else (24, 92)
        b = Pad(); b.box((4, y0, 59, y1), METAL, 3); b.box((7, y0 + 3, 56, y1 - 3), METAL, 0, edge=0)
        frames = [Pad() for _ in range(4)]
        def dot(place, color, steady=.8):
            for f in frames:
                f.fill(place, color if rn.random() < steady else [c // 3 for c in color])
        warm, red, cool = (255, 236, 206), (244, 104, 84), (190, 206, 232)
        for i, top in enumerate(range(y0 + 6, y1 - 8, 22)):
            for col in range(2):
                for r in range(5):
                    q = 10 + col * 9
                    dot((q, top + r * 4, q + int(rn.choice([2, 4, 6])), top + 1 + r * 4), [warm, cool, warm, red][int(rn.integers(4))])
            for r in range(4): dot((31, top + r * 5, 42 - 3 * ((r + i) % 2), top + 1 + r * 5), red if r == 1 + i % 2 else warm, 1)
            for r in range(5):
                for c in range(3):
                    if rn.random() < .7: dot((46 + c * 3, top + r * 4, 47 + c * 3, top + 1 + r * 4), warm if rn.random() < .8 else red, .7)
        add('ShipWallLights.dmi', 'panel' + end, tile(b), size)
        add('ShipWallLights.dmi', 'panel%s_light' % end, [tile(f) for f in frames], size, [9, 7, 11, 8])

def glows():
    """Soft light, white on nothing. 128 x 192, the tile begins 32 pixels from the left and from
    the bottom. Beside each other, the pictures of a row add up to an even band."""
    row, x = np.mgrid[0:192, 0:128].astype(float)
    x -= 31.5; h = 159.5 - row          # pixels from the lower left corner of the tile
    even = lambda t: np.where(abs(t - 32) < 64, np.cos(np.pi * (t - 32) / 128) ** 2, 0)
    def picture(power):
        a = np.zeros((192, 128, 4), np.uint8); a[..., :3] = 255
        a[..., 3] = np.clip(power, 0, 1) * 255
        return a
    size, f = (128, 192), 'ShipGlow.dmi'
    fall = lambda d, reach: np.where(d < reach, np.cos(np.pi / 2 * np.clip(d / reach, 0, 1)) ** 2, 0)
    def edge(way):
        d, along = {'S': (abs(h - IN), x), 'N': (abs(h - 64 + IN), x), 'E': (abs(x - 64 + IN), h), 'W': (abs(x - IN), h)}[way]
        return fall(d, 34) * even(along)
    add(f, 'floor', [picture(edge(w) * .34) for w in DIRS4], size)
    def around(way):
        if len(way) == 1: way = {'S': 'SE', 'N': 'NE', 'E': 'SE', 'W': 'SW'}[way]
        cx, cy = (0 if 'E' in way else 64), (0 if 'N' in way else 64)
        far = abs(np.hypot(x - cx, h - cy) - 59)
        side = np.clip(1 - np.maximum(0, (cx - x) * (1 if 'E' in way else -1)) / 32, 0, 1) * np.clip(1 - np.maximum(0, (cy - h) * (1 if 'N' in way else -1)) / 32, 0, 1)
        return fall(far, 34) * side
    add(f, 'around', [picture(around(w) * .34) for w in DIRS8], size)
    def corner(way):
        if len(way) == 1: way = {'S': 'SE', 'N': 'NE', 'E': 'SE', 'W': 'SW'}[way]
        u = (64 - x) if 'E' in way else x          # from the two edges
        v = (64 - h) if 'N' in way else h
        d = np.where((u > IN) & (v > IN), np.minimum(u - IN, v - IN), np.hypot(np.maximum(0, IN - u), np.maximum(0, IN - v)))
        out = lambda t: np.where(t > 32, even(t), 1)
        return fall(d, 34) * out(u) * out(v)
    add(f, 'corner', [picture(corner(w) * .34) for w in DIRS8], size)
    for low in (1,):
        end, top = '', 64
        at = 46 if low else 112
        inside = h < top - 1
        add(f, 'wall_strip' + end, picture(fall(abs(h - at), 40 if low else 62) * even(x) * inside * .32), size)
        a, b = (17, 46) if low else (24, 105)
        d = np.hypot(x - 32, np.maximum(0, np.maximum(a - h, h - b)))
        add(f, 'wall_upright' + end, picture(fall(d, 40) * inside * .38), size)
        a, b = (15, 47) if low else (36, 104)
        d = np.hypot(np.maximum(0, abs(x - 32) - 24), np.maximum(0, np.maximum(a - h, h - b)))
        add(f, 'wall_panel' + end, picture(fall(d, 26) * inside * .13), size)
    # On a wallcap, moved like the light itself in Ship.dm, and nothing on its open side.
    for name, moved, light_at in (('strip', 0, 0), ('upright', 0, 26), ('panel', 0, 29)):
        a = FILES[f][1]['wall_' + name][0][0][0].copy()
        a = np.roll(a, moved, 1); a[:, :moved] = 0
        a[:, :32 + BEHIND - light_at] = 0
        add(f, 'wall_%s_left' % name, a, size); add(f, 'wall_%s_right' % name, a[:, ::-1], size)
    add(f, 'holo', picture(fall(np.hypot((x - 32) / 60, (h - 26) / 44), 1) * .26), size)

# ====

if __name__ == '__main__':
    asked = sys.argv[1:]
    for draw in (floors, walls, caps_of_walls, seats, holos, furniture, lights, glows): draw()
    for path, (size, states) in FILES.items():
        there = read_dmi(path) if os.path.exists(path) else {}
        changed = []
        for name, picture in states.items():
            if name not in there or name in asked or asked == ['everything']:
                there[name] = picture
                changed.append(name)
        if changed: write_dmi(path, there, *size)
        print(path, len(there), 'pictures,', len(changed), 'drawn')
