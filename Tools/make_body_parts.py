# Draws BodyParts.dmi, the map of the body parts for BodyParts.dm: the same states, size and
# directions as Bodies.dmi, every pixel in the color of the part it belongs to. The colors go
# on beyond the body, because the game asks Bodies.dmi where the body itself is. So it still
# fits when a body is redrawn a little. Afterwards it can be corrected by hand. Needs Pillow.
# Usage: python make_body_parts.py <Bodies.dmi> <BodyParts.dmi> [<preview.png>]
import re, sys
from PIL import Image, PngImagePlugin

COLORS = {"head": (255, 0, 0), "torso": (0, 255, 0), "stomach": (0, 0, 255), "left_arm": (255, 255, 0),
          "right_arm": (255, 0, 255), "left_leg": (0, 255, 255), "right_leg": (255, 255, 255)}

# Shots at the chest fly as low as row 46, see ShotHeights() in Weapons.dm.
CHEST_ENDS = 47

# Rows from the top of the picture: where the head, the chest, the stomach and the hands end
# and the shoulders begin, then half the width of the chest between the shoulders.
FRONT = {
    "human_male": (23, 44, 64, 75, 23, 11), "human_female": (28, 47, 64, 77, 31, 10),
    "asari_female": (28, 47, 65, 77, 31, 10), "quarian_male": (28, 45, 68, 79, 28, 10),
    "quarian_female": (31, 48, 69, 80, 32, 9), "turian_male": (27, 45, 67, 83, 27, 12),
    "turian_female": (27, 46, 67, 81, 28, 9), "salarian_male": (31, 45, 66, 84, 31, 8),
    "salarian_female": (31, 46, 66, 84, 31, 8), "krogan_male": (33, 48, 73, 86, 25, 16),
    "krogan_female": (35, 52, 74, 86, 28, 15)}
# Some are drawn a little higher from behind, and a krogan's head is hidden by the hump.
BACK_HIGHER = {"human_male": 2, "human_female": 2, "asari_female": 2, "turian_male": 2}
BACK_HEAD = {"turian_male": 23, "krogan_male": 14, "krogan_female": 22}
# From the side, facing east: where the head ends, the arms begin, and the chest and the
# stomach end. Shots at arms fly as low as row 70, so the stomach ends below that.
SIDE = {
    "human_male": (24, 27, 45, 71), "human_female": (30, 32, 48, 71), "asari_female": (29, 32, 48, 71),
    "quarian_male": (28, 30, 46, 71), "quarian_female": (31, 33, 48, 71), "turian_male": (26, 28, 45, 71),
    "turian_female": (26, 30, 46, 71), "salarian_male": (31, 32, 46, 71), "salarian_female": (31, 32, 46, 71),
    "krogan_male": (21, 27, 48, 73), "krogan_female": (26, 32, 52, 74)}
# Nobody can protect a part by standing sideways (Serijas): next to each other there are the
# arm farther from the viewer on the side the person looks to, the chest or stomach, this many
# columns wide, and the arm towards the viewer at the back. Legs are two halves in the same order.
MIDDLE = 12
MIDDLE_WIDE = {"krogan_male": 16, "krogan_female": 16}
# From the side, heads that do not end in a straight line: (first row, row after the last,
# first column, column after the last, part).
SIDE_MORE = {
    "turian_male": [(20, 26, 0, 32, "torso")], "salarian_male": [(21, 31, 0, 34, "torso")],
    "salarian_female": [(21, 31, 0, 34, "torso")],
    "krogan_male": [(0, 21, 0, 25, "torso"), (14, 21, 0, 30, "torso"), (21, 36, 37, 64, "head")],
    "krogan_female": [(0, 26, 0, 26, "torso"), (22, 26, 0, 30, "torso"), (26, 38, 38, 64, "head")]}

def between(points, row, column):
    points = sorted(points)
    if row <= points[0][0]: return points[0][column]
    for a, b in zip(points, points[1:]):
        if row <= b[0]: return a[column] + (b[column] - a[column]) * (row - a[0]) / (b[0] - a[0])
    return points[-1][column]

def runs(alpha, y):
    out, start = [], None
    for x in range(65):
        on = x < 64 and alpha[x, y] > 0
        if on and start is None: start = x
        if not on and start is not None: out.append((start, x)); start = None
    return out

