# Draws the title screen pictures: TitleSpace.png, TitleLogo.png, TitleWord.png, TitleName.png,
# TitleShip1.png, TitleShip2.png.
# Everything is calculated here; no outside pictures are used. The only font is Orbitron from fonts\.
#   powershell -ExecutionPolicy Bypass -File DrawTitleScreen.ps1 -Out <folder>
param([string]$Out = (Split-Path $PSScriptRoot), [string]$Fonts = (Join-Path (Split-Path $PSScriptRoot) 'fonts'))

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;

public class Canvas {
    public int W, H; public float[] R, G, B, A;
    public Canvas(int w, int h) { W = w; H = h; R = new float[w*h]; G = new float[w*h]; B = new float[w*h]; A = new float[w*h]; }
    public void Add(int x, int y, double r, double g, double b) {
        if (x < 0 || y < 0 || x >= W || y >= H) return;
        int i = y*W + x; R[i] += (float)r; G[i] += (float)g; B[i] += (float)b;
    }
    public void Mix(int x, int y, double r, double g, double b, double a) {
        if (a <= 0 || x < 0 || y < 0 || x >= W || y >= H) return;
        if (a > 1) a = 1;
        int i = y*W + x; float t = (float)a;
        R[i] += ((float)r - R[i])*t; G[i] += ((float)g - G[i])*t; B[i] += ((float)b - B[i])*t; A[i] += (1 - A[i])*t;
    }
}

