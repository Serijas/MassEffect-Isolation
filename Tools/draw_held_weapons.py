# Draws the guns in the hands of the characters.
# Usage: python draw_held_weapons.py <output folder>     (needs draw_weapon_models.py beside it)
# Writes HeldWeapons.dmi, 96 x 96, and prints the numbers for held_reach in Weapons.dm.
#
# One state for each model and each angle beside the way the character faces, from "avenger_-45"
# to "avenger_45" in steps of 5 degrees, clockwise. Each has four directions:
#   east, west   the side profile of the floor picture
#   north        from above and behind: the top of the gun, and the back end nearest to the viewer
#   south        from above and in front: the top of the gun, and the muzzle nearest to the viewer
# For north and south every gun is built of small boxes, so both sets fit the same perspective.
# The gun turns around the pixel at 48, 48, which lies on the line of the barrel.
import sys, os
import numpy as np
from PIL import Image
from PIL.PngImagePlugin import PngInfo
from draw_weapon_models import (small, GUNS, OUT, RUBBER, STEEL, SILVER, GUN, TAN, KHAKI, WHITE, BLUE,
                                YELLOW, VIOLET, RED, ORANGE, CYAN)
SIZE, MID = 96, 48
STEP, CONE = 5, 45
HOLE = (8, 8, 11)

# x counts from the back end to the muzzle, w from the middle to the sides, z upwards, all in pixels
# on the screen. The length is already shortened, because the viewer looks down at an angle.
class Model:
    def __init__(self, grip, axis): self.boxes, self.paint, self.ends, self.grip, self.axis = [], {}, {}, grip, axis; self.further = 0
    # A box from x to x2, as wide as w to both sides, from z to z2.
    def box(self, x, x2, w, z, z2, r, base=3, off=0): self.boxes.append((x, x2, w, z, z2, r, base, off)); return self
    # Color on the top of whatever is there.
    def top(self, x, x2, w, w2, c):
        for i in range(x, x2 + 1):
            for j in range(w, w2 + 1): self.paint[i, j] = c
        return self
    def both(self, x, x2, w, w2, c): return self.top(x, x2, w, w2, c).top(x, x2, -w2, -w, c)
    # Color on the front end ('f') or the back end ('b') of the box that ends there.
    def end(self, side, x, w, z, c): self.ends[side, x, w, z] = c; return self
    def length(self): return max(b[1] for b in self.boxes)
    def draw(self, side):
        p = np.zeros((SIZE, SIZE, 4), 'uint8'); way = 1 if side == 'b' else -1
        grip = self.grip - (self.further if side == 'b' else 0)
        def put(x, w, z, c):
            row = MID - (z - self.axis) - way * (x - grip); p[row, MID + w] = (*c, 255)
        far = range(self.length(), -1, -1) if side == 'b' else range(self.length() + 1)
        for x in far:
            for b in sorted((b for b in self.boxes if b[0] <= x <= b[1]), key=lambda b: b[4]):
                x1, x2, w, z, z2, r, base, off = b
                for j in range(-w, w + 1):
                    for k in range(z, z2):
                        put(x, j + off, k, self.ends.get((side, x, j + off, k)) or r[max(0, base - (2 if k < z2 - 1 else 1) - (j == w))])
                    # Light from the top left, as on the bodies.
                    tone = base + (1 if j == -w and w else 0) - (1 if j == w and w else 0)
                    c = self.paint.get((x, j + off)) if z2 == max(q[4] for q in self.boxes if q[0] <= x <= q[1] and abs(j + off - q[7]) <= q[2]) else None
                    put(x, j + off, z2, c or r[max(0, min(len(r) - 1, tone))])
        a = p[..., 3] > 0; g = a.copy()
        g[1:] |= a[:-1]; g[:-1] |= a[1:]; g[:, 1:] |= a[:, :-1]; g[:, :-1] |= a[:, 1:]
        p[g & ~a] = (*OUT, 255); return p