def upright(body, name, is_back):
    head, chest, stomach, hands, shoulders, wide = FRONT[name]
    chest = max(chest, CHEST_ENDS)
    up = BACK_HIGHER.get(name, 0) if is_back else 0
    if is_back: head = BACK_HEAD.get(name, head)
    head, chest, stomach, hands, shoulders = (row - up for row in (head, chest, stomach, hands + 2 * up, shoulders))
    alpha = body.getchannel("A").load()
    # How far from the middle the arms begin: in the gap beside the body where there is one.
    gaps = [(shoulders, wide)]
    for y in range(shoulders + 4, hands):
        for side in (0, 1):
            row = [(64 - b, 64 - a) for a, b in runs(alpha, y)][::-1] if side else runs(alpha, y)
            row = [r for r in row if r[0] < 32]
            if len(row) > 1: gaps.append((y + side / 2, 32 - (row[-2][1] + row[-1][0]) / 2))
    out = Image.new("RGB", (64, 128)); put = out.load()
    for y in range(128):
        arm = between(gaps, y, 1)
        for x in range(64):
            # Left and right are those of the person.
            side = "left" if (x >= 32) != is_back else "right"
            if shoulders <= y < hands and abs(x + .5 - 32) > arm: part = side + "_arm"
            elif y < head: part = "head"
            elif y < chest: part = "torso"
            elif y < stomach: part = "stomach"
            else: part = side + "_leg"
            put[x, y] = COLORS[part]
    return out

def sideways(body, name, near, far):
    head, shoulders, chest, stomach = SIDE[name]
    chest = max(chest, CHEST_ENDS)
    alpha = body.getchannel("A").load()
    # The middle of the body in every row, without jumps.
    middles = {y: (row[0][0] + row[-1][1]) / 2 for y in range(128) for row in [runs(alpha, y)] if row}
    wide = MIDDLE_WIDE.get(name, MIDDLE) / 2
    out = Image.new("RGB", (64, 128)); put = out.load()
    for y in range(128):
        around = [middles[r] for r in range(y - 6, y + 7) if r in middles and (r < stomach) == (y < stomach)]
        middle = sum(around) / len(around) if around else 32
        for x in range(64):
            off = x + .5 - middle
            side = far if off > 0 else near
            if y >= stomach: part = side + "_leg"
            elif y >= shoulders and abs(off) > wide: part = side + "_arm"
            else: part = "head" if y < head else "torso" if y < chest else "stomach"
            for top, end, first, last, other in SIDE_MORE.get(name, []):
                if top <= y < end and first <= x < last: part = other
            put[x, y] = COLORS[part]
    return out

def main(source, target, preview=None):
    sheet = Image.open(source)
    text = sheet.info["Description"]
    names = re.findall(r'state = "([^"]+)"\s+dirs = 4\s+frames = 1\b', text)
    sheet = sheet.convert("RGBA")
    names = [(i, name) for i, name in enumerate(names) if name in FRONT]
    across = 8
    out = Image.new("RGB", (across * 64, -(-len(names) * 4 // across) * 128))
    look = Image.new("RGB", (len(names) * 192, 4 * 384), (40, 40, 60))
    text = "# BEGIN DMI\nversion = 4.0\n\twidth = 64\n\theight = 128\n"
    for i, (old, name) in enumerate(names):
        for d in range(4):
            n = old * 4 + d
            x, y = n % (sheet.width // 64) * 64, n // (sheet.width // 64) * 128
            body = sheet.crop((x, y, x + 64, y + 128))
            if d < 2: parts = upright(body, name, d == 1)
            # Facing east, the right side is towards the viewer.
            elif d == 2: parts = sideways(body, name, "right", "left")
            else:
                flip = Image.Transpose.FLIP_LEFT_RIGHT
                parts = sideways(body.transpose(flip), name, "left", "right").transpose(flip)
            n = i * 4 + d
            out.paste(parts, (n % across * 64, n // across * 128))
            mixed = Image.blend(body.convert("RGB"), parts, .45).resize((192, 384), 0)
            # Beside the body from the side, clicks on the strips count too, see SIDE_REACH.
            if d >= 2:
                alpha, strips = body.getchannel("A").load(), Image.new("L", (64, 128))
                for y in range(128):
                    row = runs(alpha, y)
                    for x in range(64):
                        part = parts.getpixel((x, y))
                        if row and row[0][0] - 16 <= x < row[-1][1] + 16 and part not in (COLORS["head"], COLORS["torso"], COLORS["stomach"]): strips.putpixel((x, y), 110)
                look.paste(parts.resize((192, 384), 0), (i * 192, d * 384), strips.resize((192, 384), 0))
            look.paste(mixed, (i * 192, d * 384), body.getchannel("A").point(lambda a: 255 if a else 0).resize((192, 384), 0))
        text += 'state = "%s"\n\tdirs = 4\n\tframes = 1\n' % name
    info = PngImagePlugin.PngInfo()
    info.add_text("Description", text + "# END DMI\n", zip=True)
    out.convert("RGBA").save(target, "PNG", pnginfo=info)
    if preview: look.save(preview)

main(*sys.argv[1:])