public static class Title {
    static double Clamp(double v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
    static double Smooth(double a, double b, double v) { v = Clamp((v - a)/(b - a)); return v*v*(3 - 2*v); }
    static double Lerp(double a, double b, double t) { return a + (b - a)*t; }

    static double Hash(int x, int y, int z) {
        unchecked {
            uint h = (uint)x*374761393u + (uint)y*668265263u + (uint)z*2147483647u;
            h = (h ^ (h >> 13))*1274126177u; h ^= h >> 16; h *= 2654435761u; h ^= h >> 15;
            return h/4294967295.0;
        }
    }
    static double Noise(double x, double y, double z) {
        int ix = (int)Math.Floor(x), iy = (int)Math.Floor(y), iz = (int)Math.Floor(z);
        double fx = x - ix, fy = y - iy, fz = z - iz;
        fx = fx*fx*fx*(fx*(fx*6 - 15) + 10); fy = fy*fy*fy*(fy*(fy*6 - 15) + 10); fz = fz*fz*fz*(fz*(fz*6 - 15) + 10);
        double a = Lerp(Lerp(Hash(ix,iy,iz), Hash(ix+1,iy,iz), fx), Lerp(Hash(ix,iy+1,iz), Hash(ix+1,iy+1,iz), fx), fy);
        double b = Lerp(Lerp(Hash(ix,iy,iz+1), Hash(ix+1,iy,iz+1), fx), Lerp(Hash(ix,iy+1,iz+1), Hash(ix+1,iy+1,iz+1), fx), fy);
        return Lerp(a, b, fz);
    }
    static double Fbm(double x, double y, double z, int octaves) {
        double sum = 0, size = 0.5, total = 0;
        for (int i = 0; i < octaves; i++) {
            sum += Noise(x, y, z)*size; total += size; size *= 0.52;
            double nx = x*1.62 + y*1.18 + 3.1, ny = y*1.62 - x*1.18 + 7.7; x = nx; y = ny; z = z*2.0 + 1.3;
        }
        return sum/total;
    }
    static double Clouds(double x, double y, double z, double scale, int octaves) {
        x *= scale; y *= scale; z *= scale;
        double wx = Fbm(x*0.9 + 5, y*0.9, z*0.9, 4) - 0.5, wy = Fbm(x*0.9, y*0.9 + 9, z*0.9, 4) - 0.5;
        return Fbm(x + wx*1.5, y*1.35 + wy*1.4, z + wx, octaves);
    }

    // A planet seen from close by, lit from behind its edge. Towns glow on the night side.
    static void Planet(Canvas c, double cx, double cy, double radius, double lx, double ly, double lz, double scale, double air, int seed) {
        double ll = Math.Sqrt(lx*lx + ly*ly + lz*lz); lx /= ll; ly /= ll; lz /= ll;
        for (int y = 0; y < c.H; y++) for (int x = 0; x < c.W; x++) {
            double dx = (x + 0.5 - cx)/radius, dy = (y + 0.5 - cy)/radius, d = Math.Sqrt(dx*dx + dy*dy);
            double edge = (d - 1)*radius;
            double rim = Clamp(0.12 + 1.25*((dx*lx + dy*ly)/Math.Max(d, 0.001)));
            if (edge > -1) {
                double glow = Math.Exp(-Math.Max(edge, 0)/air)*0.75*rim*rim + Math.Exp(-Math.Max(edge, 0)/(air*5))*0.20*rim*rim;
                c.Add(x, y, glow*0.16, glow*0.46, glow*1.0);
            }
            if (edge > 0.5) continue;
            double nz = Math.Sqrt(Math.Max(0, 1 - d*d)), cover = Clamp(0.5 - edge);
            double light = dx*lx + dy*ly + nz*lz;
            double sx = dx + seed*3.7, sy = dy, sz = nz;
            double land = Fbm(sx*4.2*scale, sy*4.2*scale, sz*4.2*scale, 6);
            double cloud = Clouds(sx, sy, sz, 3.4*scale, 7);
            double towardLight = Clouds(sx + lx*0.012/scale, sy + ly*0.012/scale, sz, 3.4*scale, 7);
            double thick = Smooth(0.42, 0.62, cloud), relief = Clamp(0.62 + (cloud - towardLight)*9);
            double day = Smooth(-0.06, 0.55, light), dusk = Smooth(-0.10, 0.06, light)*(1 - Smooth(0.06, 0.34, light));
            double onLand = Smooth(0.50, 0.55, land), grit = Fbm(sx*30*scale, sy*30*scale, sz*30*scale, 3);
            double r = Lerp(0.030, 0.10 + grit*0.13, onLand), g = Lerp(0.070, 0.085 + grit*0.10, onLand), b = Lerp(0.135, 0.065 + grit*0.06, onLand);
            r = Lerp(r, 0.80*relief, thick*0.93); g = Lerp(g, 0.66*relief, thick*0.93); b = Lerp(b, 0.54*relief, thick*0.93);
            r = r*day*0.95 + dusk*thick*0.13*relief; g = g*day*0.95 + dusk*thick*0.060*relief; b = b*day*1.0 + dusk*thick*0.030*relief;
            // Moonlight keeps the night side from going flat black.
            r += 0.010 + thick*0.016*relief; g += 0.016 + thick*0.022*relief; b += 0.034 + thick*0.036*relief;
            double haze = Math.Pow(1 - nz, 3.2)*rim, line = Math.Exp(edge/(air*0.30))*rim*rim;
            r += haze*0.10 + line*0.42; g += haze*0.27 + line*0.72; b += haze*0.62 + line*1.05;
            int i = y*c.W + x; float t = (float)cover;
            c.R[i] = c.R[i]*(1 - t) + (float)r*t; c.G[i] = c.G[i]*(1 - t) + (float)g*t; c.B[i] = c.B[i]*(1 - t) + (float)b*t;
        }
    }

    // Towns: bright centres, with roads wandering away from them.
    static void Towns(Canvas c, double cx, double cy, double radius, double lx, double ly, double lz, int count, double size, int seed) {
        Random random = new Random(seed);
        double ll = Math.Sqrt(lx*lx + ly*ly + lz*lz); lx /= ll; ly /= ll; lz /= ll;
        for (int n = 0; n < count; n++) {
            double tx = random.NextDouble()*c.W, ty = random.NextDouble()*c.H;
            double strength = 0.25 + Math.Pow(random.NextDouble(), 2.2)*0.85;
            int roads = 3 + (int)(strength*7);
            for (int road = 0; road < roads; road++) {
                double x = tx, y = ty, angle = random.NextDouble()*Math.PI*2, length = (6 + random.NextDouble()*26)*size*strength;
                for (double s = 0; s < length; s += 0.8) {
                    angle += (random.NextDouble() - 0.5)*0.7;
                    double dx = (x - cx)/radius, dy = (y - cy)/radius, d2 = dx*dx + dy*dy;
                    if (d2 > 0.985) break;
                    double nz = Math.Sqrt(1 - d2), night = 1 - Smooth(-0.10, 0.05, dx*lx + dy*ly + nz*lz);
                    x += Math.Cos(angle)*0.8; y += Math.Sin(angle)*0.8*(0.35 + 0.65*nz);
                    double fade = 1 - s/length, lamp = random.NextDouble() < 0.42 ? strength*fade*night*(0.25 + random.NextDouble()*0.75) : 0;
                    c.Add((int)x, (int)y, lamp*1.70, lamp*1.00, lamp*0.40);
                }
            }
            int reach = (int)(9*size);
            for (int y = -reach; y <= reach; y++) for (int x = -reach; x <= reach; x++) {
                double dx = (tx + x - cx)/radius, dy = (ty + y - cy)/radius, d2 = dx*dx + dy*dy;
                if (d2 > 0.985) continue;
                double night = 1 - Smooth(-0.10, 0.05, dx*lx + dy*ly + Math.Sqrt(1 - d2)*lz);
                double glow = Math.Exp(-(x*x + y*y*1.8)/(size*size*9))*strength*night*0.20;
                c.Add((int)tx + x, (int)ty + y, glow, glow*0.52, glow*0.17);
            }
        }
    }

    static double[] craterX, craterY, craterZ, craterSize;
    static double MoonHeight(double x, double y, double z) {
        double h = Fbm(x*5, y*5, z*5, 5)*0.05;
        for (int i = 0; i < craterX.Length; i++) {
            double dx = x - craterX[i], dy = y - craterY[i], dz = z - craterZ[i], q = Math.Sqrt(dx*dx + dy*dy + dz*dz)/craterSize[i];
            if (q < 1.5) h += craterSize[i]*(q < 1 ? (q*q - 1)*0.24 + 0.10*Smooth(0.7, 1, q) : 0.10*(1 - Smooth(1, 1.5, q)));
        }
        return h;
    }
    static void Moon(Canvas c, double cx, double cy, double radius, double lx, double ly, double lz, double tr, double tg, double tb, int craters, int seed) {
        Random random = new Random(seed);
        craterX = new double[craters]; craterY = new double[craters]; craterZ = new double[craters]; craterSize = new double[craters];
        for (int i = 0; i < craters; i++) {
            double z = random.NextDouble(), a = random.NextDouble()*Math.PI*2, q = Math.Sqrt(1 - z*z);
            craterX[i] = Math.Cos(a)*q; craterY[i] = Math.Sin(a)*q; craterZ[i] = z; craterSize[i] = 0.04 + Math.Pow(random.NextDouble(), 3)*0.26;
        }
        double ll = Math.Sqrt(lx*lx + ly*ly + lz*lz); lx /= ll; ly /= ll; lz /= ll;
        for (int y = (int)(cy - radius - 2); y <= cy + radius + 2; y++) for (int x = (int)(cx - radius - 2); x <= cx + radius + 2; x++) {
            double dx = (x + 0.5 - cx)/radius, dy = (y + 0.5 - cy)/radius, d = Math.Sqrt(dx*dx + dy*dy), cover = Clamp(0.5 - (d - 1)*radius);
            if (cover <= 0) continue;
            if (d > 0.999) { dx *= 0.999/d; dy *= 0.999/d; d = 0.999; }
            double nz = Math.Sqrt(1 - d*d), e = 0.012, h = MoonHeight(dx, dy, nz);
            double gx = (MoonHeight(dx + e, dy, nz) - h)/e, gy = (MoonHeight(dx, dy + e, nz) - h)/e;
            double nx = dx - gx*0.9, ny = dy - gy*0.9, nl = Math.Sqrt(nx*nx + ny*ny + nz*nz);
            double light = Math.Max(0, (nx*lx + ny*ly + nz*lz)/nl)*Smooth(-0.05, 0.25, dx*lx + dy*ly + nz*lz);
            double stain = 0.62 + Fbm(dx*2.6 + seed, dy*2.6, nz*2.6, 5)*0.75, v = light*stain*0.92;
            c.Mix(x, y, v*tr + 0.008, v*tg + 0.011, v*tb + 0.020, cover);
        }
    }

    static void Star(Canvas c, int x, int y, double v, double warm) {
        double r = v*(0.80 + warm*0.30), g = v*0.88, b = v*(1.12 - warm*0.40);
        c.Add(x, y, r, g, b);
        if (v > 0.75) {
            c.Add(x - 1, y, r*0.30, g*0.30, b*0.36); c.Add(x + 1, y, r*0.30, g*0.30, b*0.36);
            c.Add(x, y - 1, r*0.30, g*0.30, b*0.36); c.Add(x, y + 1, r*0.30, g*0.30, b*0.36);
        }
    }

    public static void Space(string path) {
        int W = 960, H = 600; Canvas c = new Canvas(W, H); Random random = new Random(77);
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            // A band of dust that falls from the top to the right edge.
            double across = (x*0.50 - y*0.86 - 300)/150, band = Math.Exp(-across*across);
            double dust = Fbm(x/120.0, y/120.0, 4.2, 7), lanes = Fbm(x/60.0 + 9, y/60.0, 1.7, 6);
            double v = band*Smooth(0.32, 0.78, dust)*(0.35 + 0.65*Smooth(0.36, 0.60, lanes));
            double warm = Smooth(0.45, 0.68, Fbm(x/170.0 + 40, y/170.0, 8.8, 4));
            c.Add(x, y, 0.010 + v*Lerp(0.13, 0.36, warm), 0.014 + v*Lerp(0.17, 0.20, warm), 0.030 + v*Lerp(0.38, 0.25, warm));
            double chance = 0.0022 + band*0.020*Smooth(0.35, 0.65, dust);
            if (random.NextDouble() < chance) Star(c, x, y, 0.10 + Math.Pow(random.NextDouble(), 5)*0.95, random.NextDouble());
        }
        Moon(c, 902, 74, 52, 0.55, -0.55, 0.25, 0.86, 0.42, 0.24, 26, 5);
        double lx = 0.25, ly = -0.75, lz = -0.60;
        Planet(c, 150, 900, 760, lx, ly, lz, 1.9, 6.5, 2);
        Towns(c, 150, 900, 760, lx, ly, lz, 420, 1.15, 12);
        Save(c, path, 2, true);
    }