def muzzle(m, x, z, w=1):
    for j in range(-w + 1, w): m.end('f', x, j, z, HOLE)
    return m

def predator():
    m = Model(5, 6); K, S = RUBBER, SILVER
    m.box(1, 4, 1, 0, 5, K, 2)
    m.box(0, 13, 2, 4, 7, S, 4).box(8, 13, 3, 3, 5, S, 2)
    m.box(14, 21, 2, 3, 6, K, 3)
    m.top(0, 1, -1, 1, K[2]).top(3, 3, -1, 1, S[1]).top(5, 5, -1, 1, S[1]).top(7, 12, 0, 0, S[5]).both(12, 13, 1, 2, S[2])
    m.top(16, 16, -1, 1, K[0]).top(18, 18, -1, 1, K[0]).both(10, 11, 3, 3, RED[1])
    m.end('b', 0, 0, 5, S[0]).end('b', 0, -1, 6, S[4]).end('b', 0, 1, 6, S[4])
    muzzle(m, 21, 5, 2); m.end('f', 21, 0, 3, HOLE); return m

def carnifex():
    m = Model(5, 6); K, S = RUBBER, GUN
    m.box(1, 5, 1, 0, 5, K, 2)
    m.box(0, 2, 2, 4, 7, S, 2).box(3, 21, 3, 3, 8, S, 3).box(22, 24, 2, 3, 7, S, 2)
    m.top(4, 9, 0, 0, S[1]).top(5, 5, -2, 2, S[0]).top(7, 7, -2, 2, S[0]).top(9, 9, -2, 2, S[0])
    m.both(12, 20, 2, 3, ORANGE[1]).top(12, 20, -3, -3, ORANGE[2]).top(13, 18, -1, 1, S[1]).top(14, 17, 0, 0, S[0]).top(20, 20, -1, 1, S[4]).both(16, 16, 2, 2, S[5])
    m.end('b', 0, 0, 6, S[0]).end('b', 0, -1, 6, S[4]).end('b', 0, 1, 6, S[4]).end('b', 3, -3, 6, ORANGE[1])
    muzzle(m, 24, 5, 2); m.end('f', 24, 0, 6, HOLE).end('f', 24, 0, 3, HOLE)
    for w in (-3, 3): m.end('f', 21, w, 6, ORANGE[1])
    m.end('f', 21, -3, 4, CYAN[1]); return m

def avenger():
    m = Model(15, 6); K, S = RUBBER, STEEL
    m.box(0, 2, 2, 1, 7, K, 3).box(3, 8, 1, 5, 6, K, 3).box(14, 17, 1, 0, 5, K, 2)
    m.box(8, 26, 3, 3, 8, S, 3).box(27, 39, 3, 3, 8, S, 3).box(40, 42, 2, 4, 7, S, 2).box(43, 45, 1, 4, 6, K, 3)
    m.box(15, 24, 1, 8, 11, K, 2)
    m.top(9, 12, 0, 0, S[1]).both(10, 10, 2, 2, HOLE).both(12, 12, 2, 2, HOLE).both(14, 14, 3, 3, RED[1]).both(16, 16, 3, 3, RED[1])
    m.top(17, 22, 0, 0, K[4]).top(20, 20, 0, 0, RED[1]).top(26, 26, -3, 3, S[1]).top(28, 31, -1, 1, S[5]).top(32, 32, -2, 2, S[2])
    for x in (34, 36, 38): m.top(x, x, -2, -1, S[0]).top(x, x, 1, 2, S[0])
    m.end('b', 0, 0, 5, K[0]).end('b', 0, 0, 4, K[0]).end('b', 0, 0, 3, K[0]).end('b', 15, 0, 9, CYAN[0]).end('b', 15, 0, 10, CYAN[1])
    m.end('f', 24, 0, 9, HOLE).end('f', 24, 0, 10, CYAN[1])
    muzzle(m, 45, 5); m.end('f', 45, 0, 4, HOLE); return m

