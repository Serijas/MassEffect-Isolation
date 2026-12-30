# Draws the mouse pointer: Pointer.dmi for the map and PointerPictures.js for the windows.
# The shape is the open A of ISOLATION in the logo: a sharp tip, and a sharp notch in its broad end.
# Everything is calculated here; no outside pictures are used.
#   powershell -ExecutionPolicy Bypass -File DrawPointer.ps1 -Out <folder>
#
# The pictures hold no colors of their own. Red, green and blue say how much of the pointer's
# color, its bright and its dark shade belongs into each pixel, and the game mixes them (Pointer.dm).
param([string]$Out = (Split-Path $PSScriptRoot), [double]$Turn = -24, [string]$Preview = '')

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.IO.Compression;
using System.Text;

public static class Pointer {
    public const int Size = 32;
    // The tip: this pixel is the one that clicks, counted from the top left.
    public const int TipX = 6, TipY = 5;
    const int Fine = 8;

    static double Clamp(double v) { return v < 0 ? 0 : v > 1 ? 1 : v; }

    // Distance to a line from a to b.
    static double Line(double x, double y, PointF a, PointF b) {
        double dx = b.X - a.X, dy = b.Y - a.Y, t = Clamp(((x - a.X)*dx + (y - a.Y)*dy)/(dx*dx + dy*dy));
        double ox = x - a.X - dx*t, oy = y - a.Y - dy*t;
        return Math.Sqrt(ox*ox + oy*oy);
    }
    static bool Inside(double x, double y, PointF[] p) {
        bool isIn = false;
        for (int i = 0, k = p.Length - 1; i < p.Length; k = i++)
            if ((p[i].Y > y) != (p[k].Y > y) && x < (p[k].X - p[i].X)*(y - p[i].Y)/(p[k].Y - p[i].Y) + p[i].X) isIn = !isIn;
        return isIn;
    }
    // Lays a color with this opacity over what is there. Colors are accent, bright, dark.
    static void Over(double[] c, int color, double a) {
        a = Clamp(a);
        for (int k = 0; k < 4; k++) c[k] *= 1 - a;
        c[color] += a; c[3] += a;
    }

