# Draws what the Special section of the creator offers: special\human_tattoos.dmi and so on, one
# file for each race and selector. Needs Python with Pillow and numpy, and draw_clothes.py and
# draw_eyes.py beside it. Run it in the ME5 folder:
#
#   python Tools\draw_special.py                                draws only what is missing
#   python Tools\draw_special.py "krogan_plates standard_male"  draws this one again
#
# So nothing that was painted by hand is ever lost. The shapes are cut out of Bodies.dmi in grey, so
# they fit the shadows of a body and the game can color them. What the creator offers is in
# Special.dm, not here. "second" is the empty slot: it is only created, with nothing in it.
import os, sys
import numpy as np
from draw_clothes import read_dmi, write_dmi, HIGH, WIDE, XS, YS, BODIES
from draw_eyes import EYES, draw_eyes

SOUTH, NORTH, EAST, WEST = range(4)

def runs(row):
    # The first and last column of every piece of the body in this row.
    edges = np.flatnonzero(np.diff(np.concatenate(([0], row.astype(int), [0]))))
    return [(int(a), int(b) - 1) for a, b in zip(edges[::2], edges[1::2])]

def grey(frame, mask, alpha=255):
    out = np.zeros((HIGH, WIDE, 4), np.uint8)
    mask = mask & (frame[..., 3] > 0)
    light = np.rint(frame[..., 0] * .299 + frame[..., 1] * .587 + frame[..., 2] * .114)
    out[mask] = np.dstack([light, light, light, np.full(light.shape, alpha)])[mask].astype(np.uint8)
    return out

def each_side(draw):
    # A drawing for the pictures that look to the right also fits those to the left, mirrored.
    def all_four(body, frames):
        return [draw(body, SOUTH, frames[SOUTH]), draw(body, NORTH, frames[NORTH]), draw(body, EAST, frames[EAST]),
            draw(body, EAST, frames[WEST][:, ::-1])[:, ::-1]]
    return all_four

def inside(frame):
    # Without the outline of the body.
    solid = frame[..., 3] > 0
    inner = solid.copy()
    inner[1:] &= solid[:-1]; inner[:-1] &= solid[1:]; inner[:, 1:] &= solid[:, :-1]; inner[:, :-1] &= solid[:, 1:]
    return inner

# ---- Human: a sleeve on the left arm

def sleeve(body, frames):
    top, bottom = BODIES[body]['collar'] + 7, BODIES[body]['wrist'] - 1
    shoulder = 43 if body == 'human_male' else 41
    out = []
    for direction, frame in enumerate(frames):
        mask = np.zeros((HIGH, WIDE), bool)
        # The left arm is on the right from the front, on the left from behind, and hidden from the right.
        flip = direction in (NORTH, WEST)
        solid = (frame[:, ::-1] if flip else frame)[..., 3] > 0
        for y in range(top, bottom):
            if direction == EAST:
                break
            if direction == WEST:
                arm = BODIES[body]['arm']
                middle = np.interp(y, [a[1] for a in arm], [a[0] for a in arm])
                half = np.interp(y, [a[1] for a in arm], [a[2] for a in arm])
                left, right = int(round(middle - half)) + 1, int(round(middle + half)) - 1
            else:
                left, right = runs(solid[y])[-1]
                left = max(left, shoulder) if len(runs(solid[y])) < 2 else left
            step = (y - top) % 10
            for x in range(left + 1, right):
                mask[y, x] = step in (0, 1, 3) or step in (5, 6, 7, 8) and (x - left + (step if step < 7 else 13 - step)) % 4 < 2
        out.append(grey(frame, (mask[:, ::-1] if flip else mask) & inside(frame), 215))
    return out

# ---- Asari

def crest(body, direction, frame):
    if direction == SOUTH:
        mask = (YS <= 16) | (YS <= 20) & ((XS <= 26) | (XS >= 36))
    elif direction == NORTH:
        mask = YS <= 21
    else:
        last = {9: 40, 10: 40, 11: 37, 12: 38, 13: 36, 14: 37, 15: 37, 16: 35, 17: 34, 18: 34, 19: 31, 20: 28, 21: 27}
        mask = np.zeros((HIGH, WIDE), bool)
        for y, x in last.items():
            mask[y, :x + 1] = True
    return grey(frame, mask)

def dots(text, mirrors=None):
    # "row: columns/row: columns", the other half of the face is the mirror image.
    mask = np.zeros((HIGH, WIDE), bool)
    for line in text.split('/'):
        row, columns = line.split(':')
        for x in columns.split():
            mask[int(row), int(x)] = True
            if mirrors:
                mask[int(row), mirrors - int(x)] = True
    return mask

def asari_face(body, direction, frame):
    if direction == NORTH:
        return grey(frame, YS < 0)
    if direction == SOUTH:
        return grey(frame, dots('17: 31/18: 31/19: 28 31/20: 27 28 29/23: 27/24: 27 28/25: 28/28: 31', 62), 230)
    return grey(frame, dots('17: 38/18: 38 39/19: 36 37/20: 36 37/23: 35 36/24: 36 37/25: 37'), 230)

