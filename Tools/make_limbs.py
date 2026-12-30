# Cuts the arms and legs for Limbs.dmi out of Bodies.dmi: the front of every body, turned
# to lie on the floor. Drafts, only as good as the bodies. Needs Pillow.
# Usage: python make_limbs.py <Bodies.dmi> <Limbs.dmi>
import re, sys
from PIL import Image, PngImagePlugin

def largest_piece(picture):
    pixels, seen, best = picture.load(), set(), []
    for x in range(picture.width):
        for y in range(picture.height):
            if (x, y) in seen or not pixels[x, y][3]: continue
            piece, todo = [], [(x, y)]
            seen.add((x, y))
            while todo:
                a, b = todo.pop()
                piece.append((a, b))
                for c in range(a - 1, a + 2):
                    for d in range(b - 1, b + 2):
                        if 0 <= c < picture.width and 0 <= d < picture.height and (c, d) not in seen and pixels[c, d][3]:
                            seen.add((c, d)); todo.append((c, d))
            if len(piece) > len(best): best = piece
    out = Image.new("RGBA", picture.size)
    for spot in best: out.putpixel(spot, pixels[spot])
    return out

def cut(body, limb):
    opaque = body.getchannel("A").load()
    rows = {}
    for y in range(128):
        runs, start = [], None
        for x in range(65):
            is_on = x < 64 and opaque[x, y] > 0
            if is_on and start is None: start = x
            if not is_on and start is not None: runs.append((start, x)); start = None
        if runs: rows[y] = runs
    top, bottom = min(rows), max(rows)
    height = bottom - top + 1
    out = Image.new("RGBA", (64, 128))
    if limb == "leg":
        # The left leg of the picture, from below the hip on.
        first, last = top + int(height * .56), bottom
        for y in range(first, last + 1):
            for a, b in rows.get(y, []):
                a, b = max(a, 0), min(b, 32)
                # Hands hang beside the thigh.
                if b > a and b > 20 and (a, b) == (max(rows[y][-1][0], 0) if rows[y][-1][0] < 32 else a, b) and not (len([r for r in rows[y] if r[0] < 32]) > 1 and a < 14): out.paste(body.crop((a, y, b, y + 1)), (a, y))
    else:
        first, last = top + int(height * .19), top + int(height * .6)
        gaps = {y: r[0][1] for y, r in rows.items() if first <= y <= last and len(r) > 1 and r[0][1] < 32 and r[1][0] - r[0][1] >= 1 and r[0][1] - r[0][0] >= 3 and r[0][1] < 28}
        if not gaps: return None
        upper = min(gaps)
        for y in range(first, last + 1):
            if y not in rows: continue
            a, b = rows[y][0]
            if y in gaps: b = gaps[y]
            elif y <= max(gaps): b = min(b, gaps[min(gaps, key=lambda other: abs(other - y))])
            else: continue
            if b > a: out.paste(body.crop((a, y, b, y + 1)), (a, y))
    out = largest_piece(out)
    box = out.getbbox()
    return out.crop(box) if box else None

def main(source, target):
    sheet = Image.open(source)
    names = re.findall(r'state = "([^"]+)"\s+dirs = (\d+)\s+frames = (\d+)', sheet.info["Description"])
    sheet = sheet.convert("RGBA")
    across, frame, pictures = sheet.width // 64, 0, []
    for name, dirs, frames in names:
        x, y = frame % across * 64, frame // across * 128
        frame += int(dirs) * int(frames)
        if "_" not in name or name.count("_") > 1: continue
        for limb in ("arm", "leg"):
            piece = cut(sheet.crop((x, y, x + 64, y + 128)), limb)
            if piece is None: print("no", limb, "for", name); continue
            piece = piece.transpose(Image.Transpose.ROTATE_90)
            picture = Image.new("RGBA", (64, 64))
            piece = piece.crop((0, 0, min(64, piece.width), piece.height))
            picture.paste(piece, ((64 - piece.width) // 2, (64 - piece.height) // 2 + 8))
            pictures.append((name + "_" + limb, picture))
    across = 6
    out = Image.new("RGBA", (across * 64, -(-len(pictures) // across) * 64))
    text = "# BEGIN DMI\nversion = 4.0\n\twidth = 64\n\theight = 64\n"
    for i, (name, picture) in enumerate(pictures):
        out.paste(picture, (i % across * 64, i // across * 64))
        text += 'state = "%s"\n\tdirs = 1\n\tframes = 1\n' % name
    info = PngImagePlugin.PngInfo()
    info.add_text("Description", text + "# END DMI\n", zip=True)
    out.save(target, "PNG", pnginfo=info)

main(sys.argv[1], sys.argv[2])