def mattock():
    m = Model(17, 6); K, S = RUBBER, TAN
    m.box(0, 11, 2, 1, 8, K, 2).box(16, 19, 1, 0, 5, K, 2)
    m.box(12, 26, 3, 2, 8, S, 3).box(27, 38, 3, 3, 7, S, 3).box(39, 40, 2, 3, 6, S, 2).box(41, 44, 1, 3, 6, K, 3)
    m.box(22, 27, 1, 8, 10, S, 3)
    m.top(1, 1, -1, 1, K[4]).top(3, 9, 0, 0, K[1]).top(13, 13, -2, 2, S[1])
    for x in (15, 17, 19): m.top(x, x, -2, 2, K[1])
    m.both(21, 24, 3, 3, ORANGE[1]).top(28, 37, 0, 0, K[1]).both(30, 35, 1, 1, S[5]).top(29, 29, -2, 2, S[1]).top(36, 36, -2, 2, S[2]).top(23, 26, 0, 0, S[1])
    m.end('b', 0, -1, 3, S[1]).end('b', 0, 1, 3, S[1]).end('b', 0, 0, 6, K[4])
    m.end('f', 38, -2, 4, K[1]).end('f', 38, 2, 4, K[1]).end('f', 27, 0, 9, HOLE)
    muzzle(m, 44, 5); m.end('f', 44, 0, 4, HOLE); return m

def katana():
    m = Model(12, 6); K, S = RUBBER, VIOLET
    m.box(0, 5, 2, 1, 7, K, 2).box(11, 14, 1, 0, 5, K, 2)
    m.box(4, 18, 3, 3, 8, S, 3).box(19, 32, 3, 2, 7, S, 3).box(33, 37, 3, 2, 8, S, 2).box(38, 42, 2, 2, 7, K, 3)
    m.top(1, 3, -1, 1, K[1]).top(5, 8, -2, 2, S[4]).top(9, 9, -3, 3, S[0]).top(11, 17, -2, -1, S[5]).top(11, 17, 1, 2, S[2]).top(11, 17, 0, 0, S[1])
    m.top(21, 21, -2, 2, S[1]).top(23, 30, 0, 0, S[1]).both(24, 25, 2, 2, CYAN[1]).both(28, 28, 2, 2, S[5]).top(34, 34, -2, 2, S[5]).top(36, 36, -2, 2, S[0]).top(40, 40, -1, 1, K[0])
    m.end('b', 0, 0, 5, K[4]).end('b', 0, 0, 3, K[0]).end('b', 4, -3, 6, S[4])
    muzzle(m, 42, 5, 2); m.end('f', 42, 0, 6, HOLE).end('f', 42, 0, 3, HOLE).end('f', 37, -3, 6, S[5]).end('f', 37, 3, 6, S[4]); return m

def claymore():
    m = Model(13, 6); K, S = RUBBER, GUN
    m.box(12, 15, 1, 0, 5, K, 2).box(0, 6, 3, 1, 8, S, 3).box(7, 39, 4, 2, 8, S, 3).box(14, 32, 1, 8, 9, S, 2)
    m.box(40, 43, 3, 3, 6, S, 4).box(44, 45, 1, 3, 6, S, 4)
    m.top(1, 5, -1, 1, HOLE).top(3, 3, -1, 1, S[4]).top(7, 7, -4, 4, S[1]).top(10, 11, -3, -2, CYAN[1]).top(10, 11, 2, 3, CYAN[1])
    for x in range(15, 32, 3): m.top(x, x, -1, 1, S[4])
    m.both(17, 26, 4, 4, ORANGE[1]).top(28, 28, -4, 4, S[1])
    for x in (31, 34, 37): m.both(x, x + 1, 3, 3, S[0]).top(x, x + 1, 0, 0, S[0])
    for x in (33, 36): m.both(x, x, 2, 2, S[0])
    for z in (3, 4, 5, 6): m.end('b', 0, 0, z, HOLE).end('b', 0, -1, z, HOLE).end('b', 0, 1, z, HOLE)
    m.end('b', 0, -2, 2, ORANGE[1]).end('b', 0, 2, 2, ORANGE[1]).end('f', 39, -4, 6, ORANGE[1]).end('f', 39, 4, 6, ORANGE[1])
    for w in (-2, -1, 0, 1, 2): m.end('f', 43, w, 5, HOLE).end('f', 43, w, 4, HOLE)
    muzzle(m, 45, 4); m.end('f', 45, 0, 5, S[5]); return m

