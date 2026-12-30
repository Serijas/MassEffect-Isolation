# Draws hairstyles: hair\human.dmi and hair\quarian.dmi. Needs Python with Pillow and numpy, and
# draw_clothes.py beside it. Run it in the ME5 folder:
#
#   python Tools\draw_hair.py                       draws only what is still missing in the files
#   python Tools\draw_hair.py "human bob_female"    draws this one again, over what is there
#
# So nothing that was painted by hand is ever lost. Only grey tones are drawn, the game colors
# them. What the creator offers is in Hairstyles.dm, not here.
#
# A style is written down as rows, for the head seen from the front, from behind and from the
# side. Row 0 is the first row of the skull, 9 the brows, 17 the chin.
#   front, back   "6" six pixels to each side of the middle, "6:4" the same, but four of them on
#                 each side stay free for the face, "6,5:4,2" left and right on their own
#   side          "0-9" from the back of the skull to the front, "0-4 8-9" two pieces
import os, sys
import numpy as np
from draw_clothes import read_dmi, write_dmi, neighbours, HIGH, WIDE, XS, YS

# The first row of the skull from the front, behind and side, its middle, and the back of the head.
HEADS = {
    'human_male': (5, 4, 6, 31, 27),
    'human_female': (11, 10, 12, 31, 26),
    'quarian_male': (6, 7, 7, 32, 25),
    'quarian_female': (7, 7, 7, 32, 25)}
TONES = [26, 58, 92, 128, 166, 206]

def rows(first, text): return {first + i: row.strip() for i, row in enumerate(text.split('/'))}