def asari_body(body, direction, frame):
    mask = np.zeros((HIGH, WIDE), bool)
    solid = frame[..., 3] > 0
    for y in range(36, 112, 6):
        found = runs(solid[y])
        # From the outside to the middle: arms, flanks and legs. From the side only from the back.
        starts = [(found[0][0], 1)] if direction == EAST else [(found[0][0], 1), (found[-1][1], -1)]
        if direction != EAST and len(found) == 3:
            starts += [(found[1][0], 1), (found[1][1], -1)]
        for edge, way in starts:
            for i in range(5):
                mask[y - i // 2, edge + way * (i + 1)] = True
                if i < 3:
                    mask[y + 1 - i // 2, edge + way * (i + 1)] = True
    return grey(frame, mask & inside(frame), 230)

# ---- Turian: paint on the plates of the face, never on the gaps between them

def turian_face(body, direction, frame):
    is_male = body == 'turian_male'
    if direction == SOUTH:
        mask = dots('15: 31/16: 31/17: 31/18: 26 27 31/19: 27 28 29 31/20: 28 29 30/22: 28/23: 28 29/24: 28 29/25: 29', 63) if is_male \
            else dots('12: 31 32/13: 32/14: 32/15: 27 28 32/16: 28 29 32/17: 25 26 29 30/18: 26 27 30/20: 28/21: 28/22: 28', 64)
    elif direction == EAST:
        mask = (dots('17: 40 41 45/18: 41 42 43 44/19: 42 43 44 46/22: 43 44/23: 44 45/24: 44 45/25: 44 45') if is_male
            else dots('14: 34 35 36 41/15: 36 37 38 42/16: 37 38 39 42/17: 38 39 40 42/18: 39 40/20: 40/21: 40 41/22: 40 41'))
    else:
        mask = YS < 0
    light = frame[..., :3] @ [.299, .587, .114]
    return grey(frame, mask & (light > 80))

# ---- Salarian: the darker skin of a lizard on the outside, around the skull and down the back

def morphs(body, direction, frame):
    solid = frame[..., 3] > 0
    mask = np.zeros((HIGH, WIDE), bool)
    uneven = (0, 1, 1, 2, 1, 0, 0, 1)
    for y in range(HIGH):
        found = runs(solid[y])
        more = uneven[y % 8]
        for n, (a, b) in enumerate(found):
            wide = b - a + 1
            if direction == EAST:
                if y < 32:
                    # The horns and the back of the skull, and a rim along the forehead.
                    mask[y, a:min(b, 32 if y > 16 else 31 + (y - 5) // 4) - 1 + more] = True
                    if y < 17:
                        mask[y, b - 1:b + 1] = True
                else:
                    mask[y, a:a + max(3, wide * 2 // 5) + more] = True
                continue
            if direction == NORTH:
                rim = wide if y < 60 else wide * 3 // 5 + more
            elif y < 15:
                rim = wide
            elif y < 31:
                rim = 2 if y < 24 else 1 + more
            else:
                rim = 3 + more
            is_left, is_right = a + b < 62, a + b > 64
            if not is_right or wide > 18:
                mask[y, a:min(a + rim, b + 1)] = True
            if not is_left or wide > 18:
                mask[y, max(b + 1 - rim, a):b + 1] = True
            # Single scales beside the edge.
            if y > 30 and y % 4 == 1 and wide > rim + 3:
                if not is_right or wide > 18:
                    mask[y, a + rim + 1] = True
                if not is_left or wide > 18:
                    mask[y, b - rim - 1] = True
    # Never over the eyes.
    if direction != NORTH:
        dark = frame[..., :3].sum(2) < 100
        mask &= ~(dark & (YS > 14) & (YS < 26))
    return grey(frame, mask)

# ---- Krogan: everything that is red in Bodies.dmi

def plates(body, frames):
    return [grey(frame, frame[..., 1] < frame[..., 0] * .6) for frame in frames]

# ---- Quarian: a corona around the eyes

def corona(body, frames):
    out = []
    for frame, eyes in zip(frames, draw_eyes('standard', body)):
        glow = np.zeros((HIGH, WIDE, 4), np.uint8)
        rows, columns = np.nonzero(eyes[..., 3])
        if len(rows):
            far = np.min([np.hypot(YS - y, XS - x) for y, x in zip(rows, columns)], axis=0)
            strength = np.select([far < 1, far < 1.2, far < 1.6, far < 2.2, far < 3.1, far < 3.7], [230, 170, 120, 80, 40, 18], 0)
            glow[strength > 0, :3] = 200
            glow[..., 3] = strength
        out.append(glow)
    return out

SHAPES = {
    'human_tattoos': ('sleeve', sleeve),
    'asari_crest': ('standard', each_side(crest)),
    'asari_face_markings': ('standard', each_side(asari_face)),
    'asari_body_markings': ('standard', each_side(asari_body)),
    'turian_face_markings': ('standard', each_side(turian_face)),
    'salarian_morphs': ('standard', each_side(morphs)),
    'krogan_plates': ('standard', plates),
    'quarian_eye_glow': ('corona', corona)}

def main(folder='./', again=()):
    bodies = read_dmi(folder + 'Bodies.dmi')
    os.makedirs(folder + 'special', exist_ok=True)
    for name, (shape, draw) in SHAPES.items():
        path = folder + 'special/%s.dmi' % name
        states = read_dmi(path) if os.path.exists(path) else {}
        is_new = False
        for body in EYES:
            race, sex = body.split('_')
            if not name.startswith(race):
                continue
            for state in (shape + '_' + sex, 'second_' + sex):
                if state in states and name + ' ' + state not in again:
                    continue
                is_new = True
                empty = [np.zeros((HIGH, WIDE, 4), np.uint8)] * 4
                states[state] = empty if state.startswith('second') else draw(body, bodies[body])
                print('drawn: %s %s' % (name, state))
        if is_new:
            write_dmi(path, states, WIDE, HIGH)

if __name__ == '__main__':
    main(again=sys.argv[1:])