def mantis():
    m = Model(14, 6); K, S = RUBBER, WHITE
    m.box(0, 2, 2, 1, 7, K, 3).box(3, 9, 1, 4, 6, K, 3).box(13, 16, 1, 0, 5, K, 2)
    m.box(8, 28, 3, 3, 7, S, 4).box(29, 41, 1, 4, 6, STEEL, 3).box(36, 38, 2, 3, 7, STEEL, 3).box(42, 47, 2, 4, 6, K, 3)
    m.box(12, 23, 1, 7, 11, K, 2)
    m.top(1, 1, -1, 1, RED[1]).both(10, 11, 2, 2, S[1]).both(18, 20, 3, 3, RED[1]).top(14, 21, 0, 0, K[4]).top(16, 19, -1, 1, S[5]).top(17, 18, 0, 0, RED[1])
    m.top(24, 28, 0, 0, K[1]).both(25, 25, 2, 2, S[1]).both(27, 27, 2, 2, S[1]).top(44, 44, -1, 1, HOLE).top(46, 46, -1, 1, HOLE)
    m.end('b', 0, 0, 5, RED[1]).end('b', 0, 0, 3, K[0]).end('b', 12, 0, 9, CYAN[1]).end('b', 12, 0, 8, CYAN[0])
    m.end('f', 23, 0, 9, CYAN[2]).end('f', 23, 0, 10, CYAN[1]).end('f', 23, 0, 8, CYAN[0]).end('f', 28, -2, 5, RED[1]).end('f', 28, 2, 5, RED[1])
    muzzle(m, 47, 5, 2); return m

def incisor():
    m = Model(14, 6); K, S = RUBBER, BLUE
    m.box(0, 2, 2, 1, 7, K, 3).box(3, 9, 1, 4, 6, K, 3).box(13, 16, 1, 0, 5, K, 2)
    m.box(9, 27, 3, 2, 7, S, 3).box(28, 40, 2, 4, 7, S, 2).box(37, 39, 2, 0, 8, S, 2).box(41, 45, 1, 4, 6, K, 3)
    m.box(12, 25, 1, 7, 10, K, 2)
    m.top(4, 4, 0, 0, ORANGE[1]).top(6, 6, 0, 0, ORANGE[1]).both(11, 11, 3, 3, S[5]).both(16, 19, 3, 3, ORANGE[1]).both(18, 18, 3, 3, ORANGE[2]).both(22, 24, 2, 3, YELLOW[1])
    m.top(14, 23, 0, 0, K[4]).top(18, 20, -1, 1, S[4]).top(31, 31, -2, 2, S[0]).top(33, 34, -1, 1, YELLOW[1]).top(43, 43, -1, 1, HOLE)
    m.end('b', 0, 0, 5, ORANGE[1]).end('b', 0, 0, 3, K[0]).end('b', 12, 0, 8, CYAN[0]).end('b', 12, 0, 9, CYAN[1])
    m.end('f', 25, 0, 8, CYAN[1]).end('f', 25, 0, 9, CYAN[2]).end('f', 27, -3, 5, YELLOW[1]).end('f', 27, 3, 5, YELLOW[1])
    muzzle(m, 45, 5); m.end('f', 45, 0, 4, HOLE); return m

MODELS = {'predator': predator, 'carnifex': carnifex, 'avenger': avenger, 'mattock': mattock, 'katana': katana, 'claymore': claymore, 'mantis': mantis, 'incisor': incisor}
# The turning point and the end of the barrel in the floor picture: (x, y of the barrel, x of the
# muzzle)
SIDE = {'predator': (12, 24, 47), 'carnifex': (13, 27, 50), 'avenger': (18, 30, 62), 'mattock': (18, 28, 62),
        'katana': (18, 28, 62), 'claymore': (18, 26, 62), 'mantis': (18, 31, 62), 'incisor': (18, 30, 62)}