SHORT_BACK = '3/4/5/6/6/6/6/6/6/6/6/6/6/5/4'
FULL_BACK = '2/4/6/6/7/7/7/7/7/7/7/7/7/6/6/5'
# flow: down from the crown, back over the head, up, or curls. low: the row where hair hangs free.
STYLES = {
    'buzz_cut': dict(flow='stubble',
        front=rows(0, '3/4/5/6/6:3/6:5/6:5/6:5/6:5'), back=rows(0, '3/4/5/6/6/6/6/6/6/6/6/5/5/4'),
        side=rows(0, '5-9/3-11/2-12/1-12/1-11/0-10/0-9/0-9/0-4 8-9/0-4 8-8/1-4/2-4/3-4')),
    'short_crop': dict(flow='down',
        front=rows(-1, '3/5/6/6/7/7/7:3,2/7:4,4/7:5/7:5/7:6'), back=rows(-1, SHORT_BACK),
        side=rows(-1, '5-10/3-12/1-13/0-14/0-14/-1-13/-1-12/-1-10/-1-9/-1-4 8-9/0-4 8-8/0-4/1-4/2-4/3-4')),
    'side_part': dict(flow='part', part=3,
        front=rows(-2, '1,4/5,5/6,6/7,6/7,6/7,7/7,7:-1,4/7,7:2,5/7,7:4,5/7,6:5/7,6:6,5/7,6:6,5'), back=rows(-1, '4/5/6/6/6/6/6/6/6/6/6/6/6/5/4'),
        side=rows(-2, '6-11/3-13/1-14/0-15/0-15/-1-14/-1-13/-1-11/-1-9/-1-9/-1-4 8-9/0-4 8-9/0-4 8-8/1-4/2-4/3-4')),
    'swept_back': dict(flow='back',
        front=rows(-1, '3/5/6/6/6/7:2/7:4/7:5/7:5/7:6'), back=rows(-1, '3/5/6/6/6/7/7/7/7/7/7/7/6/6/5/5/4'),
        side=rows(-1, '4-10/2-12/0-13/-1-13/-1-12/-2-11/-2-10/-2-9/-2-9/-2-4 8-9/-2-4 8-8/-1-4/-1-4/0-4/0-4/1-4')),
    'tousled': dict(flow='down', rough=1,
        front=rows(-3, '-1,3/2,5/5,6/6,6/7,7/8,7/7,8:0,-2/8,7:3,1/7,8:3,4/8,7:5,4/7,7:5,5/7,7:6,6/7,7:6,6'), back=rows(-2, '1,4/5,4/6,6/7,6/7,7/7,8/8,7/7,7/7,8/7,7/7,7/6,7/7,6/6,6/5,6/4,5'),
        side=rows(-3, '7-11/4-13/2-14/0-16/0-15/-1-16/-2-14/-1-12/-2-10/-1-10/-1-9/-2-4 8-9/-1-4 8-9/-1-4/0-4/1-4/2-4')),
    'undercut': dict(flow='back', shaved=5,
        front=rows(-2, '2,4/5,5/6,6/7,6/7,6/7,6:0,2/7,6:3,4/6,6:4,5/6:5/6:5/6:5'), back=rows(-1, '4/5/6/6/6/6/6/6/6/6/6/5/5/4'),
        side=rows(-2, '5-11/2-13/0-14/-1-14/-1-14/-1-13/-1-12/0-10/0-9/0-9/0-4 8-9/0-4 8-8/1-4/2-4/3-4')),
    'mohawk': dict(flow='up', shaved=3, crest=2,
        front=rows(-5, '1/2/2/2/2/4/5/6/6:3/6:5/6:5/6:5/6:5'), back=rows(-5, '1/2/2/2/2/3/5/6/6/6/6/6/6/6/6/6/5/4'),
        side=rows(-5, '7-10/4-13/2-14/0-14/-1-14/-2-13/-3-12/-3-10/-3-9/-3-9/-3-9/-2-9/-3-4 8-9/-2-4 8-8/-1-4/-1-4/0-4')),
    'curls': dict(flow='curl',
        front=rows(-3, '4/6/7/8/9/9/9:3/9:4/9:5/9:5/9:6/9:6/8:6/8:7'), back=rows(-3, '4/6/7/8/9/9/9/9/9/9/9/9/9/8/8/7/6'),
        side=rows(-3, '4-10/2-13/0-14/-1-15/-2-15/-3-15/-3-14/-3-12/-3-11/-3-10/-3-10/-3-9/-3-9/-3-5/-2-5/-2-5/-1-4/0-3')),
    'shoulder_length': dict(flow='down', low=9,
        front=rows(-1, '3/5/6/7/7/7:0/7:2/8:4/8:5/8:5/8:6/8:6/8:6/8:6/8:5/8:5/8:5/8:5/8:5/8:5/7:5'), back=rows(-1, '3/5/6/7/7/7/8/8/8/8/8/8/8/8/8/8/8/8/8/8/7'),
        side=rows(-1, '5-10/3-12/1-13/0-13/-1-13/-1-12/-2-11/-2-10/-2-9/-2-9/-2-8/-2-8/-2-7/-2-7/-2-7/-2-7/-3-6/-3-6/-3-6/-2-5/-1-4')),
    'long': dict(flow='part', part=0, low=9,
        front=rows(-1, '3/5/6/7/7/7:0/7:2/8:3/8:4/8:5/8:5/8:6/8:6/8:6/8:5/8:5/8:5/8:5/9:5/9:5/9:5/9:5/9:5/9:6/9:6/8:6/8:6/8:7'), back=rows(-1, '3/5/6/7/7/7/8/8/8/8/8/8/8/8/8/8/8/9/9/9/9/9/9/9/9/9/9/9/9/8/8/7/6/4'),
        side=rows(-1, '5-10/3-12/1-13/0-13/-1-13/-1-12/-2-11/-2-10/-2-9/-2-9/-2-9/-2-8/-2-8/-2-8/-2-7/-2-7/-3-7/-3-7/-4-7/-4-6/-4-6/-5-6/-5-5/-5-5/-5-5/-5-4/-5-4/-5-3/-5-3/-5-2/-5-1/-4-0/-4--2')),
    'bob': dict(flow='down', low=9, tuck=1,
        front=rows(-1, '3/5/6/7/7/7/8:3/8:4/8:5/8:5/8:5/9:6/9:6/9:5/9:5/9:4/8:4'), back=rows(-1, '3/5/6/7/7/8/8/8/8/8/9/9/9/9/9/8/7'),
        side=rows(-1, '5-10/3-12/1-13/0-14/-1-14/-1-14/-2-13/-2-11/-2-10/-2-10/-2-10/-2-10/-2-10/-1-10/0-10/1-10/4-9')),
    'pixie_cut': dict(flow='part', part=4,
        front=rows(-1, '3,4/5,5/6,6/7,6/7,7/7,7:-3,2/7,7:-1,4/7,7:1,5/7,7:3,6/7,7:5,6/7,7:6/7,7:6'), back=rows(-1, '3/5/6/6/7/7/7/7/7/7/6/6/6/5/5/4'),
        side=rows(-1, '5-10/3-12/1-13/0-14/-1-14/-1-14/-1-13/-1-12/-1-11/-1-4 8-10/-1-4 8-9/0-4 9-9/0-4/1-4/2-4/3-4')),
    'ponytail': dict(flow='back', tail=(-2, 4, 21, 2, 3),
        front=rows(0, '4/5/6/6/6:1/6:3/6:4/6:5/6:5'), back=rows(0, '4/5/6/6/6/6/6/6/6/6/6/6/5/4'),
        side=rows(0, '4-10/2-12/1-13/0-12/0-11/-1-10/-1-9/-1-9/-1-4 8-9/0-4 8-8/0-4/1-4/2-4/3-4')),
    'bun': dict(flow='back', knot=(0, -2, 4),
        front=rows(0, '4/5/6/6/6:1/6:3/6:4/6:5/6:5/6:6'), back=rows(0, '4/5/6/6/6/6/6/6/6/6/6/6/5/4'),
        side=rows(0, '4-10/2-12/1-13/0-12/0-11/-1-10/-1-9/-1-9/-1-4 8-9/0-4 8-8/0-4/1-4/2-4/3-4')),
    'braid': dict(flow='back', tail=(-2, 10, 33, 2, 2), plait=1,
        front=rows(-1, '3/5/6/6/7/7:1/7:3/7:4/7:5/7:5/7:6/7:6'), back=rows(-1, '3/5/6/6/7/7/7/7/7/7/7/7/6/5/4'),
        side=rows(-1, '5-10/3-12/1-13/0-13/-1-12/-1-11/-2-10/-2-9/-2-9/-2-4 8-9/-2-4 8-8/-2-4/-1-4/0-4/0-3')),
}
# Which body gets which style.
FOR = {
    'human_male': 'buzz_cut short_crop side_part swept_back tousled undercut mohawk curls shoulder_length ponytail',
    'human_female': 'buzz_cut pixie_cut undercut bob curls shoulder_length long ponytail bun braid',
    'quarian_male': 'buzz_cut short_crop swept_back tousled undercut shoulder_length ponytail',
    'quarian_female': 'pixie_cut undercut bob shoulder_length long ponytail bun braid'}