    // kind: 0 normal, 1 over something usable, 2 text field, 3 and 4 dividers that move sideways or up and down
    public static Bitmap Draw(int kind, double turn) {
        Bitmap picture = new Bitmap(Size, Size, PixelFormat.Format32bppArgb);
        double angle = turn*Math.PI/180, cos = Math.Cos(angle), sin = Math.Sin(angle);
        double tx = TipX + .5, ty = TipY + .3;
        double[,] shape = { {0, 0}, {6.9, 20.5}, {0, 13.4}, {-6.9, 20.5} };
        PointF[] a = new PointF[4];
        for (int i = 0; i < 4; i++) a[i] = new PointF((float)(tx + shape[i,0]*cos - shape[i,1]*sin), (float)(ty + shape[i,0]*sin + shape[i,1]*cos));
        // The ring lies around the notch, behind the glass.
        double rx = tx - 14.4*sin, ry = ty + 14.4*cos, radius = 10.3;
        for (int py = 0; py < Size; py++) for (int px = 0; px < Size; px++) {
            double[] sum = new double[4];
            for (int s = 0; s < Fine*Fine; s++) {
                double x = px + (s % Fine + .5)/Fine, y = py + (s/Fine + .5)/Fine;
                double[] c = new double[4];
                if (kind > 2) {
                    // Two small pointers back to back, with the divider between them.
                    double along = kind == 3 ? x - 16 : y - 16, across = kind == 3 ? y - 16 : x - 16, far = Math.Abs(along);
                    PointF[] head = { new PointF(13.2f, 0), new PointF(4.2f, 5.6f), new PointF(6.8f, 0), new PointF(4.2f, -5.6f) };
                    double near = 99;
                    for (int i = 0; i < 4; i++) near = Math.Min(near, Line(far, across, head[i], head[(i + 1)%4]));
                    bool isHead = Inside(far, across, head), isBar = far < .7 && Math.Abs(across) < 7;
                    double bar = Math.Max(far - .7, Math.Abs(across) - 7), close = isHead ? 0 : Math.Min(near, Math.Max(bar, 0));
                    Over(c, 0, .55*Math.Exp(-close/1.5));
                    if (close < 1) Over(c, 2, .8);
                    if (isBar) Over(c, 1, .95);
                    if (isHead) { Over(c, 0, 1); Over(c, 1, across < 0 ? .4 : .12); if (near < .95) Over(c, 1, .95); }
                } else if (kind == 2) {
                    // A thin line with two small serifs that open like the notch.
                    double d = Math.Max(Math.Abs(x - 16.5) - .5, Math.Abs(y - 16) - 8);
                    double e = Math.Abs(y - 16) - 8;
                    double serif = Math.Max(Math.Abs(Math.Abs(x - 16.5)*.6 - e) - .6, Math.Abs(x - 16.5) - 3.6);
                    if (e < -1) serif = 9;
                    d = Math.Min(d, serif);
                    Over(c, 0, .55*Math.Exp(-Math.Max(d, 0)/1.5));
                    Over(c, 2, d < 1 ? .55 : 0);
                    if (d < 0) Over(c, 1, 1);
                } else {
                    bool isOver = kind == 1;
                    double edge = 99;
                    for (int i = 0; i < 4; i++) edge = Math.Min(edge, Line(x, y, a[i], a[(i + 1)%4]));
                    bool isIn = Inside(x, y, a);
                    Over(c, 0, (isOver ? .75 : .5)*Math.Exp(-(isIn ? 0 : edge)/(isOver ? 1.9 : 1.6)));
                    if (isOver) {
                        double r = Math.Sqrt((x - rx)*(x - rx) + (y - ry)*(y - ry)), around = Math.Atan2(y - ry, x - rx);
                        // Four pieces with gaps, turned along with the pointer.
                        double part = ((around - angle)/(Math.PI/2) + 8.5)%1;
                        double off = Math.Abs(r - radius);
                        if (part > .13 && part < .87) {
                            Over(c, 0, .6*Math.Exp(-off/1.3));
                            Over(c, 2, off < 1.6 ? .5 : 0);
                            Over(c, 1, off < .8 ? .95 : 0);
                        }
                    }
                    // A dark rim keeps it readable on bright ground.
                    if (!isIn && edge < 1) Over(c, 2, .8);
                    if (isIn) {
                        double down = ((x - tx)*-sin + (y - ty)*cos)/20.5, side = (x - tx)*cos + (y - ty)*sin;
                        Over(c, 2, .75);
                        Over(c, 0, isOver ? 1 : .85);
                        // Glass: one half catches the light, and the tip glows.
                        Over(c, 1, (side < 0 ? .34 : .06) + (isOver ? .3 : 0) + .4*Math.Pow(1 - Clamp(down), 2));
                        if (edge < 1.05) Over(c, 1, .95);
                    }
                }
                for (int k = 0; k < 4; k++) sum[k] += c[k]/(Fine*Fine);
            }
            if (sum[3] < .02) continue;
            int red = (int)Math.Round(sum[0]/sum[3]*255), green = (int)Math.Round(sum[1]/sum[3]*255);
            picture.SetPixel(px, py, Color.FromArgb((int)Math.Round(Clamp(sum[3])*255), red, green, Math.Max(0, 255 - red - green)));
        }
        return picture;
    }

    public static byte[] Png(Bitmap b) { using (MemoryStream m = new MemoryStream()) { b.Save(m, ImageFormat.Png); return m.ToArray(); } }