# Pistols are held further away from the turning point when they point north, or the head of the
# character would hide them.
FURTHER = {'predator': 14, 'carnifex': 12}

def side(name):
    x, y, _ = SIDE[name]; p = np.asarray(small(name)); r = np.zeros((SIZE, SIZE, 4), 'uint8')
    wide = min(64, SIZE - MID + x)
    r[MID - y:MID - y + 64, MID - x:MID - x + wide] = p[:, :wide]; return r

# ---- Turning without blurred or broken pixels: enlarged eight times along the edges first
def double(p):
    q = np.pad(p, 1, mode='edge'); c = q[1:-1, 1:-1]; u, d, l, r = q[:-2, 1:-1], q[2:, 1:-1], q[1:-1, :-2], q[1:-1, 2:]
    ok = (u != d) & (l != r); o = np.repeat(np.repeat(c, 2, 0), 2, 1)
    o[::2, ::2] = np.where(ok & (l == u), l, c); o[::2, 1::2] = np.where(ok & (u == r), r, c)
    o[1::2, ::2] = np.where(ok & (l == d), l, c); o[1::2, 1::2] = np.where(ok & (d == r), r, c); return o
def turned(p, angle):
    if not angle: return p
    q = np.ascontiguousarray(p).view('uint32')[..., 0]
    for _ in range(3): q = double(q)
    a = np.radians(angle); ys, xs = np.mgrid[:SIZE, :SIZE] - MID
    x = xs * np.cos(a) + ys * np.sin(a) + MID; y = -xs * np.sin(a) + ys * np.cos(a) + MID
    i, j = np.floor(x * 8 + 4).astype(int), np.floor(y * 8 + 4).astype(int); ok = (i >= 0) & (j >= 0) & (i < SIZE * 8) & (j < SIZE * 8)
    r = np.where(ok, q[j.clip(0, SIZE * 8 - 1), i.clip(0, SIZE * 8 - 1)], 0).astype('uint32')
    return np.ascontiguousarray(r)[..., None].view('uint8').reshape(SIZE, SIZE, 4)
def mirrored(p): return np.roll(p[:, ::-1], 1, 1)

def dmi(path, states):
    cells = [c for s in states.values() for c in s]; across = 32; sheet = Image.new('RGBA', (across * SIZE, -(-len(cells) // across) * SIZE))
    for i, c in enumerate(cells): sheet.paste(Image.fromarray(c, 'RGBA'), (i % across * SIZE, i // across * SIZE))
    text = f'# BEGIN DMI\nversion = 4.0\n\twidth = {SIZE}\n\theight = {SIZE}\n' + ''.join(f'state = "{n}"\n\tdirs = 4\n\tframes = 1\n' for n in states)
    info = PngInfo(); info.add_text('Description', text + '# END DMI\n', zip=True); sheet.save(path, 'PNG', pnginfo=info)

def model(name):
    m = MODELS[name](); m.further = FURTHER.get(name, 0); return m

def states():
    all_states = {}
    for name in GUNS:
        m = model(name); south, north, east = m.draw('f'), m.draw('b'), side(name)
        for angle in range(-CONE, CONE + 1, STEP):
            e = turned(east, angle)
            # West is the mirrored picture, so its angle turns the other way round.
            all_states[f'{name}_{angle}'] = [turned(south, angle), turned(north, angle), e, mirrored(turned(east, -angle))]
    return all_states

def reach(name):
    m = model(name); x, _, end = SIDE[name]; far = m.length() - m.grip
    return end - x, far + m.further, far

if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); dmi(out + '/HeldWeapons.dmi', states())
    for name in GUNS: print(name, 'held_reach = list(%d, %d, %d)' % reach(name))