def pair(text): return tuple(int(n) for n in (text.split(',') * 2)[:2])

def spans(text):
    for piece in text.split():
        cut = piece.index('-', 1)
        yield int(piece[:cut]), int(piece[cut + 1:])

def grain(*numbers):
    """The same even scatter from 0 to 1 at every run."""
    n = 7
    for number in numbers: n = (n * 73856093 ^ (int(number) + 997) * 19349663) & 0xffffffff
    n ^= n >> 13; n = n * 1274126177 & 0xffffffff
    return ((n ^ n >> 16) & 0xffff) / 0xffff

def draw(style, body, view, skull):
    """One side of a style: 0 front, 1 back, 2 side."""
    look, head = STYLES[style], HEADS[body]
    top, middle = head[view], head[3] if view < 2 else head[4]
    R, C = YS - top, XS - middle
    mask = np.zeros((HIGH, WIDE), bool)
    for r, text in look[('front', 'back', 'side')[view]].items():
        if view == 2:
            for a, b in spans(text): mask |= (R == r) & (C >= a) & (C <= b)
            continue
        outer, _, free = text.partition(':')
        left, right = pair(outer)
        row = (R == r) & (C >= -left) & (C <= right)
        if free:
            a, b = pair(free)
            row &= ~((C >= -a) & (C <= b))
        mask |= row
    # No bald spot above the hairline, whatever the shape of the skull.
    mask |= skull & (R <= 2)
    light, parts = np.full((HIGH, WIDE), -1.), np.zeros((HIGH, WIDE), int)
    low = look.get('low', 99)
    def shade(area, center, first, flow, part=1, across=None):
        for y, x in zip(*np.nonzero(area)):
            r, c = R[y, x], C[y, x]
            xs = np.nonzero(area[y])[0]
            side = (x - xs[0] + .5) / len(xs) * 2 - 1
            depth = (r - first) / 8
            fan = 11 / max(r - first + 3, 3) if r < 8 else 1
            if flow == 'down': strand = (c - center) * max(fan, 1)
            elif flow == 'part': strand = (c - look['part']) * max(fan, 1) + (40 if c > look['part'] else 0)
            elif flow == 'back': strand = c * 1.0 if view < 2 else r + c * .12
            else: strand = c * 1.0 if view == 2 else c * .6
            # Light from above and the left, a band of shine over the upper head.
            value = .60 - .34 * abs(side + .15) ** 1.7 - .10 * min(max(depth, 0), 1.6)
            shine = first + 3 + abs(side) ** 2 * 2.2
            if flow in ('down', 'part', 'back'): value += .24 * np.exp(-((r - shine) / 1.5) ** 2)
            if r > low: value -= .05
            if flow == 'curl':
                # Every pixel belongs to the closest of many scattered curls.
                near = []
                for a in range(r // 3 - 1, r // 3 + 2):
                    for b in range(c // 3 - 1, c // 3 + 2):
                        y0, x0 = a * 3 + grain(a, b, 1) * 2.6, b * 3 + grain(a, b, 2) * 2.6
                        near.append((np.hypot(r - y0, c - x0), r - y0 + c - x0, grain(a, b, 3)))
                far, turn, tint = min(near)
                value += .16 - .10 * far - .07 * turn + (tint - .5) * .20
            elif flow == 'stubble': value = .50 + .16 * (depth < .5) - .20 * abs(side) ** 2 + (grain(r, c) - .5) * .22
            else:
                n = int(np.floor(strand / 1.55))
                value += (grain(n, 3) - .5) * .34 + (grain(n, (r + int(grain(n, 9) * 7)) // 6) - .5) * .16
                if look.get('rough'): value += (grain(n, r // 3, 5) - .5) * .24
            light[y, x] = value; parts[y, x] = part
    if look.get('shaved'):
        # The sides are short: only stubble below this row, or beside the crest.
        near = R >= look['shaved'] + (0 if view else 1)
        if look.get('crest'):
            near = np.abs(C) > look['crest'] if view < 2 else skull & ~neighbours(~skull, 2) | (R > 9) & (C > 1)
        elif view == 1: near |= np.abs(C) > 6
        shade(mask & near, 0, 0, 'stubble', 2)
        mask_top = mask & ~near
    else: mask_top = mask
    first = min(look[('front', 'back', 'side')[view]])
    shade(mask_top, 6 if view == 2 else 0, first, look['flow'])
    whole = mask.copy()
    if look.get('tail'):
        out, begin, end, thin, wide = look['tail']
        area = np.zeros_like(mask)
        for r in range(begin, end + 1):
            t = (r - begin) / (end - begin)
            half = thin + (wide - thin) * np.sin(min(t * 1.7, 1) * 1.57) if t < .75 else wide - (t - .75) * 4 * wide * .85
            if look.get('plait'): half = wide + (.4 if (r - begin) % 4 in (1, 2) else -.4) if t < .92 else 1
            if r == begin: half = 1.2
            if view == 1: center = 0
            else: center = out - (1.2 if look.get('plait') else 3.2) * np.sin(min(t * 2.4, 1.57)) + t * 1.2
            area |= (R == r) & (np.abs(C - center) <= half + .3)
        if view == 0: area[:] = False
        if area.any():
            shade(area, 0, begin, 'tail', 3)
            for y, x in zip(*np.nonzero(area)):
                r, c = R[y, x] - begin, C[y, x]
                if look.get('plait'):
                    xs = np.nonzero(area[y])[0]; k = x - xs.mean()
                    light[y, x] = .72 - abs(k) * .10 - (.40 if (r + (1 if k > 0 else 0) * 2) % 4 == 0 else 0)
                elif r in (0, 1): light[y, x] = .12
                else: light[y, x] += .12 * np.exp(-((r - 5) / 2.5) ** 2)
        whole |= area
    if look.get('knot'):
        x0, y0, size = look['knot']
        # On the back of the head, a little above it.
        if view == 2: x0, y0 = 1, 0
        area = np.hypot((C - x0) / 1.12, R - y0) <= size - (.3 if view else .9)
        if view == 0: area &= ~mask
        for y, x in zip(*np.nonzero(area)):
            dx, dy = (C[y, x] - x0) / size, (R[y, x] - y0) / size
            turn = np.arctan2(dy, dx) * 1.9 + np.hypot(dx, dy) * 3.4
            light[y, x] = .56 - .24 * dy - .16 * dx + .16 * np.sin(turn * 1.6); parts[y, x] = 4
        whole |= area
    out = np.zeros((HIGH, WIDE, 4), np.uint8)
    levels = np.digitize(light, (.24, .40, .56, .72)) + 1
    # Dark where it ends in the air, softer where it ends on the skin or on other hair.
    air = ~whole & ~skull
    edge = whole & neighbours(air)
    levels[whole & neighbours(~whole & skull) & (parts != 2)] = np.minimum(levels, 2)[whole & neighbours(~whole & skull) & (parts != 2)]
    for a in (3, 4): levels[(parts != a) & whole & neighbours(parts == a)] = 1
    levels[edge] = 0
    for i, value in enumerate(TONES): out[whole & (levels == i)] = (value, value, value, 255)
    return out

def draw_style(style, body, frames):
    sides = []
    for view in range(3):
        skull = (frames[view][..., 3] > 0) & (YS < HEADS[body][view] + 18)
        sides.append(draw(style, body, view, skull))
    return sides + [sides[2][:, ::-1].copy()]

def main(folder='./', again=()):
    bodies = read_dmi(folder + 'Bodies.dmi')
    os.makedirs(folder + 'hair', exist_ok=True)
    for race in ('human', 'quarian'):
        path = folder + 'hair/%s.dmi' % race
        states = read_dmi(path) if os.path.exists(path) else {}
        for sex in ('male', 'female'):
            body = race + '_' + sex
            for style in FOR[body].split():
                state = style + '_' + sex
                if state not in states or race + ' ' + state in again:
                    states[state] = draw_style(style, body, bodies[body])
                    print('drawn: %s %s' % (race, state))
        write_dmi(path, states, WIDE, HIGH)

if __name__ == '__main__':
    main(again=sys.argv[1:])
