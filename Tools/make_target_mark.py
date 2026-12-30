# Draws TargetMark.dmi for TargetMark.dm, the crosshair on a part that is shot at, after the
# reference by Serijas: a thin circle with three short, hollow marks. White, because the game
# colors it. "glow" is the soft light behind it. Needs Pillow.
# Usage: python make_target_mark.py <TargetMark.dmi>
import math, sys
from PIL import Image, ImageDraw, ImageFilter, PngImagePlugin

RADIUS, FINE = 10.5, 8

def strokes(width, value=255):
    big = Image.new("L", (64 * FINE, 64 * FINE)); pen = ImageDraw.Draw(big); c = 32 * FINE
    r = RADIUS * FINE; w = width * FINE
    pen.ellipse((c - r - w / 2, c - r - w / 2, c + r + w / 2, c + r + w / 2), outline=value, width=round(w))
    for angle in (90, 210, 330):
        out = (math.cos(math.radians(angle)), -math.sin(math.radians(angle))); side = (-out[1], out[0])
        def spot(ahead, aside): return tuple(c + (out[i] * ahead + side[i] * aside) * FINE for i in (0, 1))
        frame = [spot(RADIUS - 1, -1.7), spot(RADIUS + 6, -1.7), spot(RADIUS + 6, 1.7), spot(RADIUS - 1, 1.7)]
        pen.polygon(frame, fill=0)
        pen.line(frame + frame[:2], fill=value, width=round(w), joint="curve")
    return big.resize((64, 64), Image.Resampling.BOX)

def main(target):
    out = Image.new("RGBA", (128, 64))
    white = Image.new("RGBA", (64, 64), "white")
    line = white.copy(); line.putalpha(strokes(1.1).point(lambda a: min(255, round(a * 1.25))))
    glow = white.copy(); glow.putalpha(strokes(3).filter(ImageFilter.GaussianBlur(2.2)))
    out.paste(line, (0, 0)); out.paste(glow, (64, 0))
    info = PngImagePlugin.PngInfo()
    info.add_text("Description", "# BEGIN DMI\nversion = 4.0\n\twidth = 64\n\theight = 64\n" + "".join('state = "%s"\n\tdirs = 1\n\tframes = 1\n' % s for s in ("mark", "glow")) + "# END DMI\n", zip=True)
    out.save(target, "PNG", pnginfo=info)

main(sys.argv[1])
