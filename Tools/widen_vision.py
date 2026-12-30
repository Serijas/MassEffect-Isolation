# Makes the sight pictures of Vision.dm larger, for the view through a scope: 512 x 512 becomes
# 1024 x 1024. The middle stays exactly the same. Outside of it, every pixel takes the value
# where the line from the middle to it leaves the old picture, so the cone just goes on. Cover
# hides everything beyond a straight line instead, so there the nearest pixel goes on.
# Usage: python widen_vision.py <folder with the pictures>
import sys
from PIL import Image

for name in ('VisionDarkness.png', 'VisionThings.png', 'VisionCover.png'):
    path = sys.argv[1] + '/' + name
    old = Image.open(path).convert('RGBA')
    if old.size != (512, 512):
        print(name, 'is', old.size, '- left alone')
        continue
    source = old.load()
    new = Image.new('RGBA', (1024, 1024))
    target = new.load()
    for y in range(1024):
        up = y - 511.5
        for x in range(1024):
            across = x - 511.5
            far = max(abs(across), abs(up))
            if far <= 255.5:
                target[x, y] = source[x - 256, y - 256]
                continue
            if name == 'VisionCover.png':
                target[x, y] = source[max(0, min(511, x - 256)), max(0, min(511, y - 256))]
                continue
            # The place on the edge of the old picture, mixed from its two nearest pixels.
            at_x = across * 255.5 / far + 255.5
            at_y = up * 255.5 / far + 255.5
            low_x, low_y = min(510, int(at_x)), min(510, int(at_y))
            part_x, part_y = at_x - low_x, at_y - low_y
            corners = ((0, 0, (1 - part_x) * (1 - part_y)), (1, 0, part_x * (1 - part_y)),
                       (0, 1, (1 - part_x) * part_y), (1, 1, part_x * part_y))
            target[x, y] = tuple(int(sum(source[low_x + i, low_y + j][c] * share for i, j, share in corners) + 0.5) for c in range(4))
    new.save(path)
    print(name, 'done')