    static float[] Blur(float[] source, int w, int h, int r) {
        float[] a = (float[])source.Clone(), b = new float[w*h];
        for (int pass = 0; pass < 3; pass++) {
            for (int y = 0; y < h; y++) { float s = 0; for (int x = -r; x < w; x++) { if (x + r < w) s += a[y*w + x + r]; if (x - r - 1 >= 0) s -= a[y*w + x - r - 1]; if (x >= 0) b[y*w + x] = s/(2*r + 1); } }
            for (int x = 0; x < w; x++) { float s = 0; for (int y = -r; y < h; y++) { if (y + r < h) s += b[(y + r)*w + x]; if (y - r - 1 >= 0) s -= b[(y - r - 1)*w + x]; if (y >= 0) a[y*w + x] = s/(2*r + 1); } }
        }
        return a;
    }

    static float[] Mask(int w, int h, Action<Graphics> draw) {
        Bitmap bitmap = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(bitmap)) { g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality; draw(g); }
        BitmapData data = bitmap.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        byte[] bytes = new byte[w*h*4]; Marshal.Copy(data.Scan0, bytes, 0, bytes.Length); bitmap.UnlockBits(data); bitmap.Dispose();
        float[] mask = new float[w*h]; for (int i = 0; i < mask.Length; i++) mask[i] = bytes[i*4 + 3]/255f;
        return mask;
    }

    // Letters stretched to exact boxes, spread evenly from left to right.
    static GraphicsPath Word(FontFamily family, string word, float left, float right, float top, float bottom, float gap, float[] widths) {
        GraphicsPath all = new GraphicsPath(FillMode.Winding); float units = 0;
        foreach (float u in widths) units += u;
        float unit = (right - left - gap*(word.Length - 1))/units, x = left;
        for (int i = 0; i < word.Length; i++) {
            float width = unit*widths[i];
            if (word[i] == '^') {
                all.StartFigure();
                all.AddPolygon(new PointF[] { new PointF(x, bottom), new PointF(x + width/2 - 3, top - 8), new PointF(x + width/2 + 3, top - 8), new PointF(x + width, bottom), new PointF(x + width - 9, bottom), new PointF(x + width/2, top + 8), new PointF(x + 9, bottom) });
            } else {
                GraphicsPath letter = new GraphicsPath(FillMode.Winding);
                letter.AddString(word[i].ToString(), family, 0, 200, new PointF(0, 0), StringFormat.GenericTypographic);
                RectangleF box = letter.GetBounds();
                // An I is only a bar. Stretching it would make a block of it.
                float drawn = word[i] == 'I' ? Math.Min(width, 8) : width;
                Matrix m = new Matrix(); m.Translate(x + (width - drawn)/2, top); m.Scale(drawn/box.Width, (bottom - top)/box.Height); m.Translate(-box.X, -box.Y);
                letter.Transform(m); all.AddPath(letter, false);
            }
            x += width + gap;
        }
        return all;
    }

    public static void Logo(string path, string wordPath, string namePath, string fonts) {
        int S = 1200; double C = 600, inner = 508, outer = 552; Canvas c = new Canvas(S, S);
        PrivateFontCollection heavy = new PrivateFontCollection(), light = new PrivateFontCollection();
        heavy.AddFontFile(System.IO.Path.Combine(fonts, "Orbitron-Black.ttf")); light.AddFontFile(System.IO.Path.Combine(fonts, "Orbitron-Regular.ttf"));

        // The view through the ring.
        Canvas v = new Canvas(S, S); Random random = new Random(9);
        for (int i = 0; i < S*S; i++) { v.R[i] = 0.010f; v.G[i] = 0.016f; v.B[i] = 0.034f; }
        for (int i = 0; i < 420; i++) Star(v, random.Next(S), random.Next(420), 0.15 + Math.Pow(random.NextDouble(), 4)*0.9, random.NextDouble());
        double lx = 0.42, ly = -0.72, lz = -0.66;
        Planet(v, 600, 1345, 1080, lx, ly, lz, 2.4, 9, 6);
        Towns(v, 600, 1345, 1080, lx, ly, lz, 210, 2.0, 31);
        double sunX = 868, sunY = 1345 - Math.Sqrt(1080.0*1080 - 268*268);
        for (int y = 0; y < S; y++) for (int x = 0; x < S; x++) {
            double dx = x - sunX, dy = y - sunY, d = Math.Sqrt(dx*dx + dy*dy);
            double core = Math.Exp(-d/13), halo = Math.Exp(-d/70)*0.55, wide = Math.Exp(-d/210)*0.20;
            double streak = Math.Exp(-Math.Abs(dy)/2.6)*Math.Exp(-Math.Abs(dx)/130)*0.8;
            v.Add(x, y, core*1.6 + halo + wide + streak*0.8, core*1.45 + halo*0.60 + wide*0.45 + streak*0.8, core*1.35 + halo*0.42 + wide*0.38 + streak);
            // Darker towards the middle, where the letters are.
            int i = y*S + x; float shade = (float)(1 - 0.62*Smooth(385, 520, y)*(1 - Smooth(760, 880, y)));
            v.R[i] *= shade; v.G[i] *= shade; v.B[i] *= shade;
        }

        for (int y = 0; y < S; y++) for (int x = 0; x < S; x++) {
            double dx = x + 0.5 - C, dy = y + 0.5 - C, d = Math.Sqrt(dx*dx + dy*dy); int i = y*S + x;
            if (d < inner + 2) {
                double edge = 1 - 0.75*Smooth(inner - 46, inner, d);
                c.Mix(x, y, v.R[i]*edge, v.G[i]*edge, v.B[i]*edge, Clamp(inner + 1 - d));
            }
            if (d > inner - 1 && d < outer + 1) {
                double t = (d - inner)/(outer - inner), angle = Math.Atan2(dy, dx), cover = Clamp(d - inner + 1)*Clamp(outer + 1 - d);
                double facing = 0.5 + 0.5*Math.Cos(angle + 0.95), brushed = Noise(d*0.9, angle*7, 2)*0.05 + Fbm(dx/40, dy/40, 3, 4)*0.06;
                double body = 0.055 + 0.10*facing + brushed*(0.5 + facing);
                double r = body*0.55, g = body*0.92, b = body*1.45;
                double rimIn = Math.Exp(-Math.Pow((t - 0.10)/0.045, 2)), rimOut = Math.Exp(-Math.Pow((t - 0.93)/0.05, 2)), groove = Math.Exp(-Math.Pow((t - 0.66)/0.035, 2));
                r += rimIn*(0.30 + 0.45*facing) + rimOut*(0.12 + 0.30*facing); g += rimIn*(0.55 + 0.42*facing) + rimOut*(0.24 + 0.42*facing); b += rimIn*(0.78 + 0.35*facing) + rimOut*(0.40 + 0.50*facing);
                r *= 1 - groove*0.7; g *= 1 - groove*0.7; b *= 1 - groove*0.7;
                // Cuts at twelve, six and the four diagonals.
                double cut = 1;
                for (int k = 0; k < 6; k++) {
                    double a = Math.PI/2 + k*Math.PI/3, off = Math.Abs(dx*Math.Sin(a) - dy*Math.Cos(a)), along = dx*Math.Cos(a) + dy*Math.Sin(a);
                    if (along > 0) cut = Math.Min(cut, Smooth(k % 3 == 0 ? 3.5 : 1.2, k % 3 == 0 ? 5 : 2.6, off));
                }
                c.Mix(x, y, r*(0.08 + 0.92*cut), g*(0.08 + 0.92*cut), b*(0.08 + 0.92*cut), cover);
            }
        }

        float[] mass = Mask(S, S, delegate(Graphics g) { g.FillPath(Brushes.White, Word(heavy.Families[0], "MASS", 232, 968, 452, 584, 14, new float[] { 1.14f, 1.10f, 1f, 1f })); });
        float[] effect = Mask(S, S, delegate(Graphics g) { g.FillPath(Brushes.White, Word(heavy.Families[0], "EFFECT", 236, 964, 608, 662, 52, new float[] { 1f, 1f, 1f, 1f, 1f, 1f })); });
        float[] thin = Mask(S, S, delegate(Graphics g) { g.FillPath(Brushes.White, Word(light.Families[0], "ISOL^TION", 268, 932, 722, 770, 44, new float[] { 0.35f, 1f, 1f, 0.9f, 1.25f, 1f, 0.35f, 1f, 1f })); });

        // One fracture runs through the big word, and small chips along it.
        float[] metal = new float[S*S];
        for (int y = 440; y < 680; y++) for (int x = 200; x < 1000; x++) {
            int i = y*S + x; double m = mass[i] + effect[i];
            if (mass[i] > 0) {
                double crack = 548 - (x - 232)*0.085 + (Noise(x/13.0, 3, 1) - 0.5)*7, off = Math.Abs(y - crack);
                m *= Smooth(1.6, 3.2, off + (Noise(x/5.0, y/5.0, 6) - 0.5)*1.6);
            }
            metal[i] = (float)Math.Min(1, m);
        }
        float[] shadow = Blur(metal, S, S, 9), halo2 = Blur(metal, S, S, 22), soft = Blur(metal, S, S, 2), thinGlow = Blur(thin, S, S, 7);
        // The letters go onto the logo and, for the intro, each part onto its own picture.
        Canvas whole = c, wordOnly = new Canvas(S, S), nameOnly = new Canvas(S, S);
        for (int pass = 0; pass < 3; pass++) {
        c = pass == 0 ? whole : pass == 1 ? wordOnly : nameOnly;
        double word = pass == 2 ? 0 : 1, name = pass == 1 ? 0 : 1;
        for (int y = 1; y < S - 1; y++) for (int x = 1; x < S - 1; x++) {
            int i = y*S + x; double dx = x + 0.5 - C, dy = y + 0.5 - C; if (dx*dx + dy*dy > inner*inner) continue;
            if (pass == 0) c.Mix(x, y, 0.004, 0.008, 0.018, shadow[i]*0.85);
            c.Add(x, y, halo2[i]*0.03*name, halo2[i]*0.09*name, halo2[i]*0.19*name);
            if (metal[i] > 0 && name > 0) {
                double top = y < 596 ? 452 : 608, size = y < 596 ? 132 : 54, t = Clamp((y - top)/size);
                double bevel = (soft[Math.Min(S*S - 1, i + 2*S + 1)] - soft[Math.Max(0, i - 2*S - 1)])*0.85;
                double wear = Fbm(x/26.0, y/26.0, 5, 6), scratch = Smooth(0.70, 0.80, Noise(x/42.0 + y/9.0, y/2.2 - x/30.0, 8));
                double value = Lerp(0.96, 0.60, Smooth(0.05, 1, t)) + bevel*0.55 - Smooth(0.52, 0.72, wear)*0.13 - scratch*0.13;
                c.Mix(x, y, value*0.95, value*0.985, value*1.04, metal[i]);
            }
            c.Add(x, y, thinGlow[i]*0.10*word, thinGlow[i]*0.32*word, thinGlow[i]*0.60*word);
            c.Mix(x, y, 0.80, 0.92, 1.0, thin[i]*word);
            // The bright line between the words, and the spark below the open A.
            double lineX = (x - 600)/330.0, line = Math.Exp(-Math.Abs(y - 692)/1.5)*Clamp(1 - lineX*lineX) + Math.Exp(-Math.Abs(y - 692)/9.0)*0.28*Math.Pow(Clamp(1 - lineX*lineX), 3);
            line *= name;
            c.Add(x, y, line*0.55, line*0.85, line*1.15);
            double spark = Math.Sqrt((x - 600.0)*(x - 600.0) + (y - 778.0)*(y - 778.0)), beam = y > 778 ? Math.Exp(-Math.Abs(x - 600)/1.4)*Clamp(1 - (y - 778)/78.0) : 0;
            double flash = Math.Exp(-spark/4)*1.4 + Math.Exp(-spark/16)*0.45 + beam*0.8;
            flash *= word;
            c.Add(x, y, flash*0.45, flash*0.78, flash*1.15);
        }
        }
        c = whole; SaveLight(wordOnly, wordPath); SaveLight(nameOnly, namePath);
        // Light that spills out of the ring.
        for (int y = 0; y < S; y++) for (int x = 0; x < S; x++) {
            double dx = x + 0.5 - C, dy = y + 0.5 - C, d = Math.Sqrt(dx*dx + dy*dy); int i = y*S + x;
            if (d <= outer) continue;
            double facing = 0.5 + 0.5*Math.Cos(Math.Atan2(dy, dx) + 0.95), glow = Math.Exp(-(d - outer)/11)*(0.18 + 0.30*facing)*Smooth(600, 575, d);
            float a = c.A[i], g2 = (float)glow, total = a + g2*(1 - a); if (total <= 0) continue;
            c.R[i] = (c.R[i]*a + 0.20f*g2*(1 - a))/total; c.G[i] = (c.G[i]*a + 0.52f*g2*(1 - a))/total; c.B[i] = (c.B[i]*a + 1.0f*g2*(1 - a))/total; c.A[i] = total;
        }
        Save(c, path, 1, false);
    }

    public static void Ship(string path, string[] rows) {
        int w = 0; foreach (string row in rows) w = Math.Max(w, row.Length);
        Bitmap bitmap = new Bitmap(w*2, rows.Length*2, PixelFormat.Format32bppArgb);
        string keys = "kdmlhwbBt"; Color[] colors = { Color.FromArgb(255,14,16,22), Color.FromArgb(255,34,36,44), Color.FromArgb(255,66,64,68), Color.FromArgb(255,112,104,100), Color.FromArgb(255,176,162,146), Color.FromArgb(255,255,196,110), Color.FromArgb(255,74,140,255), Color.FromArgb(255,206,232,255), Color.FromArgb(120,60,120,255) };
        for (int y = 0; y < rows.Length*2; y++) for (int x = 0; x < w*2; x++) {
            string row = rows[y/2]; int k = x/2 < row.Length ? keys.IndexOf(row[x/2]) : -1; if (k >= 0) bitmap.SetPixel(x, y, colors[k]);
        }
        bitmap.Save(path, ImageFormat.Png); bitmap.Dispose();
    }

    static readonly int[] Bayer = { 0,8,2,10, 12,4,14,6, 3,11,1,9, 15,7,13,5 };
    static double Tone(double v) { v = Math.Max(0, v); return v < 0.7 ? v : 0.7 + 0.3*(1 - Math.Exp(-(v - 0.7)/0.3)); }
    // Light on black becomes light on nothing: the brightness turns into opacity.
    static void SaveLight(Canvas c, string path) {
        byte[] bytes = new byte[c.W*c.H*4];
        for (int i = 0; i < c.W*c.H; i++) {
            double r = Tone(c.R[i]), g = Tone(c.G[i]), b = Tone(c.B[i]), a = Math.Min(1, Math.Max(r, Math.Max(g, b)));
            if (a < 0.004) continue;
            bytes[i*4] = (byte)(Clamp(b/a)*255 + 0.5); bytes[i*4 + 1] = (byte)(Clamp(g/a)*255 + 0.5);
            bytes[i*4 + 2] = (byte)(Clamp(r/a)*255 + 0.5); bytes[i*4 + 3] = (byte)(a*255 + 0.5);
        }
        Bitmap bitmap = new Bitmap(c.W, c.H, PixelFormat.Format32bppArgb);
        BitmapData data = bitmap.LockBits(new Rectangle(0, 0, c.W, c.H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bytes, 0, data.Scan0, bytes.Length); bitmap.UnlockBits(data); bitmap.Save(path, ImageFormat.Png); bitmap.Dispose();
    }
    static void Save(Canvas c, string path, int scale, bool pixelArt) {
        int w = c.W*scale, h = c.H*scale; byte[] bytes = new byte[w*h*4];
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            int sx = x/scale, sy = y/scale, i = sy*c.W + sx, o = (y*w + x)*4; double threshold = (Bayer[(sy & 3)*4 + (sx & 3)] + 0.5)/16;
            double[] rgb = { Tone(c.B[i]), Tone(c.G[i]), Tone(c.R[i]) };
            for (int k = 0; k < 3; k++) bytes[o + k] = (byte)Math.Min(255, pixelArt ? Math.Floor(rgb[k]*48 + threshold)*255/48 : rgb[k]*255 + 0.5);
            bytes[o + 3] = pixelArt ? (byte)255 : (byte)(Clamp(c.A[i])*255 + 0.5);
        }
        Bitmap bitmap = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        BitmapData data = bitmap.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bytes, 0, data.Scan0, bytes.Length); bitmap.UnlockBits(data); bitmap.Save(path, ImageFormat.Png); bitmap.Dispose();
    }
}
'@

