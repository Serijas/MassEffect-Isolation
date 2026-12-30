# Draws everything that is worn: worn\<race>.dmi, and Clothes.dmi with the pictures for the
# inventory and the floor. Needs Python with Pillow and numpy, and is run in the ME5 folder:
#
#   python Tools\draw_clothes.py                              draws only what is still missing
#   python Tools\draw_clothes.py "human flight_suit_female"   draws this one again, over what is there
#   python Tools\draw_clothes.py everything                   draws all of it again
#
# It takes the shape of every body from Bodies.dmi and the borders of the parts from
# BodyParts.dmi. Whatever is in the files already stays, also what was painted by hand. Only
# "everything" replaces it, for example after large changes to the bodies, and even then it
# leaves alone what stands in worn\keep.txt, one per line, like "human flight_suit_male".
#
# A garment is described by one line in LOOKS, near the end of this file. A look needs the
# same name as icon_state in Outfits.dm or Armor.dm. Hair is drawn by draw_hair.py.
import os, re, sys
import numpy as np
from PIL import Image, PngImagePlugin

RACES = {'human': 2, 'asari': 1, 'turian': 2, 'krogan': 2, 'salarian': 2, 'quarian': 2}

# ---- Reading and writing .dmi

def read_dmi(path):
    picture = Image.open(path)
    text = picture.text['Description']
    picture = picture.convert('RGBA')
    wide = int(re.search(r'width = (\d+)', text)[1])
    high = int(re.search(r'height = (\d+)', text)[1])
    states, number, columns = {}, 0, picture.width // wide
    for found in re.finditer(r'state = "(.*?)"\s+dirs = (\d)\s+frames = (\d+)', text):
        frames = []
        for _ in range(int(found[2]) * int(found[3])):
            x, y = number % columns * wide, number // columns * high
            frames.append(np.array(picture.crop((x, y, x + wide, y + high))))
            number += 1
        states[found[1]] = frames
    return states