    static uint Crc(byte[] d) {
        uint c = 0xffffffff;
        foreach (byte v in d) { c ^= v; for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1; }
        return ~c;
    }
    static byte[] Big(uint v) { return new byte[] { (byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v }; }

    // A .dmi is a .png with a compressed description of its states.
    public static void SaveDmi(string path, Bitmap[] pictures, string[] names, string[] hotspots) {
        int w = pictures[0].Width; StringBuilder text = new StringBuilder("# BEGIN DMI\nversion = 4.0\n\twidth = " + w + "\n\theight = " + w + "\n");
        Bitmap sheet = new Bitmap(w*pictures.Length, w, PixelFormat.Format32bppArgb);
        for (int i = 0; i < pictures.Length; i++) {
            for (int y = 0; y < w; y++) for (int x = 0; x < w; x++) sheet.SetPixel(i*w + x, y, pictures[i].GetPixel(x, y));
            text.Append("state = \"" + names[i] + "\"\n\tdirs = 1\n\tframes = 1\n");
            if (hotspots[i] != "") text.Append("\thotspot = " + hotspots[i] + "\n");
        }
        byte[] raw = Encoding.ASCII.GetBytes(text.Append("# END DMI\n").ToString()), png = Png(sheet);
        MemoryStream body = new MemoryStream();
        byte[] head = Encoding.ASCII.GetBytes("zTXtDescription\0\0"); body.Write(head, 0, head.Length);
        body.WriteByte(0x78); body.WriteByte(0x9c);
        using (DeflateStream z = new DeflateStream(body, CompressionMode.Compress, true)) z.Write(raw, 0, raw.Length);
        uint s1 = 1, s2 = 0; foreach (byte v in raw) { s1 = (s1 + v)%65521; s2 = (s2 + s1)%65521; }
        body.Write(Big(s2 << 16 | s1), 0, 4);
        byte[] chunk = body.ToArray();
        using (FileStream f = File.Create(path)) {
            // Right after the header, which is always 33 bytes long.
            f.Write(png, 0, 33); f.Write(Big((uint)chunk.Length - 4), 0, 4); f.Write(chunk, 0, chunk.Length); f.Write(Big(Crc(chunk)), 0, 4);
            f.Write(png, 33, png.Length - 33);
        }
    }

    public static Bitmap Tint(Bitmap b, Color accent, Color bright, Color dark) {
        Bitmap r = new Bitmap(b.Width, b.Height, PixelFormat.Format32bppArgb);
        for (int y = 0; y < b.Height; y++) for (int x = 0; x < b.Width; x++) {
            Color p = b.GetPixel(x, y);
            r.SetPixel(x, y, Color.FromArgb(p.A, Math.Min(255, (p.R*accent.R + p.G*bright.R + p.B*dark.R)/255), Math.Min(255, (p.R*accent.G + p.G*bright.G + p.B*dark.G)/255), Math.Min(255, (p.R*accent.B + p.G*bright.B + p.B*dark.B)/255)));
        }
        return r;
    }
}
'@

$pictures = 0..4 | ForEach-Object { [Pointer]::Draw($_, $Turn) }
# The click point counts from the top left, starting with 0. The last number is the picture.
$tip = "$([Pointer]::TipX),$([Pointer]::TipY),1"
[Pointer]::SaveDmi((Join-Path $Out 'Pointer.dmi'), [Drawing.Bitmap[]]$pictures[0..1], [string[]]('', 'over'), [string[]]($tip, $tip))
$data = $pictures | ForEach-Object { "'" + [Convert]::ToBase64String([Pointer]::Png($_)) + "'" }
$script = "// Made by Tools\DrawPointer.ps1: the pointer's pictures and click points for Pointer.js.`r`nvar pointerPictures={arrow:[$($data[0]),$([Pointer]::TipX),$([Pointer]::TipY)],`r`n  over:[$($data[1]),$([Pointer]::TipX),$([Pointer]::TipY)],`r`n  text:[$($data[2]),16,16],`r`n  wide:[$($data[3]),16,16],`r`n  tall:[$($data[4]),16,16]};`r`n"
[IO.File]::WriteAllText((Join-Path $Out 'PointerPictures.js'), $script)

if ($Preview) {
    $c = { param($h) [Drawing.ColorTranslator]::FromHtml($h) }
    $sheet = New-Object Drawing.Bitmap 2000, 800
    $g = [Drawing.Graphics]::FromImage($sheet); $g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
    $row = 0
    foreach ($style in @(@('#BD5915', '#FFF0D0', '#211006'), @('#1B6FA3', '#EAF7FF', '#06131F'))) {
        $col = 0
        foreach ($ground in '#1c1e24', '#a8adb5') {
            $g.FillRectangle((New-Object Drawing.SolidBrush (& $c $ground)), $col * 1000, $row * 400, 1000, 400)
            for ($i = 0; $i -lt 5; $i++) {
                $b = [Pointer]::Tint($pictures[$i], (& $c $style[0]), (& $c $style[1]), (& $c $style[2]))
                $g.DrawImage($b, $col * 1000 + $i * 195 + 5, $row * 400 + 10, 192, 192)
                $g.DrawImage($b, $col * 1000 + $i * 195 + 80, $row * 400 + 270, 32, 32)
            }
            $col++
        }
        $row++
    }
    $sheet.Save($Preview)
}