[Title]::Space((Join-Path $Out 'TitleSpace.png'))
[Title]::Logo((Join-Path $Out 'TitleLogo.png'), (Join-Path $Out 'TitleWord.png'), (Join-Path $Out 'TitleName.png'), $Fonts)
[Title]::Ship((Join-Path $Out 'TitleShip1.png'), @(
'......................khk',
'..............kkkkkkkklmkk',
'.......kkkkkkhhhhhlhhhhlmkkk',
'...kkkhhhhllllllllllllllmmkkkbb',
'khhhllllwlwlwllllmmmkmmmmmmmkkBBBbbttttt',
'..kkkddmmmmmmmmmdkkkkdmmmddkkkbbtt',
'......kkkkkdddddd...kkkddkk',
'.....................kkk'))
[Title]::Ship((Join-Path $Out 'TitleShip2.png'), @(
'....................khhk',
'....khhk.khhk.khhk..kllmk',
'.kkkhhhhkhhhhkhhhhkhhllmmkk',
'khhlllllklllllklllllllwlmmkkbbt',
'khlwlllmkmmmmmkmmmmmmmmmmmkkBBBbttt',
'kdddmmmmkmmmmmkmmmmmmmmmddkkBBbtt',
'.kkkddddkddddkkddddkdddddkk',
'....kddk.kddk.kddk..kddk'))