def write_dmi(path, states, wide, high):
    frames = [frame for name in states for frame in states[name]]
    columns = max(1, int(np.ceil(np.sqrt(len(frames) * high / wide))))
    rows = -(-len(frames) // columns)
    sheet = Image.new('RGBA', (columns * wide, rows * high))
    for i, frame in enumerate(frames):
        sheet.paste(Image.fromarray(frame), (i % columns * wide, i // columns * high))
    text = '# BEGIN DMI\nversion = 4.0\n\twidth = %d\n\theight = %d\n' % (wide, high)
    for name in states:
        text += 'state = "%s"\n\tdirs = %d\n\tframes = 1\n' % (name, len(states[name]))
    info = PngImagePlugin.PngInfo()
    info.add_text('Description', text + '# END DMI\n', zip=True)
    sheet.save(path, 'PNG', pnginfo=info)

# ---- The bodies: rows and columns counted from the top left like in Aseprite

# collar, belt and crotch, wrist, knee, ankle: rows. eye: row. brow: where hats end. crown: where
# hats begin, below horns. south, side: the box of the head (left, top, right, bottom). arm: from
# the shoulder to the fingers in the picture that looks to the right, as (x, y, half width).
BODIES = {
    'human_male': dict(collar=23, belt=57, crotch=64, wrist=61, knee=89, ankle=113, eye=16, brow=13, crown=5,
        south=(23, 4, 40, 23), side=(25, 5, 44, 23), face=39, arm=[(29, 30, 5), (29, 46, 4), (33, 60, 3.5), (35, 73, 3)]),
    'human_female': dict(collar=29, belt=56, crotch=66, wrist=62, knee=91, ankle=114, eye=21, brow=18, crown=11,
        south=(23, 10, 40, 29), side=(25, 11, 43, 29), face=38, arm=[(29, 36, 4), (30, 50, 3), (32, 61, 3), (33, 73, 2.6)]),
    'asari_female': dict(collar=29, belt=56, crotch=66, wrist=62, knee=91, ankle=114, eye=21, brow=17, crown=11,
        south=(23, 10, 40, 29), side=(19, 9, 43, 29), face=39, arm=[(29, 36, 4), (30, 50, 3), (32, 61, 3), (33, 73, 2.6)]),
    'quarian_male': dict(collar=25, belt=57, crotch=66, wrist=64, knee=90, ankle=112, eye=17, brow=14, crown=6,
        south=(24, 5, 41, 25), side=(24, 6, 43, 25), face=38, arm=[(29, 32, 4), (28, 49, 4), (32, 64, 4), (35, 78, 3.4)]),
    'quarian_female': dict(collar=27, belt=56, crotch=65, wrist=64, knee=90, ankle=112, eye=18, brow=14, crown=7,
        south=(24, 6, 41, 27), side=(24, 6, 43, 27), face=38, arm=[(28, 33, 4), (28, 49, 4), (32, 64, 4), (35, 78, 3.4)]),
    'turian_male': dict(collar=28, belt=59, crotch=69, wrist=64, knee=90, ankle=113, eye=17, brow=13, crown=5,
        south=(23, 2, 41, 28), side=(21, 3, 48, 27), face=43, arm=[(26, 33, 7), (28, 47, 5), (30, 62, 4), (32, 79, 4)]),
    'turian_female': dict(collar=26, belt=58, crotch=69, wrist=64, knee=90, ankle=113, eye=16, brow=12, crown=5,
        south=(22, 2, 42, 25), side=(25, 4, 44, 24), face=40, arm=[(26, 32, 4), (27, 48, 4), (27, 62, 4), (30, 79, 4)]),
    'salarian_male': dict(collar=32, belt=58, crotch=66, wrist=66, knee=91, ankle=114, eye=19, brow=15, crown=11,
        south=(22, 4, 41, 32), side=(25, 4, 44, 31), face=39, arm=[(27, 38, 5), (26, 53, 3), (26, 66, 3), (27, 83, 4)]),
    'salarian_female': dict(collar=32, belt=58, crotch=66, wrist=66, knee=91, ankle=114, eye=19, brow=15, crown=11,
        south=(22, 4, 41, 32), side=(25, 4, 44, 31), face=39, arm=[(27, 38, 5), (26, 53, 3), (26, 66, 3), (27, 83, 4)]),
    'krogan_male': dict(collar=34, belt=58, crotch=66, wrist=68, knee=87, ankle=110, eye=21, brow=17, crown=6,
        south=(20, 3, 43, 34), side=(39, 5, 61, 38), face=54, arm=[(29, 35, 6), (28, 49, 5), (32, 62, 6), (36, 72, 5), (36, 83, 5)]),
    'krogan_female': dict(collar=36, belt=58, crotch=66, wrist=68, knee=87, ankle=110, eye=22, brow=18, crown=9,
        south=(20, 7, 43, 36), side=(39, 7, 61, 38), face=54, arm=[(29, 36, 6), (28, 49, 5), (32, 62, 6), (36, 72, 5), (36, 83, 5)]),
}
HIGH, WIDE = 128, 64
YS, XS = np.mgrid[0:HIGH, 0:WIDE]

def neighbours(mask, steps=1):
    out = mask.copy()
    for _ in range(steps):
        grown = out.copy()
        grown[1:] |= out[:-1]; grown[:-1] |= out[1:]; grown[:, 1:] |= out[:, :-1]; grown[:, :-1] |= out[:, 1:]
        out = grown
    return out

class Body:
    """One body seen from one side, cut into the parts that clothes need."""
    def __init__(self, name, frame, parts, view):
        self.name, self.view, info = name, view, BODIES[name]
        self.__dict__.update(info)
        self.krogan = name.startswith('krogan')
        self.alpha = frame[..., 3] > 0
        light = frame[..., 0] * .299 + frame[..., 1] * .587 + frame[..., 2] * .114
        low, top = np.percentile(light[self.alpha], (8, 92))
        light = np.clip((light - low) / (top - low), 0, 1)
        # Cloth hides the finest muscles.
        total, count = np.zeros_like(light), np.zeros_like(light)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                total += np.roll(light * self.alpha, (dy, dx), (0, 1)); count += np.roll(self.alpha, (dy, dx), (0, 1))
        self.light = total / np.maximum(count, 1)
        box = info['side'] if view == 'side' else info['south']
        inside = (XS >= box[0]) & (XS <= box[2]) & (YS >= box[1]) & (YS <= box[3])
        # Shoulders beside a neck belong to the clothes.
        if view != 'side' and not self.krogan:
            inside &= (YS < box[3] - 5) | (np.abs(XS - 31.5) < 6 + (box[3] - YS) * .3)
        self.head = self.alpha & inside
        if self.krogan and view == 'north':
            self.head = self.alpha & (YS < self.collar - 14)
        if self.krogan and view == 'side':
            self.head = self.alpha & inside & (XS + (YS - 38) * .2 > 40)
        rest = self.alpha & ~self.head
        if view == 'side':
            arm = np.zeros_like(self.alpha)
            for (ax, ay, ar), (bx, by, br) in zip(self.arm, self.arm[1:]):
                t = np.clip(((XS - ax) * (bx - ax) + (YS - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
                arm |= np.hypot(XS - ax - t * (bx - ax), YS - ay - t * (by - ay)) <= ar + t * (br - ar) + .2
            self.arms = arm & rest
        else:
            red, green, blue = parts[..., 0], parts[..., 1], parts[..., 2]
            arms = ((red > 200) & (green > 200) & (blue < 60)) | ((red > 200) & (blue > 200) & (green < 60))
            first = np.argmax(arms.any(1))
            # The shoulders above the first row of the map go up straight.
            for y in range(first): arms[y] = arms[first + 2]
            self.arms = arms & rest
            if self.krogan:
                # The hump beside the head is no shoulder yet.
                self.arms &= YS >= self.collar - 7
            # Whatever stands apart from the body is the edge of an arm or a hand.
            for y in range(self.collar, self.crotch + 24):
                xs = np.nonzero(rest[y] & ~self.arms[y])[0]
                for run in np.split(xs, np.nonzero(np.diff(xs) > 1)[0] + 1):
                    if len(run) and np.abs(run - 31.5).min() > 9 + 4 * self.krogan: self.arms[y, run] = True
        self.legs = rest & ~self.arms & (YS >= self.crotch)
        self.torso = rest & ~self.arms & ~self.legs
        self.middle = 31.5

    def run(self, mask, y):
        found = np.nonzero(mask[y])[0]
        return (found[0], found[-1]) if len(found) else None

# ---- Colors

def rgb(color): return np.array([int(color[i:i + 2], 16) for i in (1, 3, 5)], float)

def ramp(color, shine=0):
    """Outline and five tones. Shadows are cooler, lights are warmer."""
    base, tones = rgb(color), []
    # White needs room for its lights.
    if base.max() > 205: base = base * (205 / base.max())
    for factor, cool, warm in ((.26, 10, 0), (.5, 8, 0), (.74, 4, 0), (1, 0, 0), (1.2 + shine * .15, 0, 8), (1.42 + shine * .4, 0, 14)):
        tones.append(np.clip(base * factor + np.array([warm, warm * .7, cool]) + (shine * 14 if factor > 1.3 else 0), 0, 255))
    return tones

class Canvas:
    def __init__(self, body):
        self.body, self.out = body, np.zeros((HIGH, WIDE, 4), np.uint8)

    def cylinder(self, mask):
        shade = np.zeros((HIGH, WIDE))
        for y in np.nonzero(mask.any(1))[0]:
            xs = np.nonzero(mask[y])[0]
            for run in np.split(xs, np.nonzero(np.diff(xs) > 1)[0] + 1):
                t = (run - run[0] + .5) / len(run)
                shade[y, run] = 1 - np.abs(t - .4) * 1.75
        return shade

    def cloth(self, mask, color, rough=.45, shine=0, edge=True, lift=0):
        """Fills an area with cloth that is shaded like the body below it."""
        mask = mask & (YS < HIGH)
        if not mask.any(): return
        tones, body = ramp(color, shine), self.body
        light = np.where(body.alpha, body.light, .45)
        shade = self.cylinder(mask) * (1 - rough) + light * rough + lift
        level = np.digitize(shade, (.17, .37, .62, .84) if not shine else (.2, .42, .62, .78)) + 1
        for i in range(1, 6): self.put(mask & (level == i), tones[i])
        if edge:
            solid = body.alpha | (self.out[..., 3] > 0)
            self.put(mask & neighbours(~solid), tones[0])
            # Where it ends on the body or on another garment.
            self.put(mask & ~neighbours(~solid) & neighbours(~mask & solid), tones[1])

    def put(self, mask, color):
        if isinstance(color, str): color = rgb(color)
        self.out[mask, :3] = np.round(color); self.out[mask, 3] = 255

    def dot(self, x, y, color, only=None):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < WIDE and 0 <= y < HIGH and (only is None or only[y, x]): self.put((XS == x) & (YS == y), color)

    def line(self, x0, y0, x1, y1, color, only, wide=1):
        steps = int(max(abs(x1 - x0), abs(y1 - y0), 1))
        for i in range(steps + 1):
            for w in range(wide): self.dot(x0 + (x1 - x0) * i / steps + w, y0 + (y1 - y0) * i / steps, color, only)

# ---- Garments

def tone(color, i, shine=0): return ramp(color, shine)[i]

def draw_outfit(body, look):
    c, b, view = Canvas(body), body, body.view
    get = look.get
    top, pants = get('top'), get('pants')
    side, front = view == 'side', view == 'south'
    legs = b.legs | (b.torso & (YS >= b.belt))
    feet = b.legs & (YS >= b.ankle)
    m = b.middle
    if pants:
        area = legs & (YS < b.ankle + 2)
        if get('shorts'): area &= YS < b.knee - 4
        c.cloth(area, pants, .5)
        dark, lit = tone(pants, 1), tone(pants, 4)
        # Folds behind the knee and above the boots.
        for y in (b.knee - 1, b.knee + 2, b.ankle - 5):
            row = b.run(area, y)
            if row:
                if side: c.line(row[0] + 1, y, row[0] + 4, y + 1, dark, area)
                else:
                    for x, d in ((row[0] + 2, 1), (row[1] - 2, -1)): c.line(x, y, x + 3 * d, y + 1, dark, area)
        if get('stripe'):
            for y in range(b.belt + 2, b.ankle):
                row = b.run(area, y)
                if not row: continue
                if side: c.dot((row[0] + row[1]) / 2 - 1, y, get('stripe'), area & ~b.arms)
                else:
                    for x in (row[0] + 1, row[1] - 1): c.dot(x, y, get('stripe'), area)
        if get('knees'):
            pad = area & (np.abs(YS - b.knee) < 4)
            if side:
                keep = np.zeros_like(pad)
                for y in np.nonzero(pad.any(1))[0]:
                    row = b.run(pad, y); keep[y, row[0] + 2:row[1] + 1] = True
                pad &= keep
            if view != 'north': c.cloth(pad, get('knees'), .2)
        if get('cargo'):
            pocket = area & (YS >= b.crotch + 8) & (YS < b.crotch + 16)
            for y in np.nonzero(pocket.any(1))[0]:
                row = b.run(area, y)
                spans = [((row[0] + row[1]) // 2 - 3, (row[0] + row[1]) // 2 + 2)] if side else [(row[0], row[0] + 4), (row[1] - 4, row[1])]
                for x0, x1 in spans:
                    for x in range(x0, x1 + 1):
                        c.dot(x, y, tone(get('cargo'), 1 if y in (b.crotch + 8, b.crotch + 10, b.crotch + 15) or x in (x0, x1) else 3), pocket)
    if get('boots'):
        high = get('boot_high', 10)
        area = b.legs & (YS >= b.ankle - high)
        c.cloth(area, get('boots'), .35)
        c.put(area & (YS == b.ankle - high) & c.body.alpha, tone(get('boots'), 4))
        c.put(area & (YS == b.ankle - high + 1), tone(get('boots'), 1))
        bottom = max(np.nonzero(b.alpha.any(1))[0])
        c.put(area & (YS >= bottom - 1), tone(get('boots'), 0))
        if get('wraps'):
            for y in range(b.ankle - high + 3, b.ankle + 3, 3): c.put(area & ((YS + XS // 3) == y + 10), tone(get('boots'), 1))
    # Coats, robes and skirts: from the belt down to a row, over the legs.
    skirt = get('skirt')
    if skirt:
        color, hem = skirt.get('color', top), int(b.crotch + (b.ankle - b.crotch) * skirt['long'])
        area = np.zeros_like(b.alpha)
        for y in range(b.belt - 1, hem + 1):
            near = b.run(b.torso | b.legs, min(y, b.crotch + 14)) or (24, 39)
            grow = 1 + skirt.get('flare', 2) * max(0, y - b.belt) / 26
            left, right = near[0] - grow, near[1] + grow
            if side: left, right = near[0] - grow * .8, near[1] + grow * .5
            # A torn or slanted edge.
            limit = hem - (skirt.get('rag', 0) * ((XS[y] * 7 + 3) % 5)) - (np.abs(XS[y] - m) * skirt.get('slant', 0))
            area[y] = (XS[y] >= left) & (XS[y] <= right) & (y <= limit)
        opening = skirt.get('open', 0)
        if opening and not side and front:
            area &= np.abs(XS - m) > opening * np.clip((YS - b.belt) / 16, .3, 1.3)
        if opening and side:
            edge = np.array([(b.run(area, y) or (0, 0))[1] for y in range(HIGH)])[:, None]
            area &= XS < edge - opening * .7
        if skirt.get('tabard'):
            area &= (np.abs(XS - m) < 6) if not side else (np.abs(XS - 34) > 5) | (YS < b.crotch)
        whole = area
        area = area & ~b.arms
        c.cloth(area, color, .12)
        for i, x in enumerate(range(4, 60, 6 if side else 7)):
            fold = area & (np.abs(XS - x - (YS - b.belt) * (x - m) * .006) < .55) & (YS > b.belt + 6 + i % 3 * 4)
            c.put(fold & ~neighbours(~area), tone(color, 2 if i % 2 else 1))
        if skirt.get('trim'):
            last = np.where(whole.any(0), HIGH - 1 - np.argmax(whole[::-1], 0), -9)[None]
            last = np.where(last < hem - 8, -9, last)
            c.put(area & (YS >= last - 1) & (last > 0), skirt['trim']); c.put(area & (YS == last), tone(skirt['trim'], 2))
    if top:
        area = b.torso & (YS < b.belt + 2)
        if get('low'): area &= YS > b.collar + get('low')
        c.cloth(area, top, get('rough', .4))
        if get('crop'): c.out[area & (YS > b.belt - get('crop'))] = 0
        wide = lambda y: b.run(area, y)
        chest = b.collar + (b.belt - b.collar) * .32
        face = area & ((XS > 31) if side else True)
        if get('yoke'): c.cloth(area & (YS < b.collar + 9), get('yoke'), .3)
        if get('inner') and (front or side):
            strip = area & ((np.abs(XS - m) < get('open', 3) - (get('close', 0) * (YS - b.collar) / 30)) if front else False)
            if side:
                edge = np.array([(wide(y) or (0, 0))[1] for y in range(HIGH)])[:, None]
                strip = area & (XS > edge - max(1, get('open', 3) - 2))
            c.cloth(strip, get('inner'), .4, edge=False)
            if front:
                c.put(area & ~strip & neighbours(strip), tone(get('lapel', top), 4 if get('lapel') else 1))
                if get('lapel'):
                    flap = area & ~strip & neighbours(strip, 3) & (YS < chest + 6)
                    c.cloth(flap, get('lapel'), .2, edge=False)
        if get('zip') and front: c.put(area & (XS == 31), get('zip')); c.put(area & (XS == 32), tone(top, 1))
        if get('seam'):
            if side: c.line(35, b.collar + 6, 34, b.belt, tone(top, 1), area)
            else:
                for d in (-1, 1): c.line(m + d * 4, b.collar + 5, m + d * 5, b.belt, get('seam'), area)
        if get('pockets') and front:
            for d in (-1, 1):
                x = int(round(m + d * 5.5)) - 2
                for y in range(int(chest), int(chest) + 6):
                    for px in range(x, x + 5): c.dot(px, y, tone(get('pockets'), 1 if y in (int(chest) + 2, int(chest) + 5) else 4 if y == int(chest) else 3), area)
        if get('band'):
            row = int(chest) + get('band_low', 0)
            c.put(area & (YS >= row) & (YS < row + get('band_high', 2)), get('band')); c.put(area & (YS == row + get('band_high', 2)), tone(top, 1))
        if get('sash'):
            for w in range(4):
                shift = (YS - b.collar) * .62
                at = m - 9 + shift if view != 'north' else m + 9 - shift
                if side: at = 27 + shift * .5
                c.put(area & (np.abs(XS - at - w) < .6), tone(get('sash'), (2, 4, 3, 1)[w]))
        if get('harness'):
            for d in (-1, 1):
                for w in range(2):
                    if side:
                        if d > 0: c.put(area & (np.abs(XS - 33 - w) < .5) & (YS >= b.collar), tone(get('harness'), 3 - w))
                    else: c.put(area & (np.abs(XS - (m + d * (6.5 - (YS - b.collar) * (.12 if front else .3)) + w - .5)) < .6), tone(get('harness'), 4 - 2 * w))
            c.put(area & (YS == int(chest) + 7), tone(get('harness'), 3)); c.put(area & (YS == int(chest) + 8), tone(get('harness'), 1))
        if get('emblem') and front:
            x, y = int(m + 6), int(chest)
            for dx, dy in ((0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (1, 2)): c.dot(x + dx - 1, y + dy, get('emblem'), area)
        if get('emblem') and view == 'north':
            for dx in range(-3, 5): c.dot(31 + dx, chest + 2, get('emblem'), area); c.dot(31 + dx, chest + 3, tone(get('emblem'), 2), area)
        if get('apron') and view != 'north':
            panel = (b.torso | b.legs) & (YS > chest) & (YS < b.knee - 4)
            if front: panel = (np.abs(XS - m) < 8.5) & (YS > chest) & (YS < b.knee - 4) & ~b.arms
            else:
                edge = np.array([(b.run((b.torso | b.legs), y) or (0, 0))[1] for y in range(HIGH)])[:, None]
                panel &= XS > edge - 4
            c.cloth(panel, get('apron'), .15)
            if front:
                for y in (b.belt + 8, b.belt + 9): c.put(panel & (YS == y) & (np.abs(XS - m) < 6), tone(get('apron'), 1 if y % 2 else 4))
                for d in (-1, 1): c.line(m + d * 7, chest, m + d * 5, b.collar, tone(get('apron'), 2), area)
    if get('belt'):
        waist = (b.torso | b.legs) & (YS >= b.belt) & (YS < b.belt + 3)
        if skirt: waist = neighbours(waist) & (YS >= b.belt) & (YS < b.belt + 3) & ~b.arms
        c.cloth(waist, get('belt'), .1)
        if front:
            c.put(waist & (np.abs(XS - m) < 2), get('buckle', '#B9BEC6'))
        if get('pouches'):
            row = b.run(waist, b.belt + 1)
            if row:
                spots = [int((row[0] + row[1]) / 2) - 5] if side else [row[0], row[0] + 5, row[1] - 9, row[1] - 4]
                for x in spots:
                    bag = (XS >= x) & (XS < x + 4) & (YS >= b.belt + 1) & (YS < b.belt + 7) & ~b.arms
                    c.cloth(bag, get('pouches'), .1); c.put(bag & (YS == b.belt + 3), tone(get('pouches'), 1))
    # Sleeves lie over everything else, because the arms hang in front.
    sleeve = get('sleeve', 1 if top else 0)
    color = get('sleeves', top)
    if sleeve and color:
        shoulder = np.nonzero(b.arms.any(1))[0][0]
        end = b.wrist + 1 if sleeve >= 1 else int(shoulder + (b.wrist - shoulder) * sleeve)
        area = b.arms & (YS < end)
        c.cloth(area, color, get('rough', .4))
        elbow = int((shoulder + b.wrist) / 2) + 2
        if sleeve > .5:
            for y in (elbow, elbow + 3):
                for x0, x1 in ((0, 31), (32, 63)) if not side else ((0, 63),):
                    row = b.run(area & (XS >= x0) & (XS <= x1), y)
                    if row: c.line(row[0] + 1, y, row[0] + 4, y + 1, tone(color, 1), area)
        c.put(area & (YS == end - 1), tone(get('cuff', color), 2)); 
        if get('cuff'): c.put(area & (YS >= end - 3) & (YS < end - 1), get('cuff'))
        if get('patch'):
            for y in range(shoulder + 8, shoulder + 11):
                for x0, x1 in ((0, 31), (32, 63)) if not side else ((0, 63),):
                    row = b.run(area & (XS >= x0) & (XS <= x1), y)
                    if row: c.line(row[0] + 2, y, row[1] - 2, y, tone(get('patch'), 3 if y > shoulder + 8 else 4), area)
        if get('arm_line'):
            for y in range(shoulder + 3, end - 1):
                for x0, x1, d in ((0, 31, 0), (32, 63, 1)) if not side else ((0, 63, 2),):
                    row = b.run(area & (XS >= x0) & (XS <= x1), y)
                    if row: c.dot((row[0] + 2, row[1] - 2, (row[0] + row[1]) // 2)[d], y, get('arm_line'), area)
    if get('pads'):
        shoulder = np.nonzero(b.arms.any(1))[0][0]
        c.cloth(neighbours(b.arms & (YS < shoulder + 9)) & (YS < shoulder + 9) & ~b.head, get('pads'), .15, shine=1)
    if get('gloves'):
        area = b.arms & (YS >= b.wrist - get('glove_high', 0))
        c.cloth(area, get('gloves'), .6)
        c.put(area & (YS == b.wrist - get('glove_high', 0)), tone(get('gloves'), 4))
    if get('collar_color'):
        # Around the neck, or lying on the hump of a krogan.
        size = get('collar_high', 3)
        ring = b.alpha & (YS >= b.collar - size + 1) & (YS <= b.collar + 1) & ~b.arms
        if side:
            row = b.run(b.head, b.collar - 1) or (28, 36)
            if not b.krogan: ring &= (XS >= row[0] - 2) & (XS <= row[1] + 2)
            else: ring &= XS > 38
        elif not b.krogan: ring &= np.abs(XS - m) < 8
        else: ring &= np.abs(XS - m) < 12
        if front and get('v'): ring &= np.abs(XS - m) > 2
        c.cloth(ring, get('collar_color'), .2)
    if get('hood'):
        draw_hood(c, b, get('hood'), get('hood_trim'), get('glass'))
    return c.out

def draw_hood(c, b, color, trim, glass):
    """The hood and the glass of an environment suit, or a hood without glass."""
    side, front = b.view == 'side', b.view == 'south'
    box = b.south if not side else b.side
    head = b.head if not (b.krogan and b.view == 'north') else b.alpha & (YS < b.collar)
    shape = neighbours(head & (YS >= b.crown - 2), 1) & (YS <= box[3])
    if front:
        middle = b.middle
        opening = (((XS - middle) / 5.6) ** 2 + ((YS - b.eye - 1) / 7.2) ** 2) <= 1
    elif side:
        opening = (XS > b.face - 3 - (YS - b.eye) * .1) & (np.abs(YS - b.eye - 1) < 7)
    else: opening = np.zeros_like(shape)
    if b.krogan and front: opening = (((XS - 31.5) / 10) ** 2 + ((YS - b.eye - 2) / 9.5) ** 2) <= 1
    cloth = shape & ~opening
    c.cloth(cloth, color, .25)
    if b.view == 'north':
        # The cloth hangs in folds from the back of the head.
        for d in (-1, 1):
            c.line(b.middle + d * 2, b.eye - 3, b.middle + d * 4, box[3], tone(color, 2), cloth & ~neighbours(~cloth))
            c.line(b.middle + d * .6, b.eye + 2, b.middle + d * 1, box[3] - 1, tone(color, 4), cloth)
    rim = cloth & neighbours(opening & shape)
    if trim: c.put(rim, trim)
    if glass:
        area = opening & shape
        c.cloth(area, tone_text(glass, .55), .1, edge=False)
        c.put(area & neighbours(~area), tone(glass, 1))
        # Two eyes shine through, and a small lamp below shows when they speak.
        if front:
            for d in (-1, 1): c.line(b.middle + d * 3 - .5, b.eye, b.middle + d * 3 + .5, b.eye, '#E9F6FF', area)
            c.line(b.middle - .5, b.eye + 6, b.middle + .5, b.eye + 6, '#D9DEE6', area)
        elif side:
            c.line(b.face - 1, b.eye, b.face, b.eye, '#E9F6FF', area); c.dot(b.face, b.eye + 6, '#D9DEE6', area)

def draw_armor(body, look):
    """Plates over whatever else is worn."""
    c, b, view = Canvas(body), body, body.view
    main, dark, light, weight = look['plate'], look['under'], look['light'], look['weight']
    side, front, m = view == 'side', view == 'south', b.middle
    shoulder = np.nonzero(b.arms.any(1))[0][0]
    chest = b.torso & (YS >= b.collar) & (YS < b.belt + 1)
    c.cloth(chest, dark, .35)
    upper = chest & (YS >= b.collar + 1) & (YS < b.collar + 17)
    if not side: upper &= np.abs(XS - m) < 10 + weight + (4 if b.krogan else 0)
    c.cloth(neighbours(upper) & ~b.head & ~b.arms if weight > 1 else upper, main, .2, shine=1)
    if front:
        c.put(upper & (np.abs(XS - m) < 1), tone(main, 1)); c.put(upper & (YS == b.collar + 8), tone(main, 1))
        c.put(upper & (YS == b.collar + 9) & (np.abs(XS - m) > 2) & (np.abs(XS - m) < 7), light)
    elif view == 'north':
        c.put(upper & (np.abs(XS - m) < 2), tone(dark, 2)); c.put(upper & (YS == b.collar + 12), tone(main, 1)); c.put(upper & (YS == b.collar + 6) & (np.abs(XS - m) < 2), light)
    else: c.put(upper & (YS == b.collar + 9), tone(main, 1)); c.put(upper & (YS == b.collar + 8) & (XS > 36), light)
    # The stomach is made of narrow plates.
    for y in range(b.collar + 18, b.belt, 5):
        c.cloth(chest & (YS >= y) & (YS < y + 4) & ((np.abs(XS - m) < 7) if not side else (XS > 30)), main if weight > 1 else tone_text(main, .8), .2, shine=1)
    pads = b.arms & (YS >= shoulder) & (YS < shoulder + 7 + weight)
    c.cloth(neighbours(pads, 1 if weight < 3 else 2) & ~b.head & (YS < shoulder + 8 + weight) & (YS >= shoulder - (1 if weight < 3 else 2)), main, .15, shine=1)
    c.put(pads & (YS == shoulder + 4 + weight), light)
    if weight > 1:
        guard = b.arms & (YS > b.wrist - 13) & (YS <= b.wrist)
        c.cloth(guard, main, .2, shine=1); c.put(guard & (YS == b.wrist - 6), tone(main, 1))
        thigh = b.legs & (YS > b.crotch + 3) & (YS < b.knee - 7)
        c.cloth(thigh, main, .3, shine=1)
        shin = b.legs & (YS > b.knee + 3) & (YS < b.ankle)
        c.cloth(shin, main, .3, shine=1); c.put(shin & (YS == b.knee + 6), light)
    belt = (b.torso | b.legs) & (YS >= b.belt) & (YS < b.belt + 3)
    c.cloth(belt, dark, .1)
    if weight > 2:
        c.cloth((b.torso | b.legs) & (YS >= b.belt + 3) & (YS < b.crotch + 3), main, .2, shine=1)
        knee = b.legs & (np.abs(YS - b.knee + 1) < 5)
        c.cloth(knee, dark, .2); c.cloth(neighbours(knee & (np.abs(YS - b.knee + 1) < 3)) & (YS >= b.knee - 4) & (YS <= b.knee + 2) & (b.alpha | True) & neighbours(b.legs), main, .1, shine=1)
        boots = b.legs & (YS >= b.ankle)
        c.cloth(boots, main, .3, shine=1)
        collar = b.alpha & (YS >= b.collar - 3) & (YS <= b.collar + 1) & ((np.abs(XS - m) < 9) if not side else True) & ~b.arms
        if not b.krogan: c.cloth(collar, main, .1, shine=1)
    return c.out

def tone_text(color, factor): return '#%02X%02X%02X' % tuple(int(round(min(255, v * factor))) for v in rgb(color))

def draw_helmet(body, look):
    c, b, view = Canvas(body), body, body.view
    side, front, m = view == 'side', view == 'south', b.middle
    main, light, glass, closed = look['plate'], look['light'], look['glass'], look['closed']
    box = b.side if side else b.south
    if b.krogan and view == 'north': shell = b.alpha & (YS < b.crown + 9) & (np.abs(XS - m) < 13)
    else:
        shell = neighbours(b.head & (YS >= (b.crown if not closed else b.crown - 2)), 1) & (YS <= box[3] - 1)
        shell &= (YS > b.crown - 3)
    if b.krogan and front: shell &= np.abs(XS - m) < 11
    chin = b.eye + (11 if b.krogan else 8)
    if closed:
        if side and not b.krogan: shell &= (YS < chin + 3) | (XS > 26)
        c.cloth(shell, main, .12, shine=1)
    else:
        # Open at the face.
        if front: shell &= (YS < b.brow + 1) | ((np.abs(XS - m) > (6 if not b.krogan else 11)) & (YS < chin - 3))
        elif side: shell &= (YS < b.brow + 1) | ((XS < b.face - 6) & (YS < chin - 2))
        else: shell &= YS < chin
        c.cloth(shell, main, .12, shine=1)
    eyes = b.head & (np.abs(YS - b.eye) < (3 if closed else 2))
    if front: eyes &= np.abs(XS - m) < (6 if not b.krogan else 9)
    elif side: eyes = shell & (np.abs(YS - b.eye) < (3 if closed else 2)) & (XS > b.face - 4)
    else: eyes &= False
    if closed:
        c.cloth(eyes, glass, .05, shine=1, edge=False); c.put(neighbours(eyes) & ~eyes & shell, tone(main, 0))
        if front:
            c.line(m - 4, b.eye - 1, m - 1, b.eye - 1, tone(glass, 5, 1), eyes)
            for x in (-2, 0, 2): c.line(m + x - .5, chin - 2, m + x - .5, chin, tone(main, 0), shell)
    if front: c.put(shell & (np.abs(XS - m) < 1) & (YS < b.brow - 1), tone(main, 2 if closed else 5)); 
    if side: c.put(shell & (YS == b.brow - 1) & (XS < b.face - 1), tone(main, 1))
    if view == 'north': c.put(shell & (np.abs(XS - m) < 1), tone(main, 2))
    # One small light at the temple.
    if front: c.dot(m + 7 if not b.krogan else m + 12, b.eye + 2, light, shell)
    if side: c.line(b.face - 8, b.eye + 2, b.face - 7, b.eye + 2, light, shell)
    return c.out

def draw_face(body, look):
    c, b, view, kind = Canvas(body), body, body.view, look['kind']
    side, front, m, main = view == 'side', view == 'south', b.middle, look['color']
    wide = 9 if b.krogan else 6
    strap = b.head & (YS == b.eye) & ((XS < b.face - 3) if side else True)
    if kind in ('visor', 'goggles', 'shades'):
        thick = {'visor': 2, 'goggles': 3, 'shades': 2}[kind]
        if view == 'north' or side: c.put(strap & ~(neighbours(~b.alpha) & False), tone(look['strap'], 2))
        if front:
            area = b.head & (YS >= b.eye - 1) & (YS < b.eye - 1 + thick) & (np.abs(XS - m) < wide)
            if kind == 'visor': area &= XS > m - 1
            c.cloth(area, main, .05, shine=1, edge=False)
            if kind == 'visor':
                c.put(b.head & (YS == b.eye - 2) & (XS > m - 1) & (XS < m + wide + 2), tone(look['strap'], 2)); c.line(m + wide, b.eye - 2, m + wide, b.eye + 2, tone(look['strap'], 4), b.head); c.dot(m + 2, b.eye - 1, '#FFFFFF', area)
            else:
                c.put(b.head & (YS == b.eye - 2) & (np.abs(XS - m) < wide), tone(look['strap'], 1)); c.put(area & (np.abs(XS - m) < 1), tone(look['strap'], 1))
                for d in (-4, 2): c.dot(m + d, b.eye - 1, tone(main, 5, 1), area)
                if kind == 'goggles': c.put(b.head & (YS == b.eye + 2) & (np.abs(XS - m) < wide), tone(look['strap'], 1))
        if side:
            area = neighbours(b.head) & (YS >= b.eye - 1) & (YS < b.eye - 1 + thick) & (XS > b.face - 3)
            c.cloth(area, main, .05, shine=1, edge=False); c.put(b.head & (YS == b.eye - 2) & (XS > b.face - 4), tone(look['strap'], 1))
            c.put(b.head & (np.abs(XS - b.face + 4) < 1) & (np.abs(YS - b.eye) < 2), tone(look['strap'], 4))
    else:
        low = b.eye + (13 if b.krogan else 10)
        area = b.head & (YS > b.eye + 1) & (YS <= low)
        if kind == 'breather':
            if front: area &= np.abs(XS - m) < (7 if b.krogan else 4.6)
            elif side: area = neighbours(b.head) & (YS > b.eye + 2) & (YS <= low - 1) & (XS > b.face - 3)
            else: area &= False
            band = b.head & (YS == b.eye + 4) & ~area
            c.put(band, tone(look['strap'], 2)); c.cloth(area, main, .1, shine=1)
            if front:
                for d in (-1, 1): c.put(area & (np.abs(XS - m - d * 3) < 1.1) & (np.abs(YS - b.eye - 6) < 1.6), tone(look['strap'], 1)); c.dot(m + d * 3 - .4, b.eye + 5, look['light'], area)
            elif side: c.put(area & (np.abs(XS - b.face + 1) < 1.1) & (np.abs(YS - b.eye - 6) < 1.6), tone(look['strap'], 1)); c.dot(b.face - 1, b.eye + 5, look['light'], area)
        else:
            c.cloth(area, main, .35)
            for y in range(b.eye + 4, low, 3): c.put(area & ((YS * 3 + (XS if side else np.abs(XS - 31.5).astype(int))) // 3 == y) & ~neighbours(~area), tone(main, 1))
    return c.out

def draw_hat(body, look):
    c, b, view, kind, main = Canvas(body), body, body.view, look['kind'], look['color']
    side, front, m = view == 'side', view == 'south', b.middle
    head = b.head
    if b.krogan: head = b.alpha & (YS < b.brow + 2) & ((np.abs(XS - m) < 10) if not side else (XS > 42))
    if b.name.startswith('asari') and side: head = head & (XS > 24)
    if b.name.startswith('turian') and side: head = head & (XS > 28)
    rows = neighbours(head & (YS >= b.crown))
    if kind == 'headset':
        band = neighbours(head & (YS >= b.crown)) & ~(head & ~neighbours(~head)) & (YS < b.eye)
        if side: band = head & (np.abs(XS - (b.face - 9)) < 1.2) & (YS < b.eye)
        c.put(band & (YS >= b.crown - 1), tone(main, 2))
        if side:
            ear = np.hypot(XS - b.face + 9, YS - b.eye - 1) < 3.2
            c.cloth(ear, main, 0); c.line(b.face - 7, b.eye + 3, b.face - 1, b.eye + 6, tone(main, 1), None); c.dot(b.face - 9, b.eye + 1, look['trim'])
        else:
            row = b.run(b.head, b.eye) or b.run(head, b.brow)
            for x, d in ((row[0], -1), (row[1], 1)): c.cloth((np.abs(XS - x - d * .5) < 1.6) & (np.abs(YS - b.eye - 1) < 3), main, 0); c.dot(x + d, b.eye + 1, look['trim'])
            if front: c.line(row[1], b.eye + 3, m + 2, b.eye + 7, tone(main, 1), None)
        return c.out
    end = {'cap': b.brow, 'beanie': b.brow + 1, 'beret': b.brow - 1, 'band': b.brow + 1}[kind]
    if view == 'north' and kind != 'band': end += 2
    if kind == 'band':
        area = rows & (YS > b.brow - 3) & (YS <= end); c.cloth(area, main, .1)
        if view == 'north':
            for d in (0, 3): c.line(m + d, end, m + d + 1, end + 7, tone(main, 3 - d // 2), None)
        if side:
            row = b.run(area, end - 1); c.line(row[0], end - 1, row[0] - 3, end + 5, tone(main, 3), None); c.line(row[0] + 1, end, row[0] - 1, end + 6, tone(main, 1), None)
        return c.out
    area = rows & (YS <= end)
    if kind == 'beret':
        area = neighbours(area) & (YS <= end)
        if front: area |= (np.hypot((XS - m + 7) / 1.3, YS - end + 3) < 3.4) & (YS <= end + 1)
        elif view == 'north': area |= (np.hypot((XS - m - 7) / 1.3, YS - end + 3) < 3.4)
        else: area |= (np.hypot((XS - b.face + 10) / 2, YS - end + 3) < 3.2)
    c.cloth(area, main, .15)
    if kind == 'beanie':
        c.cloth(area & (YS > end - 3), look['trim'], .1)
        for x in range(0, 64, 3): c.put(area & (XS == x) & (YS <= end - 3) & ~neighbours(~area), tone(main, 2))
    if kind == 'beret':
        c.put(area & (YS == end), tone(main, 1))
        if front: c.dot(m + 4, end - 2, look['trim']); c.dot(m + 5, end - 2, look['trim']); c.dot(m + 4, end - 3, look['trim'])
    if kind == 'cap':
        c.put(area & (YS == end - 2) & ~neighbours(~area), look['trim'])
        if front:
            brim = (np.abs(XS - m) < (7 if not b.krogan else 10)) & (YS >= end) & (YS <= end + 1)
            c.cloth(brim, look['brim'], 0); c.put(brim & (YS == end + 1), tone(look['brim'], 0)); c.line(m - 1, end - 4, m + 1, end - 4, look['trim'], area)
        elif side:
            brim = (XS > b.face - 2) & (XS <= b.face + 7) & (YS >= end) & (YS <= end + 1)
            c.cloth(brim, look['brim'], 0); c.put(brim & (YS == end + 1), tone(look['brim'], 0))
    return c.out

# ---- What there is. "outfit" lines are read by draw_outfit() and so on.

LOOKS = {
    # For everyone, in the Outfitter.
    'plain_clothes': ('outfit', dict(top='#7C8794', pants='#3E4654', boots='#2C2A2E', boot_high=4, collar_color='#5E6875', belt='#2B2622')),
    'station_jumpsuit': ('outfit', dict(top='#5B6E84', pants='#5B6E84', boots='#2B2D33', zip='#C9CED6', collar_color='#435265', belt='#30353E', pockets='#506277', patch='#D9A441')),
    'work_overalls': ('outfit', dict(top='#A8A08E', pants='#B4682D', boots='#3B2C22', sleeve=.45, harness='#C27434', apron=None, cargo='#9C5824', belt='#6B3D1B', collar_color='#8F8877')),
    'leather_jacket': ('outfit', dict(top='#5A3B2B', pants='#33363F', boots='#26211F', boot_high=12, inner='#B7B2A8', open=4, close=1, lapel='#6E4A36', collar_color='#6E4A36', belt='#1F1B19', cuff='#432B1F')),
    'evening_wear': ('outfit', dict(top='#23262F', pants='#20222A', boots='#15151A', boot_high=2, inner='#E4E2DC', open=3, close=2.4, lapel='#3A3E4C', collar_color='#E4E2DC', collar_high=2, cuff='#E4E2DC', emblem='#8E2B3A')),
    'long_coat': ('outfit', dict(top='#4A4F45', pants='#2E3036', boots='#211F20', boot_high=14, inner='#8B8878', open=3, lapel='#5C6256', collar_color='#5C6256', collar_high=4, skirt=dict(long=.62, flare=3, open=4), belt='#2A2723')),
    'sports_wear': ('outfit', dict(top='#C9CDD2', pants='#2F5E8C', shorts=True, sleeve=.35, boots='#D5D8DC', boot_high=2, band='#2F5E8C', band_low=2, stripe='#C9CDD2')),
    'traveller_robe': ('outfit', dict(top='#8C7A5E', pants='#5A4E3E', boots='#3C3027', boot_high=9, skirt=dict(long=.8, flare=3, trim='#C4A25C'), sash='#5B3A2E', belt='#5B3A2E', buckle='#C4A25C', cuff='#C4A25C', collar_color='#A08D6D')),
    # Human backgrounds
    'alliance_fatigues': ('outfit', dict(top='#33507A', pants='#2B3D5C', boots='#1D1F26', boot_high=14, zip='#8FA5C4', yoke='#24395A', collar_color='#24395A', patch='#D9B44A', pockets='#2D476C', belt='#1D2230', cargo='#24344F', knees='#1D2230')),
    'flight_suit': ('outfit', dict(top='#D07A2C', pants='#D07A2C', boots='#2A2A30', boot_high=12, zip='#F0E6D2', harness='#3A3D46', collar_color='#3A3D46', gloves='#33353D', patch='#E9ECF0', belt='#3A3D46', stripe='#E9ECF0')),
    'patched_overalls': ('outfit', dict(top='#8B8F76', pants='#55624A', boots='#40332A', boot_high=10, sleeve=.55, harness='#55624A', cargo='#7A5A3A', knees='#8A6B45', belt='#3A2C20', pouches='#7A5A3A', collar_color='#747860', gloves='#6B5138')),
    'medic_scrubs': ('outfit', dict(top='#E6EAEC', pants='#BFD3D6', boots='#EEF1F2', boot_high=3, sleeve=.5, sleeves='#3FA39A', yoke='#3FA39A', emblem='#D2413C', collar_color='#2F857D', v=True, gloves='#8FD0CB', belt='#3FA39A', buckle='#E6EAEC')),
    'drifter_jacket': ('outfit', dict(top='#6B5B46', pants='#474A52', boots='#33291F', boot_high=13, wraps=True, inner='#A34A35', open=4, collar_color='#A34A35', collar_high=5, patch='#474A52', cuff='#4C402F', knees='#5B4B38', belt='#2A2019')),
    # Asari backgrounds
    'merchant_dress': ('outfit', dict(top='#7A2F4E', pants='#3A1E30', boots='#B08A46', boot_high=5, skirt=dict(long=.92, flare=2, slant=.0, trim='#D9B25C'), sash='#D9B25C', belt='#D9B25C', buckle='#F3E3B0', sleeve=.55, cuff='#D9B25C', low=2)),
    'huntress_leathers': ('outfit', dict(top='#33305A', pants='#26243F', boots='#1B1A2B', boot_high=20, seam='#7F78D6', harness='#17162A', pads='#5B55A8', gloves='#1B1A2B', glove_high=8, arm_line='#7F78D6', belt='#17162A', pouches='#26243F', collar_color='#1B1A2B', stripe='#5B55A8')),
    'acolyte_robe': ('outfit', dict(top='#DDE3EA', pants='#A9B6C6', boots='#8FA0B4', boot_high=4, skirt=dict(long=.95, flare=3, trim='#4C8BC0'), belt='#4C8BC0', buckle='#DCEBF7', cuff='#4C8BC0', collar_color='#4C8BC0', collar_high=3, band='#4C8BC0', band_high=1)),
    'embassy_attire': ('outfit', dict(top='#2E6E78', pants='#1F3E48', boots='#1A2C33', boot_high=7, seam='#E3D9B8', skirt=dict(long=.5, flare=2, open=5, trim='#E3D9B8'), collar_color='#E3D9B8', cuff='#E3D9B8', belt='#1F3E48', emblem='#E3D9B8')),
    'academy_uniform': ('outfit', dict(top='#EDEFF3', pants='#4B3F86', boots='#332B5E', boot_high=16, yoke='#4B3F86', seam='#4B3F86', arm_line='#4B3F86', collar_color='#332B5E', gloves='#4B3F86', belt='#332B5E', buckle='#B7A8F2')),
    # Turian backgrounds
    'guard_uniform': ('outfit', dict(top='#2E4C7E', pants='#20293B', boots='#14171F', boot_high=16, yoke='#1B2436', pads='#3E5F96', band='#E2E7EE', band_low=3, belt='#14171F', pouches='#20293B', gloves='#14171F', patch='#E2E7EE', collar_color='#1B2436')),
    'legion_fatigues': ('outfit', dict(top='#5E2F2C', pants='#3C2A29', boots='#211A1A', boot_high=18, seam='#A3524A', pads='#8C4038', knees='#8C4038', belt='#211A1A', buckle='#C9A35A', gloves='#2B2120', collar_color='#3C2A29', arm_line='#A3524A')),
    'plain_wrap': ('outfit', dict(top='#8D8776', pants='#5C574B', boots='#4A4238', boot_high=18, wraps=True, sash='#6B6455', sleeve=.4, skirt=dict(long=.3, flare=1, rag=1), belt='#3B342B', gloves='#6B6455', glove_high=10)),
    'fleet_coveralls': ('outfit', dict(top='#4F6A5A', pants='#4F6A5A', boots='#24282A', boot_high=10, zip='#C7D0C9', cargo='#3F5648', pockets='#3F5648', patch='#D98C2E', belt='#2A302D', pouches='#6A5236', gloves='#D98C2E', collar_color='#3F5648')),
    'supply_uniform': ('outfit', dict(top='#A39573', pants='#6B6048', boots='#2E2920', boot_high=14, sash='#4A412F', pockets='#8E8061', collar_color='#4A412F', belt='#2E2920', pouches='#4A412F', cuff='#4A412F', stripe='#A39573')),
    # Krogan backgrounds
    'mercenary_harness': ('outfit', dict(top='#3A3D42', pants='#4A4036', boots='#24211E', boot_high=16, sleeve=0, harness='#B5392B', belt='#24211E', buckle='#B5392B', pouches='#5A4B38', knees='#5C6066', gloves='#2B2825', glove_high=12, pads='#6B6F76')),
    'clan_hides': ('outfit', dict(top='#7A5C3C', pants='#5A422B', boots='#3E2D1E', boot_high=18, wraps=True, sleeve=0, pads='#C9BB98', skirt=dict(long=.35, flare=2, rag=1.2, color='#6B4E32'), sash='#C9BB98', belt='#3E2D1E', buckle='#E4DABD')),
    'pit_wraps': ('outfit', dict(top=None, pants='#6E2420', boots='#B9AD93', boot_high=20, wraps=True, belt='#D0A84A', buckle='#F0DA94', gloves='#B9AD93', glove_high=16, skirt=dict(long=.3, tabard=True, color='#8E302A', flare=0))),
    'hauler_apron': ('outfit', dict(top='#8A8F96', pants='#3F4650', boots='#2A2623', boot_high=14, sleeve=.3, apron='#C98A2B', belt='#5A3F18', gloves='#5E4A34', glove_high=6, knees='#5E4A34')),
    'shaman_robe': ('outfit', dict(top='#33424A', pants='#26313A', boots='#1D252C', boot_high=8, skirt=dict(long=.85, flare=2, rag=.6, trim='#7FB7A6'), sash='#7FB7A6', pads='#D8CDAE', belt='#A08852', buckle='#D8CDAE', sleeve=.6, cuff='#7FB7A6')),
    # Salarian backgrounds
    'lab_coat': ('outfit', dict(top='#E9EDEF', pants='#55616B', boots='#2F363C', boot_high=5, inner='#4E8F87', open=3, lapel='#F6F8F9', skirt=dict(long=.5, flare=2, open=4), collar_color='#F6F8F9', gloves='#4E8F87', emblem='#4E8F87', cuff='#C6CED2')),
    'informant_suit': ('outfit', dict(top='#2A2D30', pants='#212427', boots='#131517', boot_high=16, seam='#5E8C3A', arm_line='#5E8C3A', collar_color='#131517', collar_high=5, belt='#131517', gloves='#131517', glove_high=6, pouches='#2A2D30', hood='#24272A')),
    'technician_suit': ('outfit', dict(top='#C9A227', pants='#4B5158', boots='#24282C', boot_high=12, yoke='#4B5158', zip='#24282C', cargo='#3B4147', knees='#C9A227', belt='#24282C', pouches='#6B4F2B', gloves='#4B5158', collar_color='#24282C', patch='#24282C')),
    'envoy_robes': ('outfit', dict(top='#5C2E5E', pants='#3B1F3E', boots='#2A162C', boot_high=5, skirt=dict(long=.97, flare=2, open=3, trim='#CFA85A'), inner='#D7C6E0', open=3, lapel='#CFA85A', collar_color='#CFA85A', collar_high=4, cuff='#CFA85A', belt='#CFA85A', buckle='#5C2E5E')),
    'field_medic_coat': ('outfit', dict(top='#A8B8A4', pants='#4F5C4E', boots='#2B312B', boot_high=16, zip='#E6ECE4', band='#D2413C', band_low=1, skirt=dict(long=.28, flare=1), belt='#2B312B', pouches='#D9DED7', gloves='#D9DED7', patch='#D2413C', collar_color='#7F907B')),
    # Quarian backgrounds. All of them are environment suits.
    'pilgrim_suit': ('outfit', dict(top='#4A3A66', pants='#3A3448', boots='#25222E', boot_high=22, wraps=True, harness='#B9A26A', belt='#25222E', buckle='#B9A26A', gloves='#25222E', glove_high=10, sash='#7E64A8', skirt=dict(long=.25, tabard=True, color='#7E64A8', flare=0), hood='#6A5291', hood_trim='#B9A26A', glass='#8E7FD0')),
    'engineer_suit': ('outfit', dict(top='#3E4F5C', pants='#333E48', boots='#22282E', boot_high=20, seam='#D98A2B', harness='#22282E', belt='#22282E', pouches='#8A5A22', gloves='#D98A2B', glove_high=3, knees='#D98A2B', hood='#C07A28', hood_trim='#E9D3A4', glass='#5CB0C9')),
    'salvager_suit': ('outfit', dict(top='#6B6A5A', pants='#4B4A40', boots='#2E2D27', boot_high=20, wraps=True, sash='#8A4B32', patch='#8A4B32', knees='#8E8B78', cargo='#3B3A32', belt='#2E2D27', pouches='#5A4632', gloves='#2E2D27', glove_high=8, hood='#8A4B32', hood_trim='#5A2F1F', glass='#C9B45C')),
    'marine_suit': ('outfit', dict(top='#7A2A2E', pants='#3A2D30', boots='#1F191B', boot_high=22, pads='#A33A3E', yoke='#3A2D30', harness='#1F191B', belt='#1F191B', pouches='#3A2D30', gloves='#1F191B', glove_high=12, knees='#A33A3E', hood='#8E3035', hood_trim='#D9DEE6', glass='#C7CFD9')),
    'dockhand_suit': ('outfit', dict(top='#2F6B62', pants='#2C4844', boots='#1E2B2A', boot_high=18, band='#E0C24A', band_low=3, band_high=3, stripe='#E0C24A', cargo='#243B38', belt='#1E2B2A', gloves='#E0C24A', collar_color='#1E2B2A', hood='#3B8076', hood_trim='#E0C24A', glass='#7FD0B4')),
    # Armor, from the Loadout. The helmets of the same makes.
    'armor_light': ('armor', dict(plate='#7D8894', under='#2B2F36', light='#4FB3FF', weight=1)),
    'armor_medium': ('armor', dict(plate='#5C6B7D', under='#22262D', light='#FF9A3C', weight=2)),
    'armor_heavy': ('armor', dict(plate='#4A4E55', under='#1B1D21', light='#FF5A3C', weight=3)),
    'helmet_light': ('helmet', dict(plate='#7D8894', light='#4FB3FF', glass='#4FB3FF', closed=False)),
    'helmet_medium': ('helmet', dict(plate='#5C6B7D', light='#FF9A3C', glass='#E08A2E', closed=True)),
    'helmet_heavy': ('helmet', dict(plate='#4A4E55', light='#FF5A3C', glass='#C8402F', closed=True)),
    # Face and Head, from the Outfitter. They only look good.
    'visor': ('face', dict(kind='visor', color='#4FB3FF', strap='#3A3F48')),
    'shades': ('face', dict(kind='shades', color='#23262D', strap='#15161A')),
    'goggles': ('face', dict(kind='goggles', color='#E0A23C', strap='#4A3B2C')),
    'breather': ('face', dict(kind='breather', color='#5A626C', strap='#2B2F36', light='#6FE0A0')),
    'scarf': ('face', dict(kind='scarf', color='#3F5E7A')),
    'cap': ('hat', dict(kind='cap', color='#33507A', trim='#D9B44A', brim='#24395A')),
    'beanie': ('hat', dict(kind='beanie', color='#55624A', trim='#3F4937')),
    'beret': ('hat', dict(kind='beret', color='#7A2A2E', trim='#D9B44A')),
    'headband': ('hat', dict(kind='band', color='#B5392B')),
    'headset': ('hat', dict(kind='headset', color='#4A505A', trim='#4FE08A')),
}
DRAW = {'outfit': draw_outfit, 'armor': draw_armor, 'helmet': draw_helmet, 'face': draw_face, 'hat': draw_hat}
# On whose body the picture for the inventory is drawn. Everything else is taken from a human.
OWNERS = {'asari_female': ('merchant_dress', 'huntress_leathers', 'acolyte_robe', 'embassy_attire', 'academy_uniform'),
    'turian_male': ('guard_uniform', 'legion_fatigues', 'plain_wrap', 'fleet_coveralls', 'supply_uniform'),
    'krogan_male': ('mercenary_harness', 'clan_hides', 'pit_wraps', 'hauler_apron', 'shaman_robe'),
    'salarian_male': ('lab_coat', 'informant_suit', 'technician_suit', 'envoy_robes', 'field_medic_coat'),
    'quarian_male': ('pilgrim_suit', 'engineer_suit', 'salvager_suit', 'marine_suit', 'dockhand_suit')}

class Wardrobe(dict):
    """Every look on every body, drawn when it is needed."""
    def __init__(self, folder):
        self.drawn, self.parts, self.sides = read_dmi(folder + 'Bodies.dmi'), read_dmi(folder + 'BodyParts.dmi'), {}
    def __missing__(self, key):
        name, look = key
        if name not in self.sides:
            self.sides[name] = [Body(name, self.drawn[name][i], self.parts[name][i], view) for i, view in enumerate(('south', 'north', 'side'))]
        kind, values = LOOKS[look]
        south, north, east = [DRAW[kind](side, values) for side in self.sides[name]]
        self[key] = [south, north, east, east[:, ::-1].copy()]
        return self[key]

def read_old(path):
    old = read_dmi(path) if os.path.exists(path) else {}
    # write_dmi() would lose them.
    if any(len(frames) not in (1, 4) for frames in old.values()): sys.exit(path + ' has animated states. Nothing was changed.')
    return old

def icon_of(look, worn):
    """The garment alone, as it lies in a bag."""
    owner = next((body for body in OWNERS if look in OWNERS[body]), 'human_male')
    frame, kind = worn[owner, look][0].copy(), LOOKS[look][0]
    if kind in ('outfit', 'armor'):
        info = BODIES[owner]
        start = info['south'][1] - 2 if look.endswith('_suit') and owner == 'quarian_male' else info['collar'] - 6
        if look == 'informant_suit': start = info['collar'] - 24
        frame[:max(start, 0)] = 0; frame[min(start + 62, 128):] = 0
        rows = np.nonzero(frame[..., 3].any(1))[0]
        frame[min(rows[0] + 58, 127):] = 0
        if kind == 'armor':
            # Only the breastplate and the shoulders.
            frame[info['belt'] + 3:] = 0
            frame[info['belt'] - 14:, :22] = 0; frame[info['belt'] - 14:, 42:] = 0
    rows, columns = np.nonzero(frame[..., 3])
    part = frame[rows.min():rows.max() + 1, columns.min():columns.max() + 1]
    # Small things are shown twice as large, or nobody would find them on the floor.
    if kind not in ('outfit', 'armor'): part = part.repeat(2, 0).repeat(2, 1)
    out = np.zeros((64, 64, 4), np.uint8)
    y, x = (64 - part.shape[0]) // 2, (64 - part.shape[1]) // 2
    out[y:y + part.shape[0], x:x + part.shape[1]] = part
    return [out]

def main(folder='./', again=()):
    worn, new_looks = Wardrobe(folder), set()
    os.makedirs(folder + 'worn', exist_ok=True)
    keep = open(folder + 'worn/keep.txt').read().split('\n') if os.path.exists(folder + 'worn/keep.txt') else []
    keep = [line.strip() for line in keep]
    for race in RACES:
        path = folder + 'worn/%s.dmi' % race
        states, is_new = read_old(path), False
        for look in LOOKS:
            for sex in ('male', 'female'):
                body, state = race + '_' + sex, look + '_' + sex
                if body not in BODIES: continue
                name = race + ' ' + state
                if state in states and name not in again and ('everything' not in again or name in keep): continue
                states[state], is_new = worn[body, look], True
                print('drawn: ' + name)
        if is_new: write_dmi(path, states, WIDE, HIGH)
    path = folder + 'Clothes.dmi'
    icons, is_new = read_old(path), False
    for look in LOOKS:
        if look not in icons or 'everything' in again and 'icon ' + look not in keep:
            icons[look], is_new = icon_of(look, worn), True
            print('drawn: icon ' + look)
    if is_new: write_dmi(path, icons, 64, 64)

if __name__ == '__main__':
    main(again=sys.argv[1:])
