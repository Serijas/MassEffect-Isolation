# Draws Stance.dmi: the stance icon at the bottom left of the game window.
# Usage: python3 draw_stance.py Stance.dmi
# The colors are placeholders that Stance.dm replaces with the interface style:
#   red = accent color, green = a lighter accent, blue = a darker accent, black stays.
import sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from PIL.PngImagePlugin import PngInfo

SIZE, S = 80, 12
ACCENT, LIGHT, DARK = (255, 0, 0), (0, 255, 0), (0, 0, 255)

def limb(points):
    """Points are (x, y, radius). Neighbours are joined by a tapered shape."""
    m = Image.new("L", (SIZE * S, SIZE * S))
    d = ImageDraw.Draw(m)
    for x, y, r in points:
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=255)
    for (x1, y1, r1), (x2, y2, r2) in zip(points, points[1:]):
        length = math.hypot(x2 - x1, y2 - y1) or 1
        nx, ny = -(y2 - y1) / length, (x2 - x1) / length
        d.polygon([(a * S, b * S) for a, b in [
            (x1 + nx * r1, y1 + ny * r1), (x2 + nx * r2, y2 + ny * r2),
            (x2 - nx * r2, y2 - ny * r2), (x1 - nx * r1, y1 - ny * r1)]], fill=255)
    return m

def shape(points, origin=(0, 0), angle=0):
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    m = Image.new("L", (SIZE * S, SIZE * S))
    ImageDraw.Draw(m).polygon([((origin[0] + x * c - y * s) * S, (origin[1] + x * s + y * c) * S) for x, y in points], fill=255)
    return m

class Figure:
    def __init__(self):
        self.color = Image.new("RGB", (SIZE * S, SIZE * S))
        self.alpha = Image.new("L", (SIZE * S, SIZE * S))
    def add(self, mask, color, gap=0.55):
        if gap:
            # A thin gap around each plate keeps the parts apart.
            wide = mask.filter(ImageFilter.GaussianBlur(gap * S * 0.6)).point(lambda v: 255 if v > 12 else 0)
            self.alpha.paste(0, mask=wide)
        self.color.paste(color, mask=mask)
        self.alpha.paste(255, mask=mask)

    def leg(self, hip, knee, ankle, foot, color):
        """foot: direction of the toes in degrees, 0 is right, 90 is down."""
        self.add(limb([(*hip, 3.9), (*knee, 2.6)]), color)
        self.add(limb([(*knee, 2.7), ((knee[0]*.6+ankle[0]*.4), (knee[1]*.6+ankle[1]*.4), 3.0), (*ankle, 1.9)]), color)
        c, s = math.cos(math.radians(foot)), math.sin(math.radians(foot))
        self.add(limb([(ankle[0] - c*.4, ankle[1] - s*.4, 2.0), (ankle[0] + c * 5, ankle[1] + s * 5, 1.4)]), color, 0.3)

    def arm(self, shoulder, elbow, hand, color):
        self.add(limb([(*shoulder, 2.4), (*elbow, 1.9)]), color)
        self.add(limb([(*elbow, 2.25), (*hand, 1.5)]), color, 0.4)
        self.add(limb([(*hand, 1.75)]), color, 0)

    def torso(self, shoulder, hip):
        angle = math.degrees(math.atan2(hip[1] - shoulder[1], hip[0] - shoulder[0])) - 90
        length = math.hypot(hip[0] - shoulder[0], hip[1] - shoulder[1])
        k = length / 16
        # Chest plate, belly, belt. Seen from the side, the front is on the right.
        self.add(shape([(-4, 5*k), (3.9, 5*k), (3.6, 13*k), (-3.8, 13*k)], shoulder, angle), DARK, 0)
        self.add(shape([(-4, -4.6), (2.6, -5), (5.4, -1.4), (6.4, 3*k), (4.6, 8.4*k), (-4.2, 9*k), (-5.4, 4*k), (-5.4, -2)], shoulder, angle), ACCENT)
        self.add(shape([(-7.8, -1.6), (-5.6, -3), (-5.6, 6.4*k), (-7.4, 5.6*k)], shoulder, angle), ACCENT, 0.4)
        self.add(shape([(-4.2, 12.2*k), (4, 12*k), (4.4, 17*k), (-4.7, 17.4*k)], shoulder, angle), ACCENT)

    def pauldron(self, shoulder, angle=0):
        self.add(shape([(-3.9, -2.4), (-1.2, -4.3), (2.4, -3.8), (4.1, -.6), (3.4, 3.6), (-3.2, 4.1)], shoulder, angle), ACCENT)
        self.add(shape([(-2.3, 0.4), (2.7, 0.1), (2.6, 1.6), (-2.2, 1.9)], shoulder, angle), LIGHT, 0)

    def helmet(self, at, angle=0):
        self.add(shape([(-3.2, 2.5), (2.4, 2.5), (2.6, 7), (-3.6, 7)], at, angle), DARK, 0)
        self.add(shape([(-4.9, -1.4), (-4, -4), (-1.6, -5.4), (1.6, -5.3), (3.9, -3.6), (4.8, -1.4), (4.9, .6), (5.7, 2.2), (5.1, 4.2), (2.8, 5.2), (.4, 4.9), (-1.4, 3.4), (-4.2, 3.2), (-5, 1.2)], at, angle), ACCENT)
        self.add(shape([(-.4, -2), (4.7, -1.8), (5.1, .7), (1.6, .5)], at, angle), LIGHT, 0.25)

