// Map Preview, part 3: the pictures and the window. Double-click "Map Preview.exe".
// It only reads: the map, the .dm files and the .dmi files. All it writes is where its own window
// was, in %APPDATA%\ME5 Map Preview\view.txt.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace MapPreview
{
    // ==== Pictures

    public class Picture { public int W, H; public int[] Pixels; }

    public class Dmi
    {
        class State { public int First, Dirs = 1, Frames = 1; }
        readonly Dictionary<string, State> states = new Dictionary<string, State>();
        readonly Dictionary<int, Picture> cut = new Dictionary<int, Picture>();
        int[] all; int width, height, w, h;
        public DateTime Time; public long Size;

        public static Dmi Read(string path)
        {
            byte[] bytes;
            using (var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            {
                bytes = new byte[stream.Length];
                int got = 0, n;
                while (got < bytes.Length && (n = stream.Read(bytes, got, bytes.Length - got)) > 0) got += n;
            }
            var dmi = new Dmi();
            using (var image = new Bitmap(new MemoryStream(bytes)))
            using (var copy = new Bitmap(image.Width, image.Height, PixelFormat.Format32bppArgb))
            {
                dmi.width = image.Width; dmi.height = image.Height;
                var area = new Rectangle(0, 0, image.Width, image.Height);
                Bitmap source = image;
                if (image.PixelFormat != PixelFormat.Format32bppArgb)
                {
                    copy.SetResolution(image.HorizontalResolution, image.VerticalResolution);
                    using (var g = Graphics.FromImage(copy)) { g.CompositingMode = CompositingMode.SourceCopy; g.DrawImage(image, area, area, GraphicsUnit.Pixel); }
                    source = copy;
                }
                var data = source.LockBits(area, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                dmi.all = new int[area.Width * area.Height];
                Marshal.Copy(data.Scan0, dmi.all, 0, dmi.all.Length);
                source.UnlockBits(data);
            }
            dmi.w = dmi.h = Math.Min(32, dmi.width);
            State state = null; int next = 0;
            foreach (string raw in Description(bytes).Split('\n'))
            {
                string line = raw.Trim();
                int eq = line.IndexOf('=');
                if (eq < 0) continue;
                string key = line.Substring(0, eq).Trim(), value = line.Substring(eq + 1).Trim();
                if (key == "width") dmi.w = int.Parse(value);
                else if (key == "height") dmi.h = int.Parse(value);
                else if (key == "state")
                {
                    if (state != null) next += state.Dirs * state.Frames;
                    state = new State { First = next };
                    string name = value.Trim('"').Replace("\\\"", "\"").Replace("\\\\", "\\");
                    if (!dmi.states.ContainsKey(name)) dmi.states[name] = state;
                }
                else if (key == "dirs") state.Dirs = int.Parse(value);
                else if (key == "frames") state.Frames = int.Parse(value);
            }
            if (dmi.states.Count == 0) { dmi.w = dmi.width; dmi.h = dmi.height; dmi.states[""] = new State(); }
            return dmi;
        }

        static string Description(byte[] png)
        {
            for (int at = 8; at + 12 <= png.Length;)
            {
                int length = png[at] << 24 | png[at + 1] << 16 | png[at + 2] << 8 | png[at + 3];
                string kind = Encoding.ASCII.GetString(png, at + 4, 4);
                int from = at + 8;
                if (kind == "zTXt" || kind == "tEXt")
                {
                    int zero = Array.IndexOf(png, (byte)0, from);
                    if (kind == "tEXt") return Encoding.UTF8.GetString(png, zero + 1, from + length - zero - 1);
                    using (var packed = new DeflateStream(new MemoryStream(png, zero + 4, from + length - zero - 4), CompressionMode.Decompress))
                    using (var reader = new StreamReader(packed, Encoding.UTF8)) return reader.ReadToEnd();
                }
                if (kind == "IDAT") break;
                at = from + length + 4;
            }
            return "";
        }

        static int DirIndex(int dir, int dirs)
        {
            if (dirs == 1) return 0;
            if (dirs == 8) switch (dir) { case 6: return 4; case 10: return 5; case 5: return 6; case 9: return 7; }
            if ((dir & 4) != 0) return 2;
            if ((dir & 8) != 0) return 3;
            return dir == 1 ? 1 : 0;
        }

        public bool Has(string name) { return states.ContainsKey(name); }

        public Picture Get(string name, int dir)
        {
            State state;
            if (!states.TryGetValue(name, out state) && !states.TryGetValue("", out state)) return null;
            int index = state.First + DirIndex(dir, state.Dirs);
            lock (cut)
            {
                Picture picture;
                if (cut.TryGetValue(index, out picture)) return picture;
                int columns = Math.Max(1, width / w), x = index % columns * w, y = index / columns * h;
                if (y + h > height) return null;
                picture = new Picture { W = w, H = h, Pixels = new int[w * h] };
                for (int row = 0; row < h; row++) Array.Copy(all, (y + row) * width + x, picture.Pixels, row * w, w);
                return cut[index] = picture;
            }
        }
    }

    public struct Item
    {
        public Picture Pic; public int X, Y; // The upper left corner, y goes down.
        public double Plane, Layer; public int Order, Color; public bool Adds;
    }

    // ==== One finished state of the map

    public class Scene
    {
        public const int ChunkSize = 1024, Margin = 2;
        public string MapName; public int MapW, MapH, Tile, Z, Depth;
        public DateTime Saved;
        public List<string> Problems = new List<string>();
        public Dictionary<Point, List<Item>> Chunks = new Dictionary<Point, List<Item>>();
        public Dictionary<Point, long> Hashes = new Dictionary<Point, long>();
        // Including the free space around the map.
        public int Width { get { return (MapW + 2 * Margin) * Tile; } }
        public int Height { get { return (MapH + 2 * Margin) * Tile; } }

        public Bitmap Draw(Point chunk, int shrink)
        {
            var pixels = new int[ChunkSize * ChunkSize];
            List<Item> items;
            if (Chunks.TryGetValue(chunk, out items)) foreach (Item item in items) Blend(pixels, item, chunk.X * ChunkSize, chunk.Y * ChunkSize);
            int size = ChunkSize;
            for (; shrink > 1; shrink /= 2)
            {
                int half = size / 2; var small = new int[half * half];
                for (int y = 0; y < half; y++)
                    for (int x = 0; x < half; x++)
                    {
                        int at = y * 2 * size + x * 2, a = pixels[at], b = pixels[at + 1], c = pixels[at + size], d = pixels[at + size + 1], sum = 0;
                        for (int s = 0; s < 32; s += 8) sum |= (((a >> s & 255) + (b >> s & 255) + (c >> s & 255) + (d >> s & 255) + 2) >> 2) << s;
                        small[y * half + x] = sum;
                    }
                pixels = small; size = half;
            }
            var bitmap = new Bitmap(size, size, PixelFormat.Format32bppPArgb);
            var data = bitmap.LockBits(new Rectangle(0, 0, size, size), ImageLockMode.WriteOnly, PixelFormat.Format32bppPArgb);
            Marshal.Copy(pixels, 0, data.Scan0, pixels.Length);
            bitmap.UnlockBits(data);
            return bitmap;
        }

        static void Blend(int[] target, Item item, int left, int top)
        {
            Picture p = item.Pic;
            int x0 = Math.Max(0, item.X - left), x1 = Math.Min(ChunkSize, item.X - left + p.W), y0 = Math.Max(0, item.Y - top), y1 = Math.Min(ChunkSize, item.Y - top + p.H);
            int ca = item.Color >> 24 & 255, cr = item.Color >> 16 & 255, cg = item.Color >> 8 & 255, cb = item.Color & 255;
            for (int y = y0; y < y1; y++)
            {
                int from = (y + top - item.Y) * p.W + left - item.X, to = y * ChunkSize;
                for (int x = x0; x < x1; x++)
                {
                    int s = p.Pixels[from + x], a = s >> 24 & 255;
                    if (a == 0) continue;
                    int r = s >> 16 & 255, g = s >> 8 & 255, b = s & 255;
                    if (item.Color != -1) { a = a * ca / 255; r = r * cr / 255; g = g * cg / 255; b = b * cb / 255; }
                    if (a == 255 && !item.Adds) { target[to + x] = -16777216 | r << 16 | g << 8 | b; continue; }
                    int d = target[to + x], rest = item.Adds ? 255 : 255 - a;
                    int da = d >> 24 & 255, dr = d >> 16 & 255, dg = d >> 8 & 255, db = d & 255;
                    da = Math.Min(255, a + (da * rest + 127) / 255);
                    dr = Math.Min(da, (r * a + dr * rest + 127) / 255); dg = Math.Min(da, (g * a + dg * rest + 127) / 255); db = Math.Min(da, (b * a + db * rest + 127) / 255);
                    target[to + x] = da << 24 | dr << 16 | dg << 8 | db;
                }
            }
        }
    }

    // ==== From files to a scene. Only used by one thread at a time.

    public class Builder
    {
        public readonly string Folder, Dme;
        Program program;
        readonly Dictionary<string, Dmi> pictures = new Dictionary<string, Dmi>(StringComparer.OrdinalIgnoreCase);
        // Every file that the last picture depended on, and what it looked like.
        public Dictionary<string, string> Used = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        Dictionary<string, string> codeStamps = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

        public Builder(string folder)
        {
            Folder = folder;
            Dme = Directory.GetFiles(folder, "*.dme").OrderByDescending(File.GetLastWriteTimeUtc).FirstOrDefault();
            if (Dme == null) throw new DmError("There is no .dme file in " + folder);
        }

        public static string Stamp(string path)
        {
            var info = new FileInfo(path);
            return info.Exists ? info.LastWriteTimeUtc.Ticks + ":" + info.Length : "-";
        }

        public World Run(string map)
        {
            if (program == null || codeStamps.Any(p => Stamp(p.Key) != p.Value))
            {
                var before = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
                foreach (string file in Directory.GetFiles(Folder, "*.dm*")) before[file] = Stamp(file);
                var read = Program.Read(Dme);
                codeStamps = read.Files.ToDictionary(f => f, f => before.ContainsKey(f) ? before[f] : Stamp(f), StringComparer.OrdinalIgnoreCase);
                program = read;
            }
            var used = new Dictionary<string, string>(codeStamps, StringComparer.OrdinalIgnoreCase);
            used[map] = Stamp(map);
            Used = used;
            var world = new World(program);
            foreach (string note in program.Notes) world.Problem(note);
            world.Load(Dmm.Read(Lexer.ReadShared(map), program.Lexer));
            return world;
        }

        Dmi PictureFile(string name, World world)
        {
            string path = Path.Combine(Folder, name.Replace('/', '\\'));
            string stamp = Stamp(path);
            Used[path] = stamp;
            Dmi dmi;
            if (pictures.TryGetValue(path + stamp, out dmi)) return dmi;
            foreach (string old in pictures.Keys.Where(k => k.StartsWith(path, StringComparison.OrdinalIgnoreCase)).ToList()) pictures.Remove(old);
            try { dmi = Dmi.Read(path); }
            catch (Exception) { world.Problem(name + " cannot be read"); dmi = null; }
            return pictures[path + stamp] = dmi;
        }

        int order;
        string shown;
        World current; Scene scene; List<Item> items;

        public Scene Build(string map, int z)
        {
            World world = Run(map);
            current = world;
            scene = new Scene { MapName = Path.GetFileName(map), MapW = world.MaxX, MapH = world.MaxY, Tile = world.IconSize, Depth = world.MaxZ, Z = Math.Min(Math.Max(1, z), world.MaxZ), Saved = File.GetLastWriteTime(map) };
            items = new List<Item>(); order = 0;
            for (int kind = 0; kind < 3; kind++)
                for (int y = world.MaxY; y >= 1; y--)
                    for (int x = 1; x <= world.MaxX; x++)
                    {
                        DObj turf = world.TurfAt(x, y, scene.Z);
                        if (kind == 0) { if (turf.Area != null) Show(turf.Area, turf); Show(turf, turf); }
                        else if (turf.Inside != null)
                            foreach (DObj thing in turf.Inside) if (thing.Type.IsA(world.Mob) == (kind == 2)) Show(thing, turf);
                    }
            items.Sort((a, b) => a.Plane != b.Plane ? a.Plane.CompareTo(b.Plane) : a.Layer != b.Layer ? a.Layer.CompareTo(b.Layer) : a.Order.CompareTo(b.Order));
            foreach (Item item in items)
            {
                int size = Scene.ChunkSize;
                long mark = ((((long)item.X * 31 + item.Y) * 1000003 + System.Runtime.CompilerServices.RuntimeHelpers.GetHashCode(item.Pic)) * 1000003 + item.Color) * 3 + (item.Adds ? 1 : 0);
                for (int cy = Math.Max(0, item.Y) / size; cy * size < Math.Min(scene.Height, item.Y + item.Pic.H); cy++)
                    for (int cx = Math.Max(0, item.X) / size; cx * size < Math.Min(scene.Width, item.X + item.Pic.W); cx++)
                    {
                        var at = new Point(cx, cy);
                        List<Item> list; long hash;
                        if (!scene.Chunks.TryGetValue(at, out list)) scene.Chunks[at] = list = new List<Item>();
                        list.Add(item);
                        scene.Hashes.TryGetValue(at, out hash);
                        scene.Hashes[at] = unchecked(hash * 16777619 + mark + 1);
                    }
            }
            scene.Problems = world.Problems;
            return scene;
        }

        void Show(DObj thing, DObj turf)
        {
            shown = thing.Type.Path + " at " + turf.X + ", " + turf.Y;
            Look look = World.LookOf(thing, null);
            // Not visible in the game, but good to know: half as strong.
            double alpha = look.Invisible > 0 ? 0.5 : 1;
            Show(look, (turf.X - 1) * scene.Tile, (turf.Y - 1) * scene.Tile, look.Plane, look.Layer, null, 0, -1, alpha, 0);
        }

        void Show(Look look, double x, double y, double plane, double layer, object icon, int ownerDir, int tint, double alpha, int depth)
        {
            if (depth > 12) return;
            alpha *= look.Alpha / 255;
            if (alpha <= 0) return;
            x += look.X; y += look.Y;
            tint = Mix(tint, look.Color);
            object own = look.Icon ?? icon;
            // A picture on top turns with its owner, unless it was given another direction than south.
            int dir = ownerDir != 0 && (look.Dir == 2 || look.Dir == 0) ? ownerDir : look.Dir;
            if (look.Under != null) foreach (object part in look.Under) Part((Look)part, x, y, plane, layer, own, dir, tint, alpha, depth);
            var res = own as Res;
            if (res != null)
            {
                Dmi dmi = PictureFile(res.Name, current);
                if (dmi != null)
                {
                    if (!dmi.Has(look.State) && !dmi.Has("")) current.Problem(shown + ": " + res.Name + " has no picture \"" + look.State + "\"");
                    Picture pic = dmi.Get(look.State, dir);
                    if (pic != null)
                    {
                        int a = (int)Math.Round((tint >> 24 & 255) * alpha);
                        items.Add(new Item
                        {
                            Pic = pic, X = (int)Math.Round(x) + Scene.Margin * scene.Tile, Y = (scene.MapH + Scene.Margin) * scene.Tile - (int)Math.Round(y) - pic.H,
                            Plane = plane, Layer = layer, Order = order++, Color = a << 24 | tint & 0xFFFFFF, Adds = look.Blend == 2
                        });
                    }
                }
            }
            if (look.Over != null) foreach (object part in look.Over) Part((Look)part, x, y, plane, layer, own, dir, tint, alpha, depth);
            if (look.Vis != null)
                foreach (object part in look.Vis)
                {
                    var thing = part as DObj;
                    if (thing != null && !thing.Deleted) Part(World.LookOf(thing, null), x, y, plane, layer, null, 0, tint, alpha, depth);
                }
        }

        void Part(Look part, double x, double y, double plane, double layer, object icon, int ownerDir, int tint, double alpha, int depth)
        {
            // Planes near FLOAT_PLANE and layers below 0 count from the owner.
            double p = part.Plane < -16000 ? plane + (part.Plane - World.FloatPlane) : part.Plane, l = part.Layer < 0 ? layer : part.Layer;
            if (((int)part.Flags & 2) != 0) tint = -1 & (tint | 0xFFFFFF);
            Show(part, x, y, p, l, icon, ownerDir, tint, ((int)part.Flags & 4) != 0 ? 1 : alpha, depth + 1);
        }

        static int Mix(int tint, object color)
        {
            var s = color as string;
            if (string.IsNullOrEmpty(s)) return tint;
            int r, g, b, a = 255;
            if (s[0] == '#')
            {
                string h = s.Substring(1);
                if (h.Length == 3 || h.Length == 4) h = string.Concat(h.Select(c => new string(c, 2)));
                int n;
                if (h.Length < 6 || !int.TryParse(h.Substring(0, 6), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out n)) return tint;
                r = n >> 16 & 255; g = n >> 8 & 255; b = n & 255;
                if (h.Length == 8) int.TryParse(h.Substring(6), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out a);
            }
            else { Color c = Color.FromName(s); if (!c.IsKnownColor) return tint; r = c.R; g = c.G; b = c.B; }
            return (tint >> 24 & 255) * a / 255 << 24 | (tint >> 16 & 255) * r / 255 << 16 | (tint >> 8 & 255) * g / 255 << 8 | (tint & 255) * b / 255;
        }
    }

    // ==== The window

    public class Window : Form
    {
        class Ready { public Bitmap Bitmap; public int Shrink; public long Hash; }

        static readonly double[] zooms = { 1 / 16.0, 1 / 12.0, 1 / 8.0, 1 / 6.0, 1 / 4.0, 1 / 3.0, 1 / 2.0, 2 / 3.0, 3 / 4.0, 1, 1.5, 2, 3, 4, 6 };
        readonly Builder builder;
        readonly string settings;
        readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer { Interval = 200 };
        readonly Dictionary<Point, Ready> ready = new Dictionary<Point, Ready>();
        readonly HashSet<Point> drawing = new HashSet<Point>();
        Scene scene;
        string chosen, lastSeen = "", built = "", message;
        int level = 1; bool building; int failures;
        double zoom = 0;
        // The point of the map in the middle of the window, in pixels from its lower left corner.
        double midX, midY;
        Point? grabbed;
        public Action<string> Note = t => { };

        public Window(Builder builder, string settings)
        {
            this.builder = builder; this.settings = settings;
            Text = "Map Preview";
            BackColor = Color.FromArgb(10, 12, 16);
            DoubleBuffered = true;
            MinimumSize = new Size(320, 240);
            KeyPreview = true;
            Restore();
            timer.Tick += (s, e) => Look();
            timer.Start();
            ContextMenuStrip = new ContextMenuStrip();
            ContextMenuStrip.Opening += (s, e) => { FillMenu(); e.Cancel = false; };
        }

        // ---- Following the files

        string MapFile()
        {
            var maps = Directory.GetFiles(builder.Folder, "*.dmm");
            if (chosen != null) { string own = maps.FirstOrDefault(m => Path.GetFileName(m) == chosen); if (own != null) return own; }
            // The one that was saved last.
            return maps.OrderByDescending(File.GetLastWriteTimeUtc).FirstOrDefault();
        }

        void Look()
        {
            if (building) return;
            try
            {
                string map = MapFile();
                if (map == null) { Say("There is no map in " + builder.Folder); return; }
                var b = new StringBuilder(map).Append('|').Append(level).Append('|').Append(Builder.Stamp(map));
                foreach (string file in builder.Used.Keys.ToList()) if (file != map) b.Append('|').Append(Builder.Stamp(file));
                string seen = b.ToString();
                // Wait until nobody writes any more.
                if (seen != lastSeen) { lastSeen = seen; return; }
                if (seen == built) return;
                building = true;
                ThreadStart work = () => BuildNow(map, seen);
                new Thread(work, 64 * 1024 * 1024) { IsBackground = true }.Start();
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }

        void BuildNow(string map, string seen)
        {
            Scene made = null; string error = null;
            var watch = Stopwatch.StartNew();
            try { made = builder.Build(map, level); }
            catch (Exception e) { error = e.Message; }
            try
            {
                BeginInvoke((Action)(() =>
                {
                    building = false;
                    if (made == null)
                    {
                        // Perhaps only half written: try again, and keep the last picture meanwhile.
                        if (++failures >= 5) { failures = 0; built = seen; Say(error); }
                        return;
                    }
                    failures = 0;
                    Note("built " + made.MapName + " in " + watch.ElapsedMilliseconds + " ms");
                    bool isFirst = scene == null || scene.MapName != made.MapName;
                    scene = made;
                    // The files that this picture used are only known now.
                    lastSeen = ""; built = "";
                    var b = new StringBuilder(map).Append('|').Append(level).Append('|').Append(builder.Used.ContainsKey(map) ? builder.Used[map] : "");
                    foreach (var pair in builder.Used) if (pair.Key != map) b.Append('|').Append(pair.Value);
                    built = b.ToString();
                    Text = Path.GetFileNameWithoutExtension(made.MapName) + ", saved " + made.Saved.ToString("HH:mm") + " - Map Preview";
                    message = made.Problems.Count == 0 ? null : made.Problems[0] + (made.Problems.Count > 1 ? "  (and " + (made.Problems.Count - 1) + " more, right-click)" : "");
                    if (zoom == 0 || isFirst && !restored) Fit();
                    restored = false;
                    Invalidate();
                }));
            }
            catch (InvalidOperationException) { }
        }

        void Say(string text) { if (message != text) { message = text; Invalidate(); } }

        // ---- The view

        void Fit()
        {
            if (scene == null) return;
            double w = scene.MapW * scene.Tile, h = scene.MapH * scene.Tile;
            double best = Math.Min(ClientSize.Width / w, ClientSize.Height / h);
            zoom = zooms.Where(z => z <= best).DefaultIfEmpty(zooms[0]).Last();
            midX = w / 2; midY = h / 2;
            Invalidate();
        }

        PointF MapAt(Point p) { return new PointF((float)(midX + (p.X - ClientSize.Width / 2) / zoom), (float)(midY - (p.Y - ClientSize.Height / 2) / zoom)); }

        void KeepInside()
        {
            if (scene == null) return;
            midX = Math.Max(0, Math.Min(scene.MapW * scene.Tile, midX)); midY = Math.Max(0, Math.Min(scene.MapH * scene.Tile, midY));
        }

        void ZoomTo(double value, Point around)
        {
            if (scene == null) return;
            PointF spot = MapAt(around);
            zoom = value;
            midX = spot.X - (around.X - ClientSize.Width / 2) / zoom; midY = spot.Y + (around.Y - ClientSize.Height / 2) / zoom;
            KeepInside();
            Invalidate();
        }

        protected override void OnMouseWheel(MouseEventArgs e)
        {
            int at = Array.FindIndex(zooms, z => z >= zoom - 0.0001);
            if (at < 0) at = zooms.Length - 1;
            ZoomTo(zooms[Math.Max(0, Math.Min(zooms.Length - 1, at + Math.Sign(e.Delta)))], e.Location);
        }
        protected override void OnMouseDown(MouseEventArgs e) { if (e.Button != MouseButtons.Right) { grabbed = e.Location; Cursor = Cursors.SizeAll; } }
        protected override void OnMouseUp(MouseEventArgs e) { if (e.Button != MouseButtons.Right) { grabbed = null; Cursor = Cursors.Default; } }
        protected override void OnMouseMove(MouseEventArgs e)
        {
            if (grabbed == null || scene == null) return;
            midX -= (e.X - grabbed.Value.X) / zoom; midY += (e.Y - grabbed.Value.Y) / zoom;
            grabbed = e.Location;
            KeepInside();
            Invalidate();
        }
        protected override void OnKeyDown(KeyEventArgs e)
        {
            double step = 128 / Math.Max(zoom, 0.05);
            if (e.KeyCode == Keys.Home) Fit();
            else if (e.KeyCode == Keys.Left) midX -= step;
            else if (e.KeyCode == Keys.Right) midX += step;
            else if (e.KeyCode == Keys.Up) midY += step;
            else if (e.KeyCode == Keys.Down) midY -= step;
            else return;
            KeepInside();
            Invalidate();
        }
        protected override void OnResize(EventArgs e) { base.OnResize(e); Invalidate(); }

        void FillMenu()
        {
            var menu = ContextMenuStrip.Items;
            menu.Clear();
            menu.Add("Show the whole map", null, (s, e) => Fit());
            menu.Add("Actual size", null, (s, e) => ZoomTo(1, new Point(ClientSize.Width / 2, ClientSize.Height / 2)));
            var maps = Directory.GetFiles(builder.Folder, "*.dmm").Select(Path.GetFileName).OrderBy(m => m).ToList();
            if (maps.Count > 1)
            {
                menu.Add(new ToolStripSeparator());
                menu.Add(new ToolStripMenuItem("The map that was saved last", null, (s, e) => { chosen = null; restored = false; }) { Checked = chosen == null });
                foreach (string map in maps) { string own = map; menu.Add(new ToolStripMenuItem(own, null, (s, e) => { chosen = own; restored = false; }) { Checked = chosen == own }); }
            }
            if (scene != null && scene.Depth > 1)
            {
                menu.Add(new ToolStripSeparator());
                for (int z = 1; z <= scene.Depth; z++) { int own = z; menu.Add(new ToolStripMenuItem("Level " + z, null, (s, e) => level = own) { Checked = level == z }); }
            }
            if (scene != null && scene.Problems.Count > 0)
            {
                menu.Add(new ToolStripSeparator());
                menu.Add("Copy the list of problems", null, (s, e) => Clipboard.SetText(string.Join("\r\n", scene.Problems)));
            }
        }

        // ---- Drawing

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            if (scene != null && zoom > 0) PaintMap(g);
            if (message != null)
            {
                var size = TextRenderer.MeasureText(message, Font);
                var bar = new Rectangle(0, ClientSize.Height - size.Height - 8, ClientSize.Width, size.Height + 8);
                using (var brush = new SolidBrush(Color.FromArgb(220, 20, 22, 28))) g.FillRectangle(brush, bar);
                TextRenderer.DrawText(g, message, Font, new Rectangle(8, bar.Y + 4, bar.Width - 16, size.Height), Color.FromArgb(255, 170, 80), TextFormatFlags.Left | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix);
            }
        }

        void PaintMap(Graphics g)
        {
            int shrink = 1;
            while (shrink < 8 && zoom * shrink * 2 <= 1.0001) shrink *= 2;
            double left = ClientSize.Width / 2 - (midX + Scene.Margin * scene.Tile) * zoom, top = ClientSize.Height / 2 - ((scene.MapH + Scene.Margin) * scene.Tile - midY) * zoom;
            g.InterpolationMode = zoom * shrink == Math.Floor(zoom * shrink) ? InterpolationMode.NearestNeighbor : InterpolationMode.HighQualityBilinear;
            g.PixelOffsetMode = PixelOffsetMode.Half;
            g.CompositingQuality = CompositingQuality.HighSpeed;
            int size = Scene.ChunkSize;
            var seen = new HashSet<Point>();
            using (var edges = new ImageAttributes())
            {
                edges.SetWrapMode(WrapMode.TileFlipXY);
                for (int cy = 0; cy * size < scene.Height; cy++)
                    for (int cx = 0; cx * size < scene.Width; cx++)
                    {
                        int x0 = (int)Math.Round(left + cx * size * zoom), x1 = (int)Math.Round(left + (cx + 1) * size * zoom), y0 = (int)Math.Round(top + cy * size * zoom), y1 = (int)Math.Round(top + (cy + 1) * size * zoom);
                        if (x1 <= 0 || y1 <= 0 || x0 >= ClientSize.Width || y0 >= ClientSize.Height) continue;
                        var at = new Point(cx, cy);
                        seen.Add(at);
                        long hash; scene.Hashes.TryGetValue(at, out hash);
                        Ready have; ready.TryGetValue(at, out have);
                        // The old picture stays until the new one is done.
                        if (have != null) g.DrawImage(have.Bitmap, new Rectangle(x0, y0, x1 - x0, y1 - y0), 0, 0, have.Bitmap.Width, have.Bitmap.Height, GraphicsUnit.Pixel, edges);
                        if ((have == null || have.Hash != hash || have.Shrink != shrink) && drawing.Add(at)) DrawLater(scene, at, shrink, hash);
                    }
            }
            foreach (Point at in ready.Keys.Where(k => !seen.Contains(k)).ToList()) { ready[at].Bitmap.Dispose(); ready.Remove(at); }
        }

        void DrawLater(Scene from, Point at, int shrink, long hash)
        {
            ThreadPool.QueueUserWorkItem(s =>
            {
                Bitmap made = from.Draw(at, shrink);
                try
                {
                    BeginInvoke((Action)(() =>
                    {
                        drawing.Remove(at);
                        Ready old;
                        if (ready.TryGetValue(at, out old)) old.Bitmap.Dispose();
                        ready[at] = new Ready { Bitmap = made, Shrink = shrink, Hash = hash };
                        Invalidate();
                    }));
                }
                catch (InvalidOperationException) { made.Dispose(); }
            });
        }

        // For tests: whether everything that is visible is up to date.
        public bool IsSettled { get { return scene != null && !building && drawing.Count == 0; } }
        public string ViewText { get { return string.Format(CultureInfo.InvariantCulture, "{0} {1} {2}", zoom, midX, midY); } }
        public void SetView(double z, double x, double y) { zoom = z; midX = x; midY = y; Invalidate(); }
        public string Message { get { return message; } }

        // ---- Where the window was

        bool restored;

        void Restore()
        {
            StartPosition = FormStartPosition.Manual;
            Screen screen = Screen.AllScreens.FirstOrDefault(s => !s.Equals(DreamMakerScreen())) ?? Screen.PrimaryScreen;
            Bounds = Rectangle.Inflate(screen.WorkingArea, -screen.WorkingArea.Width / 8, -screen.WorkingArea.Height / 8);
            bool isLarge = true;
            try
            {
                var lines = File.ReadAllLines(settings);
                var n = lines[0].Split(' ').Select(s => int.Parse(s, CultureInfo.InvariantCulture)).ToArray();
                var bounds = new Rectangle(n[0], n[1], n[2], n[3]);
                if (Screen.AllScreens.Any(s => { var part = Rectangle.Intersect(s.WorkingArea, bounds); return part.Width > 100 && part.Height > 100; })) { Bounds = bounds; isLarge = n[4] == 1; }
                var view = lines[1].Split(' ').Select(s => double.Parse(s, CultureInfo.InvariantCulture)).ToArray();
                zoom = view[0]; midX = view[1]; midY = view[2];
                if (lines.Length > 2 && lines[2] != "") chosen = lines[2];
                restored = zoom > 0;
            }
            catch (Exception) { }
            if (isLarge) WindowState = FormWindowState.Maximized;
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            base.OnFormClosing(e);
            try
            {
                Rectangle b = WindowState == FormWindowState.Normal ? Bounds : RestoreBounds;
                Directory.CreateDirectory(Path.GetDirectoryName(settings));
                File.WriteAllLines(settings, new[] { string.Join(" ", new[] { b.X, b.Y, b.Width, b.Height, WindowState == FormWindowState.Maximized ? 1 : 0 }), ViewText, chosen ?? "" });
            }
            catch (Exception) { }
        }

        static Screen DreamMakerScreen()
        {
            foreach (Process p in Process.GetProcessesByName("dreammaker"))
                if (p.MainWindowHandle != IntPtr.Zero) return Screen.FromHandle(p.MainWindowHandle);
            return Screen.PrimaryScreen;
        }
    }

    // ==== The start

    static class Start
    {
        [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr window);
        [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr window, int how);
        [DllImport("user32.dll")] static extern bool IsIconic(IntPtr window);

        [STAThread]
        static int Main(string[] args)
        {
            SetProcessDPIAware();
            string folder = AppDomain.CurrentDomain.BaseDirectory, map = null, picture = null, dump = null, test = null;
            for (int i = 0; i + 1 < args.Length; i += 2)
                switch (args[i])
                {
                    case "-folder": folder = args[i + 1]; break;
                    case "-map": map = args[i + 1]; break;
                    // For tests, without a window.
                    case "-picture": picture = args[i + 1]; break;
                    case "-list": dump = args[i + 1]; break;
                    case "-test": test = args[i + 1]; break;
                }
            if (picture != null || dump != null)
            {
                int result = 1;
                var thread = new Thread(() => result = WithoutWindow(folder, map, picture, dump), 64 * 1024 * 1024);
                thread.Start(); thread.Join();
                return result;
            }
            bool isFirst;
            using (var mutex = new Mutex(true, "ME5 Map Preview" + (test == null ? "" : " test"), out isFirst))
            {
                if (!isFirst)
                {
                    foreach (Process p in Process.GetProcessesByName(Process.GetCurrentProcess().ProcessName))
                        if (p.MainWindowHandle != IntPtr.Zero) { if (IsIconic(p.MainWindowHandle)) ShowWindow(p.MainWindowHandle, 9); SetForegroundWindow(p.MainWindowHandle); }
                    return 0;
                }
                Application.EnableVisualStyles();
                try
                {
                    string settings = Path.Combine(test ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "ME5 Map Preview"), "view.txt");
                    var window = new Window(new Builder(folder), settings);
                    if (test != null) Tests.Watch(window, test);
                    Application.Run(window);
                }
                catch (DmError e) { MessageBox.Show(e.Message, "Map Preview"); return 1; }
            }
            return 0;
        }

        static int WithoutWindow(string folder, string map, string picture, string dump)
        {
            var watch = Stopwatch.StartNew();
            var builder = new Builder(folder);
            map = Path.Combine(folder, map);
            if (dump != null)
            {
                World world = builder.Run(map);
                File.WriteAllText(dump, Tests.List(world));
                File.WriteAllLines(dump + ".problems", world.Problems);
            }
            if (picture != null)
            {
                Scene scene = builder.Build(map, 1);
                long first = watch.ElapsedMilliseconds;
                watch.Restart();
                builder.Build(map, 1);
                long again = watch.ElapsedMilliseconds;
                using (var all = new Bitmap(scene.Width, scene.Height))
                {
                    using (var g = Graphics.FromImage(all))
                    {
                        g.Clear(Color.FromArgb(10, 12, 16));
                        foreach (Point at in scene.Chunks.Keys) using (Bitmap chunk = scene.Draw(at, 1)) g.DrawImageUnscaled(chunk, at.X * Scene.ChunkSize, at.Y * Scene.ChunkSize);
                    }
                    all.Save(picture, ImageFormat.Png);
                }
                File.WriteAllLines(picture + ".txt", new[] { "first " + first + " ms, again " + again + " ms" }.Concat(scene.Problems));
            }
            return 0;
        }
    }

    static class Tests
    {
        // One line for each thing on the map, in the same words as the test copy of the game writes them.
        public static string List(World w)
        {
            var b = new StringBuilder();
            foreach (DObj turf in w.Turfs)
            {
                One(b, turf, turf);
                if (turf.Inside != null) foreach (DObj thing in turf.Inside) One(b, thing, turf);
            }
            return b.ToString();
        }

        static void One(StringBuilder b, DObj thing, DObj turf)
        {
            Look look = World.LookOf(thing, null);
            b.Append(turf.X + "," + turf.Y + " " + thing.Type.Path + " " + Words(look));
            if (look.Over != null) foreach (Look part in look.Over) b.Append(" + " + Words(part));
            if (look.Vis != null) foreach (DObj part in look.Vis) b.Append(" & " + Words(World.LookOf(part, null)));
            b.Append("\n");
        }

        static string Words(Look l)
        {
            Func<object, string> t = World.ToText;
            return string.Join("|", new[] { t(l.Icon), l.State, t((double)l.Dir), t(l.Layer), t(l.Plane), t(l.X), t(l.Y), t(l.Color).ToLowerInvariant(), t(l.Alpha) });
        }

        // Runs inside a window on a hidden desktop: writes down what happens, and takes its picture on request.
        public static void Watch(Window window, string folder)
        {
            string log = Path.Combine(folder, "log.txt");
            window.Note = text => File.AppendAllText(log, DateTime.Now.ToString("HH:mm:ss.fff ") + text + " view " + window.ViewText + " message " + window.Message + "\r\n");
            // A hidden desktop paints nothing by itself, so each picture is taken twice.
            int again = 0;
            var timer = new System.Windows.Forms.Timer { Interval = 100 };
            timer.Tick += (s, e) =>
            {
                string order = Path.Combine(folder, "order.txt");
                if (!File.Exists(order) || !window.IsSettled) return;
                string[] words;
                try { words = File.ReadAllText(order).Trim().Split(' '); if (!words[0].EndsWith(".png") || again++ % 3 == 2) File.Delete(order); }
                catch (IOException) { return; }
                if (words[0] == "view") window.SetView(double.Parse(words[1], CultureInfo.InvariantCulture), double.Parse(words[2], CultureInfo.InvariantCulture), double.Parse(words[3], CultureInfo.InvariantCulture));
                else if (words[0] == "close") { window.Close(); return; }
                else using (var shot = new Bitmap(window.Width, window.Height))
                {
                    window.DrawToBitmap(shot, new Rectangle(0, 0, shot.Width, shot.Height));
                    shot.Save(Path.Combine(folder, words[0]), ImageFormat.Png);
                }
                window.Note("did " + string.Join(" ", words));
            };
            timer.Start();
        }
    }
}
