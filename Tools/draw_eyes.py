# Draws eyes: eyes\human.dmi, eyes\asari.dmi and so on. Needs Python with Pillow and numpy, and
# draw_clothes.py beside it. Run it in the ME5 folder:
#
#   python Tools\draw_eyes.py                         draws only what is still missing in the files
#   python Tools\draw_eyes.py "human standard_male"   draws this one again, over what is there
#
# So nothing that was painted by hand is ever lost. Only grey tones are drawn, the game colors
# them. What the creator offers is in Eyes.dm, not here.
#
# "second" is the empty slot: it is only created, with nothing in it.
import os, sys
import numpy as np
from draw_clothes import read_dmi, write_dmi, HIGH, WIDE

TONES = {'d': 80, 'm': 128, 'l': 176}
# Dark, middle (the chosen color) and light pixels, as "row: column tone, ...". Columns and rows are
# counted from the top left like in Aseprite. The left eye is written down, and the right one is
# its mirror image: left and right column always add up to "sum". The side looks to the right.
EYES = {
    'human_male': dict(sum=62, front='16: 28l 29m', side='16: 37l 38m'),
    'human_female': dict(sum=62, front='22: 28l 29m', side='21: 37l 38m'),
    'asari_female': dict(sum=62, front='22: 28l 29m', side='21: 37l 38m'),
    'turian_male': dict(sum=63, front='15: 27d 28m/16: 28m 29l', side='15: 42d 43m/16: 43m 44l'),
    'turian_female': dict(sum=64, front='13: 27d 28m/14: 28m 29l', side='13: 37d 38m/14: 38m 39l'),
    'krogan_male': dict(sum=63, front='21: 27m 28l', side='21: 48m 49l'),
    'krogan_female': dict(sum=63, front='22: 26m 27l', side='21: 48m 49l'),
    'salarian_male': dict(sum=63, front='19: 27m 28m/20: 26m 27d 28d 29m/21: 27l 28l', side='18: 39m 40m/19: 38m 39d 40m/20: 39l 40l'),
    'salarian_female': dict(sum=63, front='20: 27m 28m/21: 26m 27d 28d 29m/22: 27l 28l', side='18: 39m 40m/19: 38m 39d 40m/20: 39l 40l'),
    'quarian_male': dict(sum=64, front='16: 28m 29l 30m/17: 29m 30d', side='16: 37m 38l/17: 38m'),
    'quarian_female': dict(sum=64, front='17: 28m 29l 30m/18: 29m 30d', side='16: 37m 38l/17: 38m')}

def draw(text, mirrors):
    frame = np.zeros((HIGH, WIDE, 4), np.uint8)
    for line in text.split('/'):
        row, pixels = line.split(':')
        for pixel in pixels.split():
            for place in (int(pixel[:-1]),) if mirrors is None else (int(pixel[:-1]), mirrors - int(pixel[:-1])):
                frame[int(row), place] = [TONES[pixel[-1]]] * 3 + [255]
    return frame

def draw_eyes(shape, body):
    empty = np.zeros((HIGH, WIDE, 4), np.uint8)
    if shape == 'second':
        return [empty] * 4
    eyes = EYES[body]
    side = draw(eyes['side'], None)
    # South, north, east, west.
    return [draw(eyes['front'], eyes['sum']), empty, side, side[:, ::-1]]

def main(folder='./', again=()):
    os.makedirs(folder + 'eyes', exist_ok=True)
    for race in ('human', 'asari', 'turian', 'krogan', 'salarian', 'quarian'):
        path = folder + 'eyes/%s.dmi' % race
        states = read_dmi(path) if os.path.exists(path) else {}
        before = len(states)
        for shape in ('standard', 'second'):
            for body in EYES:
                state = shape + '_' + body.split('_')[1]
                if body.startswith(race) and (state not in states or race + ' ' + state in again):
                    states[state] = draw_eyes(shape, body)
                    print('drawn: %s %s' % (race, state))
        if len(states) > before or any(one.startswith(race + ' ') for one in again):
            write_dmi(path, states, WIDE, HIGH)

if __name__ == '__main__':
    main(again=sys.argv[1:])