def standing():
    f = Figure()
    f.arm((42.5, 27), (45, 35.5), (48.8, 42), DARK)
    f.leg((41.5, 43), (45.6, 55), (46.6, 66.6), 9, DARK)
    f.torso((40, 26), (39.5, 42))
    f.leg((38.6, 43.5), (37.8, 55.3), (33.4, 66.8), 9, ACCENT)
    f.helmet((41.4, 14.8))
    f.arm((38.6, 27), (35.6, 36), (38.8, 44), ACCENT)
    f.pauldron((38.8, 25.6))
    return f

def crouched():
    f = Figure()
    f.arm((43, 40), (47.5, 47), (52, 49), DARK)
    f.leg((37, 54.5), (51, 53), (49.8, 66.6), 9, DARK)
    f.torso((41, 38.8), (35.5, 53))
    f.leg((35.2, 55), (39.6, 66.3), (27.8, 65), 118, ACCENT)
    f.helmet((45.6, 28), 6)
    f.arm((40, 40), (39.8, 49.5), (47.6, 50.2), ACCENT)
    f.pauldron((40.2, 39), 14)
    return f

def prone():
    f = Figure()
    f.arm((54, 60), (59.5, 67), (67.5, 67), DARK)
    f.leg((34, 65), (23, 65.2), (12, 64.6), 150, DARK)
    f.torso((52, 58.4), (36, 63.2))
    f.leg((34.5, 65.2), (22, 66.4), (10.5, 66.8), 168, ACCENT)
    f.helmet((61.6, 52.4), 6)
    f.arm((52.5, 60), (54.6, 67.2), (63, 67.4), ACCENT)
    f.pauldron((52, 59.5), 62)
    return f

def finish(figure):
    """Shrinks, adds a soft glow, the corners and a slightly dark ground."""
    a = np.asarray(figure.alpha, float) / 255
    c = np.asarray(figure.color, float) / 255 * a[..., None]
    def shrink(x):
        return x.reshape(SIZE, S, SIZE, S, *x.shape[2:]).mean(axis=(1, 3))
    a, c = shrink(a), shrink(c)
    glow = np.asarray(Image.fromarray((a * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(2.2)), float) / 255 * 0.4
    ground = np.zeros((SIZE, SIZE)); ground[3:77, 3:77] = 0.34
    corners = np.zeros((SIZE, SIZE))
    for x in (0, 1):
        for y in (0, 1):
            q = np.zeros((SIZE, SIZE)); q[2, 2:13] = 1; q[2:13, 2] = 1
            corners = np.maximum(corners, q[::-1 if y else 1, ::-1 if x else 1])
    out_c, out_a = np.zeros((SIZE, SIZE, 3)), ground.copy()
    for layer_a, layer_c in ((glow, np.array(ACCENT) / 255 * glow[..., None]), (corners, np.array(ACCENT) / 255 * corners[..., None]), (a, c)):
        out_c = layer_c + out_c * (1 - layer_a[..., None])
        out_a = layer_a + out_a * (1 - layer_a)
    rgb = np.where(out_a[..., None] > 0, out_c / np.maximum(out_a[..., None], 1e-6), 0)
    return Image.fromarray((np.dstack([rgb, out_a]).clip(0, 1) * 255).round().astype("uint8"), "RGBA")

if __name__ == "__main__":
    names = ("standing", "crouched", "prone")
    sheet = Image.new("RGBA", (SIZE * 3, SIZE))
    for i, make in enumerate((standing, crouched, prone)):
        sheet.paste(finish(make()), (i * SIZE, 0))
    text = "# BEGIN DMI\nversion = 4.0\n\twidth = %d\n\theight = %d\n" % (SIZE, SIZE)
    text += "".join('state = "%s"\n\tdirs = 1\n\tframes = 1\n' % n for n in names) + "# END DMI\n"
    info = PngInfo()
    info.add_text("Description", text, zip=True)
    sheet.save(sys.argv[1], "PNG", pnginfo=info)
