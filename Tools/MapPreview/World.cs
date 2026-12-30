// Map Preview, part 2: runs the code of the pieces on the map for the first second of a game.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;

namespace MapPreview
{
    public static class Prelude
    {
        // What BYOND itself brings along, as far as pictures on a map need it.
        public const string Text = @"
#define NORTH 1
#define SOUTH 2
#define EAST 4
#define WEST 8
#define NORTHEAST 5
#define NORTHWEST 9
#define SOUTHEAST 6
#define SOUTHWEST 10
#define UP 16
#define DOWN 32
#define TRUE 1
#define FALSE 0
#define AREA_LAYER 1
#define TURF_LAYER 2
#define OBJ_LAYER 3
#define MOB_LAYER 4
#define FLY_LAYER 5
#define FLOAT_LAYER -1
#define FLOAT_PLANE -32767
#define BACKGROUND_LAYER 20000
#define EFFECTS_LAYER 5000
#define TOPDOWN_LAYER 10000
#define BLEND_DEFAULT 0
#define BLEND_OVERLAY 1
#define BLEND_ADD 2
#define BLEND_SUBTRACT 3
#define BLEND_MULTIPLY 4
#define BLEND_INSET_OVERLAY 5
#define LONG_GLIDE 1
#define RESET_COLOR 2
#define RESET_ALPHA 4
#define RESET_TRANSFORM 8
#define NO_CLIENT_COLOR 16
#define KEEP_TOGETHER 32
#define KEEP_APART 64
#define PLANE_MASTER 128
#define TILE_BOUND 256
#define PIXEL_SCALE 512
#define PASS_MOUSE 1024
#define TILE_MOVER 2048
#define NEUTER ""neuter""
#define MALE ""male""
#define FEMALE ""female""
#define PLURAL ""plural""
#define TILE_MOVEMENT_MODE 1
#define LEGACY_MOVEMENT_MODE 0
#define PIXEL_MOVEMENT_MODE 2
#define MOUSE_INACTIVE_POINTER 0
#define MOUSE_ACTIVE_POINTER 1
#define MOUSE_DRAG_POINTER 2
#define MOUSE_DROP_POINTER 3
#define MOUSE_ARROW_POINTER 4
#define MOUSE_CROSSHAIRS_POINTER 5
#define MOUSE_HAND_POINTER 6
#define VIS_INHERIT_ICON 1
#define VIS_INHERIT_ICON_STATE 2
#define VIS_INHERIT_DIR 4
#define VIS_INHERIT_LAYER 8
#define VIS_INHERIT_PLANE 16
#define VIS_INHERIT_ID 32
#define VIS_UNDERLAY 64
#define VIS_HIDE 128
#define LINEAR_EASING 0
#define SINE_EASING 1
#define CIRCULAR_EASING 2
#define CUBIC_EASING 3
#define BOUNCE_EASING 4
#define ELASTIC_EASING 5
#define BACK_EASING 6
#define QUAD_EASING 7
#define JUMP_EASING 256
#define EASE_IN 64
#define EASE_OUT 128
#define ANIMATION_END_NOW 1
#define ANIMATION_LINEAR_TRANSFORM 2
#define ANIMATION_PARALLEL 4
#define ANIMATION_RELATIVE 256
#define SOUND_MUTE 1
#define SOUND_PAUSED 2
#define SOUND_STREAM 4
#define SOUND_UPDATE 16
#define SEE_INFRA 64
#define SEE_SELF 32
#define SEE_MOBS 4
#define SEE_OBJS 8
#define SEE_TURFS 16
#define SEE_PIXELS 256
#define SEE_THRU 512
#define SEE_BLACKNESS 1024
#define BLIND 1
#define ICON_ADD 0
#define ICON_SUBTRACT 1
#define ICON_MULTIPLY 2
#define ICON_OVERLAY 3
#define ICON_AND 4
#define ICON_OR 5
#define DM_VERSION 516
#define DM_BUILD 1694
/datum
    var/tag
/atom
    var/name
    var/desc
    var/icon
    var/icon_state = """"
    var/dir = 2
    var/layer = 1
    var/plane = 0
    var/pixel_x = 0
    var/pixel_y = 0
    var/pixel_w = 0
    var/pixel_z = 0
    var/color
    var/alpha = 255
    var/transform
    var/blend_mode = 0
    var/appearance_flags = 0
    var/density = 0
    var/opacity = 0
    var/invisibility = 0
    var/luminosity = 0
    var/infra_luminosity = 0
    var/mouse_opacity = 1
    var/mouse_over_pointer = 0
    var/mouse_drag_pointer = 0
    var/mouse_drop_pointer = 1
    var/mouse_drop_zone = 0
    var/list/filters
    var/list/verbs
    var/render_source
    var/render_target
    var/vis_flags = 0
    var/maptext
    var/maptext_width = 32
    var/maptext_height = 32
    var/maptext_x = 0
    var/maptext_y = 0
    var/gender = ""neuter""
    var/suffix
    var/text
/atom/movable
    var/animate_movement = 1
    var/bound_x = 0
    var/bound_y = 0
    var/bound_width = 32
    var/bound_height = 32
    var/step_x = 0
    var/step_y = 0
    var/step_size = 32
    var/glide_size = 0
    var/screen_loc
/area
    layer = 1
/turf
    layer = 2
/obj
    layer = 3
/mob
    layer = 4
    var/client/client
    var/key
    var/ckey
    var/sight = 0
    var/see_invisible = 0
    var/see_in_dark = 2
/image
    var/name
    var/desc
    var/icon
    var/icon_state = """"
    var/dir = 2
    var/layer = -1
    var/plane = -32767
    var/pixel_x = 0
    var/pixel_y = 0
    var/pixel_w = 0
    var/pixel_z = 0
    var/color
    var/alpha = 255
    var/transform
    var/blend_mode = 0
    var/appearance_flags = 0
    var/invisibility = 0
    var/opacity = 0
    var/density = 0
    var/mouse_opacity = 1
    var/list/filters
    var/render_source
    var/render_target
    var/vis_flags = 0
    var/maptext
    var/maptext_width = 32
    var/maptext_height = 32
    var/maptext_x = 0
    var/maptext_y = 0
    var/override = 0
/mutable_appearance
    parent_type = /image
/icon
    var/icon
    var/icon_state
/matrix
/sound
/regex
/exception
    var/name
    var/file
    var/line
/savefile
/database
/world
    var/name
    var/maxx = 0
    var/maxy = 0
    var/maxz = 0
    var/icon_size = 32
    var/time = 0
    var/fps = 10
    var/tick_lag = 1
    var/movement_mode = 0
    var/turf = /turf
    var/area = /area
    var/mob = /mob
    var/view = 5
    var/hub
    var/hub_password
    var/version
    var/status
    var/visibility = 0
    var/loop_checks = 1
    var/map_format = 0
    var/sleep_offline = 0
    var/list/params = list()
    var/log
    var/port = 0
    var/address
    var/url
    var/cpu = 0
    var/realtime = 0
    var/timeofday = 0
    var/internet_address
    var/system_type = ""MS_WINDOWS""
    var/byond_version = 516
    var/byond_build = 1694
/client
";
    }

    // ==== Things

    public class DList
    {
        public List<object> Items = new List<object>();
        public Dictionary<object, object> Values;
        // The pictures on top of something: every new one becomes a copy of how it looks right now.
        public DObj LooksOf;

        object Copied(object o) { return LooksOf == null ? o : World.LookOf(o, LooksOf); }
        public void Add(object o)
        {
            var list = o as DList;
            if (list == null) { if (LooksOf == null || o != null) Items.Add(Copied(o)); return; }
            foreach (object item in list.Items.ToArray())
            {
                Add1(item);
                object value;
                if (list.Values != null && item != null && list.Values.TryGetValue(item, out value)) Set(item, value);
            }
        }
        void Add1(object o) { if (LooksOf == null || o != null) Items.Add(Copied(o)); }
        public void Remove(object o)
        {
            var list = o as DList;
            if (list == null) { Remove1(o); return; }
            foreach (object item in list.Items.ToArray()) Remove1(item);
        }
        bool Remove1(object o)
        {
            object look = Copied(o);
            for (int i = Items.Count - 1; i >= 0; i--)
                if (World.Same(Items[i], look)) { Items.RemoveAt(i); return true; }
            return false;
        }
        public object Get(object key)
        {
            if (key is double)
            {
                int i = (int)(double)key;
                if (i < 1 || i > Items.Count) throw new DmError("list index out of bounds");
                return Items[i - 1];
            }
            object value;
            return key != null && Values != null && Values.TryGetValue(key, out value) ? value : null;
        }
        public void Set(object key, object value)
        {
            if (key is double)
            {
                int i = (int)(double)key;
                if (i < 1 || i > Items.Count) throw new DmError("list index out of bounds");
                Items[i - 1] = Copied(value);
                return;
            }
            if (key == null) throw new DmError("null as a list index");
            if (Values == null) Values = new Dictionary<object, object>();
            if (!Values.ContainsKey(key) && !Items.Any(x => World.Same(x, key))) Items.Add(key);
            Values[key] = value;
        }
        public DList Copy(int from = 1, int to = 0)
        {
            var copy = new DList();
            if (to <= 0) to = Items.Count + 1 + to;
            for (int i = Math.Max(1, from); i < to && i <= Items.Count; i++) copy.Items.Add(Items[i - 1]);
            if (Values != null) copy.Values = new Dictionary<object, object>(Values);
            return copy;
        }
        public int Find(object o)
        {
            for (int i = 0; i < Items.Count; i++) if (World.Same(Items[i], o)) return i + 1;
            return 0;
        }
    }

    // How something looks at one moment.
    public class Look
    {
        public object Icon, Color, Transform;
        public string State = "";
        public int Dir = 2;
        public double Layer = -1, Plane = World.FloatPlane, X, Y, Alpha = 255, Invisible, Blend, Flags;
        public object Name;
        public List<object> Over, Under;
        public List<object> Vis;

        static bool SameLists(List<object> a, List<object> b)
        {
            int n = a == null ? 0 : a.Count, m = b == null ? 0 : b.Count;
            if (n != m) return false;
            for (int i = 0; i < n; i++) if (!World.Same(a[i], b[i])) return false;
            return true;
        }
        public override bool Equals(object other)
        {
            var o = other as Look;
            return o != null && World.Same(Icon, o.Icon) && World.Same(Color, o.Color) && State == o.State && Dir == o.Dir && Layer == o.Layer && Plane == o.Plane && X == o.X && Y == o.Y
                && Alpha == o.Alpha && Blend == o.Blend && SameLists(Over, o.Over) && SameLists(Under, o.Under);
        }
        public override int GetHashCode() { return State.GetHashCode() ^ Dir ^ X.GetHashCode(); }
    }

    public class DObj
    {
        public TypeDef Type;
        public Dictionary<string, object> Own = new Dictionary<string, object>();
        public DObj Loc;
        public List<DObj> Inside;
        public DList Over, Under, Vis;
        public int X, Y, Z;
        public bool Deleted, IsArea;
        public int Rolls;
        public DObj Area;
        public bool IsAtom { get { return Type.IsA(World.Current.Atom); } }
        public override string ToString() { return Type.Path; }
    }

    // ==== Expressions

    public class Local { public object Value; public string Type = ""; public bool IsStatic; }

    public class Frame
    {
        public DObj Src;
        public ProcDef Proc;
        public object Result;
        public List<object> Given;
        public Dictionary<string, Local> Locals = new Dictionary<string, Local>();
        public Frame(DObj src, ProcDef proc) { Src = src; Proc = proc; }
        public Frame Copy()
        {
            var copy = new Frame(Src, Proc) { Result = Result, Given = Given };
            foreach (var pair in Locals) copy.Locals[pair.Key] = pair.Value.IsStatic ? pair.Value : new Local { Value = pair.Value.Value, Type = pair.Value.Type };
            return copy;
        }
    }

    public abstract class Expr
    {
        public abstract object Eval(Frame f);
        public virtual void Set(Frame f, object value) { throw new DmError("this cannot be set"); }
        // The type that a variable was declared with.
        public virtual string Declared(Frame f) { return ""; }
        public virtual bool IsFixed { get { return false; } }
    }

    public class Arg { public Expr Key, Value; }

    public class ConstE : Expr
    {
        public readonly object Value;
        public ConstE(object value) { Value = value; }
        public override object Eval(Frame f) { return Value; }
        public override bool IsFixed { get { return true; } }
    }

    public class TextE : Expr
    {
        public List<Expr> Parts;
        public override object Eval(Frame f)
        {
            var b = new StringBuilder();
            foreach (Expr part in Parts) b.Append(World.ToText(part.Eval(f)));
            return b.ToString();
        }
    }

    public class NameE : Expr
    {
        public string Name;
        public override object Eval(Frame f)
        {
            Local local;
            if (f.Locals.TryGetValue(Name, out local)) return local.Value;
            switch (Name)
            {
                case ".": return f.Result;
                case "src": return f.Src;
                case "usr": return null;
                case "world": return World.Current.WorldObj;
                case "args": var list = new DList(); if (f.Given != null) list.Items.AddRange(f.Given); return list;
                case "global": return World.Current.GlobalObj;
            }
            object value;
            if (f.Src != null && World.Current.TryGet(f.Src, Name, out value)) return value;
            if (World.Current != null && World.Current.TryGet(World.Current.GlobalObj, Name, out value)) return value;
            throw new DmError("the variable " + Name + " is not known");
        }
        public override void Set(Frame f, object value)
        {
            Local local;
            if (f.Locals.TryGetValue(Name, out local)) { local.Value = value; return; }
            if (Name == ".") { f.Result = value; return; }
            if (f.Src != null && World.Current.TrySet(f.Src, Name, value)) return;
            if (World.Current.TrySet(World.Current.GlobalObj, Name, value)) return;
            throw new DmError("the variable " + Name + " is not known");
        }
        public override string Declared(Frame f)
        {
            Local local;
            if (f.Locals.TryGetValue(Name, out local)) return local.Type;
            VarDecl decl;
            if (Name == "src") return f.Src != null ? f.Src.Type.Path : "";
            if (f.Src != null && f.Src.Type.AllVars.TryGetValue(Name, out decl)) return decl.Type;
            if (World.Current.Program.Global.AllVars.TryGetValue(Name, out decl)) return decl.Type;
            return "";
        }
    }

    public class MemberE : Expr
    {
        public Expr Of; public string Name; public bool Safe;
        public override object Eval(Frame f)
        {
            object o = Of.Eval(f);
            if (o == null && Safe) return null;
            return World.Current.Get(o, Name);
        }
        public override void Set(Frame f, object value)
        {
            object o = Of.Eval(f);
            if (o == null && Safe) return;
            if (!(o is DObj) || !World.Current.TrySet((DObj)o, Name, value))
            {
                if (o is DList && Name == "len")
                {
                    var items = ((DList)o).Items; int n = (int)World.Num(value);
                    while (items.Count > n) items.RemoveAt(items.Count - 1);
                    while (items.Count < n) items.Add(null);
                    return;
                }
                throw new DmError("cannot set " + World.ToText(o) + "." + Name);
            }
        }
        public override string Declared(Frame f)
        {
            var o = Of.Eval(f) as DObj;
            VarDecl decl;
            return o != null && o.Type.AllVars.TryGetValue(Name, out decl) ? decl.Type : "";
        }
    }

    public class IndexE : Expr
    {
        public Expr Of, At;
        public override object Eval(Frame f)
        {
            object o = Of.Eval(f), at = At.Eval(f);
            if (o is DList) return ((DList)o).Get(at);
            throw new DmError("[ ] on something that is no list");
        }
        public override void Set(Frame f, object value)
        {
            var list = Of.Eval(f) as DList;
            if (list == null) throw new DmError("[ ] on something that is no list");
            list.Set(At.Eval(f), value);
        }
    }

    public class ListE : Expr
    {
        public List<Arg> Args;
        public override object Eval(Frame f)
        {
            var list = new DList();
            foreach (Arg arg in Args)
            {
                if (arg.Key == null) { list.Items.Add(arg.Value.Eval(f)); continue; }
                object key = arg.Key is NameE && !f.Locals.ContainsKey(((NameE)arg.Key).Name) ? ((NameE)arg.Key).Name : arg.Key.Eval(f);
                if (key is double) { list.Items.Add(key); continue; }
                list.Set(key, arg.Value.Eval(f));
            }
            return list;
        }
    }

    public class UnaryE : Expr
    {
        public Expr Of; public string Op;
        public override object Eval(Frame f)
        {
            object v = Of.Eval(f);
            if (Op == "!") return World.Truthy(v) ? 0.0 : 1.0;
            if (Op == "-") return -World.Num(v);
            return (double)(~(int)World.Num(v) & 0xFFFFFF);
        }
        public override bool IsFixed { get { return Of.IsFixed; } }
    }

    public class LogicE : Expr
    {
        public Expr Left, Right; public bool IsAnd;
        public override object Eval(Frame f)
        {
            object v = Left.Eval(f);
            return World.Truthy(v) == IsAnd ? Right.Eval(f) : v;
        }
        public override bool IsFixed { get { return Left.IsFixed && Right.IsFixed; } }
    }

    public class TernaryE : Expr
    {
        public Expr If, Yes, No;
        public override object Eval(Frame f) { return World.Truthy(If.Eval(f)) ? Yes.Eval(f) : No.Eval(f); }
        public override bool IsFixed { get { return If.IsFixed && Yes.IsFixed && No.IsFixed; } }
    }

    public class BinaryE : Expr
    {
        public Expr Left, Right; public string Op;
        public override object Eval(Frame f) { return Do(Op, Left.Eval(f), Right.Eval(f)); }
        public override bool IsFixed { get { return Op != "<<" && Left.IsFixed && Right.IsFixed; } }

        static object R(double d) { return (double)(float)d; }
        static object B(bool b) { return b ? 1.0 : 0.0; }

        public static object Do(string op, object a, object b)
        {
            switch (op)
            {
                case "==": return B(World.Same(a, b));
                case "!=": case "<>": return B(!World.Same(a, b));
                case "~=": case "~!":
                {
                    bool same = World.Same(a, b);
                    if (a is DList && b is DList) same = ((DList)a).Items.Count == ((DList)b).Items.Count && ((DList)a).Items.Zip(((DList)b).Items, World.Same).All(x => x);
                    return B(same == (op == "~="));
                }
                case "+":
                    if (a is DList) { var list = ((DList)a).Copy(); list.Add(b); return list; }
                    if (a is string && (b is string || b == null)) return (string)a + (string)b;
                    if (a == null) return b;
                    if (b is string) throw new DmError("a number and a text cannot be added");
                    return R(World.Num(a) + World.Num(b));
                case "-":
                    if (a is DList) { var list = ((DList)a).Copy(); list.Remove(b); return list; }
                    return R(World.Num(a) - World.Num(b));
                case "*": return R(World.Num(a) * World.Num(b));
                case "/": if (World.Num(b) == 0) throw new DmError("division by zero"); return R(World.Num(a) / World.Num(b));
                case "%": if ((long)World.Num(b) == 0) throw new DmError("division by zero"); return (double)((long)World.Num(a) % (long)World.Num(b));
                case "%%": { double n = World.Num(b); return R(World.Num(a) - n * Math.Floor(World.Num(a) / n)); }
                case "**": return R(Math.Pow(World.Num(a), World.Num(b)));
                case "<": return B(Compare(a, b) < 0);
                case "<=": return B(Compare(a, b) <= 0);
                case ">": return B(Compare(a, b) > 0);
                case ">=": return B(Compare(a, b) >= 0);
                case "&":
                    if (a is DList) { var list = new DList(); foreach (object o in ((DList)a).Items) if (World.Contains(b, o)) list.Items.Add(o); return list; }
                    return (double)((int)World.Num(a) & (int)World.Num(b));
                case "|":
                    if (a is DList) { var list = ((DList)a).Copy(); foreach (object o in b is DList ? ((DList)b).Items.ToArray() : new[] { b }) if (list.Find(o) == 0) list.Items.Add(o); return list; }
                    return (double)((int)World.Num(a) | (int)World.Num(b));
                case "^": return (double)((int)World.Num(a) ^ (int)World.Num(b));
                // Text or sounds for a player, or a file.
                case "<<": return a is double && b is double ? (object)(double)(((int)(double)a << (int)(double)b) & 0xFFFFFF) : null;
                case ">>": return a is double && b is double ? (object)(double)((int)(double)a >> (int)(double)b) : null;
            }
            throw new DmError(op + " is not known here");
        }

        static int Compare(object a, object b)
        {
            if (a is string && b is string) return string.CompareOrdinal((string)a, (string)b);
            return World.Num(a).CompareTo(World.Num(b));
        }
    }

    public class AssignE : Expr
    {
        public Expr Left, Right; public string Op;
        public override object Eval(Frame f)
        {
            if (Op == "") { object v = Right.Eval(f); Left.Set(f, v); return v; }
            object old = Left.Eval(f);
            if (Op == "&&" || Op == "||")
            {
                if (World.Truthy(old) != (Op == "&&")) return old;
                object v = Right.Eval(f); Left.Set(f, v); return v;
            }
            object right = Right.Eval(f);
            var list = old as DList;
            if (list != null)
            {
                if (Op == "+") { list.Add(right); return list; }
                if (Op == "-") { list.Remove(right); return list; }
                if (Op == "|") { foreach (object o in right is DList ? ((DList)right).Items.ToArray() : new[] { right }) if (list.Find(o) == 0) list.Add(o); return list; }
                if (Op == "&") { list.Items.RemoveAll(o => !World.Contains(right, o)); return list; }
            }
            object made = BinaryE.Do(Op, old, right);
            if (Op == "<<" && !(old is double)) return null;
            Left.Set(f, made);
            return made;
        }
    }

    public class StepE : Expr
    {
        public Expr Of; public int By; public bool First;
        public override object Eval(Frame f)
        {
            double old = World.Num(Of.Eval(f));
            Of.Set(f, old + By);
            return First ? old + By : old;
        }
    }

    public class InE : Expr
    {
        public Expr Item, List;
        public override object Eval(Frame f) { return World.Contains(List.Eval(f), Item.Eval(f)) ? 1.0 : 0.0; }
    }

    public class LocateE : Expr
    {
        public List<Arg> Args; public Expr In; public string Hint;
        public override object Eval(Frame f)
        {
            var w = World.Current;
            var given = Args.Select(a => a.Value.Eval(f)).ToList();
            if (given.Count >= 3) return w.TurfAt((int)World.Num(given[0]), (int)World.Num(given[1]), (int)World.Num(given[2]));
            object what = given.Count > 0 ? given[0] : Hint != null ? (Hint == "" ? null : PathVal.Of(Hint)) : null;
            object place = In == null ? w.WorldObj : In.Eval(f);
            foreach (object o in w.Each(place))
                if (what is PathVal ? w.IsType(o, ((PathVal)what).Path) : what is DObj ? o == what : false) return o;
            return null;
        }
    }

    public class NewE : Expr
    {
        public Expr What, HintFrom; public string Hint, Place; public List<Arg> Args;
        public override object Eval(Frame f)
        {
            object what = What != null ? What.Eval(f) : PathVal.Of(Hint ?? (HintFrom != null ? HintFrom.Declared(f) : ""));
            if (what is string) what = PathVal.Of((string)what);
            if (!(what is PathVal)) throw new DmError("new without a type");
            Dictionary<string, object> named;
            var given = World.Given(Args, f, out named);
            return World.Current.Make(((PathVal)what).Path, given, named);
        }
    }

    public class SuperE : Expr
    {
        public List<Arg> Args;
        public override object Eval(Frame f)
        {
            Dictionary<string, object> named = null;
            List<object> given = Args.Count > 0 ? World.Given(Args, f, out named) : null;
            if (given == null)
            {
                given = new List<object>();
                foreach (Param p in f.Proc.Params) given.Add(f.Locals[p.Name].Value);
                if (f.Given != null) for (int i = given.Count; i < f.Given.Count; i++) given.Add(f.Given[i]);
            }
            ProcDef super = f.Proc.Super;
            if (super != null) return World.Current.Call(super, f.Src, given, named);
            return World.Current.BuiltIn(f.Src, f.Proc.Name, given);
        }
    }

    public class CallE : Expr
    {
        public Expr On; public string Name, Place; public List<Arg> Args; public bool Safe;
        public override object Eval(Frame f)
        {
            var w = World.Current;
            Dictionary<string, object> named;
            if (On != null)
            {
                object o = On.Eval(f);
                if (o == null) { if (Safe) return null; throw new DmError(Name + "() of nothing"); }
                var target = o as DObj;
                if (target == w.GlobalObj) return w.CallGlobal(this, f);
                var given = World.Given(Args, f, out named);
                if (target != null)
                {
                    ProcDef proc = target.Type.FindProc(Name);
                    if (proc != null) return w.Call(proc, target, given, named);
                    return w.BuiltIn(target, Name, given);
                }
                if (o is DList) return World.OnList((DList)o, Name, given);
                throw new DmError(Name + "() of " + World.ToText(o));
            }
            if (f.Src != null)
            {
                ProcDef proc = f.Src.Type.FindProc(Name);
                if (proc != null) { var given = World.Given(Args, f, out named); return w.Call(proc, f.Src, given, named); }
            }
            return w.CallGlobal(this, f);
        }
    }

    // ==== Statements

    public enum Flow { Normal, Break, Continue, Return }

    public abstract class Stmt
    {
        public string Place;
        public abstract Flow Run(Frame f);
    }

    public class BlockS : Stmt
    {
        public List<Stmt> All = new List<Stmt>();
        public override Flow Run(Frame f)
        {
            foreach (Stmt s in All)
            {
                World.Current.Step(s.Place);
                Flow flow = s.Run(f);
                if (flow != Flow.Normal) return flow;
            }
            return Flow.Normal;
        }
    }

    public class ExprS : Stmt { public Expr Value; public override Flow Run(Frame f) { Value.Eval(f); return Flow.Normal; } }
    public class FlowS : Stmt { public Flow What; public override Flow Run(Frame f) { return What; } }
    public class ThrowS : Stmt { public override Flow Run(Frame f) { throw new DmError("throw"); } }
    public class ReturnS : Stmt
    {
        public Expr Value;
        public override Flow Run(Frame f) { if (Value != null) f.Result = Value.Eval(f); return Flow.Return; }
    }
    public class DelS : Stmt
    {
        public Expr What;
        public override Flow Run(Frame f) { World.Current.Delete(What.Eval(f)); return Flow.Normal; }
    }

    public class VarS : Stmt
    {
        public List<VarDecl> All = new List<VarDecl>();
        public override Flow Run(Frame f)
        {
            foreach (VarDecl decl in All)
            {
                if (decl.IsStatic)
                {
                    Local shared;
                    if (!World.Current.Statics.TryGetValue(decl, out shared))
                    {
                        World.Current.Statics[decl] = shared = new Local { Type = decl.Type, IsStatic = true };
                        if (decl.Init != null) shared.Value = decl.Init.Eval(f);
                    }
                    f.Locals[decl.Name] = shared;
                    continue;
                }
                object value = decl.Init != null ? decl.Init.Eval(f) : null;
                f.Locals[decl.Name] = new Local { Type = decl.Type, Value = value };
            }
            return Flow.Normal;
        }
    }

    public class IfS : Stmt
    {
        public Expr If; public Stmt Yes, No;
        public override Flow Run(Frame f)
        {
            if (World.Truthy(If.Eval(f))) return Yes.Run(f);
            return No != null ? No.Run(f) : Flow.Normal;
        }
    }

    public class WhileS : Stmt
    {
        public Expr If; public Stmt Do, After; public bool AtLeastOnce;
        public override Flow Run(Frame f)
        {
            bool first = AtLeastOnce;
            while (first || World.Truthy(If.Eval(f)))
            {
                first = false;
                World.Current.Step(Place);
                Flow flow = Do.Run(f);
                if (flow == Flow.Break) break;
                if (flow == Flow.Return) return flow;
                if (After != null) After.Run(f);
            }
            return Flow.Normal;
        }
    }

    public class ForS : Stmt
    {
        public string Name, Type = ""; public bool IsNew; public Expr In, To, Step; public Stmt Do;
        public override Flow Run(Frame f)
        {
            Expr target = new NameE { Name = Name };
            string type = Type;
            if (!IsNew) type = target.Declared(f);
            IEnumerable<object> all;
            if (To != null) all = Range(World.Num(In.Eval(f)), World.Num(To.Eval(f)), Step == null ? 1 : World.Num(Step.Eval(f)));
            else all = World.Current.Each(In == null ? World.Current.WorldObj : In.Eval(f));
            if (IsNew) f.Locals[Name] = new Local { Type = type };
            bool filters = To == null && type != "" && type != "/list";
            foreach (object o in all)
            {
                if (filters && !World.Current.IsType(o, type)) continue;
                World.Current.Step(Place);
                target.Set(f, o);
                Flow flow = Do.Run(f);
                if (flow == Flow.Break) break;
                if (flow == Flow.Return) return flow;
            }
            return Flow.Normal;
        }
        static IEnumerable<object> Range(double from, double to, double step)
        {
            if (step == 0) yield break;
            for (double i = from; step > 0 ? i <= to : i >= to; i += step) yield return i;
        }
    }

    public class SwitchS : Stmt
    {
        public class Case { public List<Tuple<Expr, Expr>> Values = new List<Tuple<Expr, Expr>>(); public Stmt Do; }
        public Expr On; public List<Case> Cases = new List<Case>(); public Stmt Else;
        public override Flow Run(Frame f)
        {
            object on = On.Eval(f);
            foreach (Case one in Cases)
                foreach (var value in one.Values)
                {
                    object low = value.Item1.Eval(f);
                    if (value.Item2 == null ? World.Same(on, low) : on is double && (double)on >= World.Num(low) && (double)on <= World.Num(value.Item2.Eval(f))) return one.Do.Run(f);
                }
            return Else != null ? Else.Run(f) : Flow.Normal;
        }
    }

    public class SpawnS : Stmt
    {
        public Expr Delay; public Stmt Do;
        public override Flow Run(Frame f)
        {
            double delay = Delay == null ? 0 : World.Num(Delay.Eval(f));
            Frame copy = f.Copy();
            World.Current.Later(delay, () => Do.Run(copy));
            return Flow.Normal;
        }
    }

    public class TryS : Stmt
    {
        public Stmt Do, Catch; public string Name;
        public override Flow Run(Frame f)
        {
            try { return Do.Run(f); }
            catch (DmError)
            {
                if (Name != null) f.Locals[Name] = new Local();
                return Catch != null ? Catch.Run(f) : Flow.Normal;
            }
        }
    }

    // ==== The map while it is being built

    public class World
    {
        public const double FloatPlane = -32767;
        // Tenths of a second. Pieces that come later than this belong to the running game, not to its start.
        const double End = 10;
        [ThreadStatic] public static World Current;

        public readonly Program Program;
        public readonly TypeDef Atom, Movable, Turf, Obj, Mob, AreaType, Image;
        public DObj WorldObj, GlobalObj;
        public readonly Dictionary<VarDecl, Local> Statics = new Dictionary<VarDecl, Local>();
        public readonly List<string> Problems = new List<string>();
        readonly HashSet<string> told = new HashSet<string>();
        public int MaxX, MaxY, MaxZ;
        public DObj[] Turfs = new DObj[0];
        double time;
        long steps, limit;
        int depth, sequence;
        string place;
        readonly SortedDictionary<Tuple<double, int>, Action> waiting = new SortedDictionary<Tuple<double, int>, Action>();
        DObj animated;

        public World(Program program)
        {
            Program = program;
            Current = this;
            Atom = program.Type("/atom"); Movable = program.Type("/atom/movable"); Turf = program.Type("/turf");
            Obj = program.Type("/obj"); Mob = program.Type("/mob"); AreaType = program.Type("/area"); Image = program.Type("/image");
            GlobalObj = new DObj { Type = program.Global };
            WorldObj = new DObj { Type = program.Type("/world") };
            WorldObj.Own["params"] = new DList();
        }

        public int IconSize
        {
            get
            {
                object size = Get(WorldObj, "icon_size");
                if (size is string) { int n; return int.TryParse(((string)size).Split('x')[0], out n) ? n : 32; }
                return Math.Max(1, (int)Num(size));
            }
        }

        public void Problem(string text) { if (told.Add(text)) Problems.Add(text); }

        // ---- Loading

        public class Placed { public string Type; public List<Tuple<string, Expr>> Vars; }

        public void Load(Dmm map)
        {
            MaxX = map.Width; MaxY = map.Height; MaxZ = map.Depth;
            WorldObj.Own["maxx"] = (double)MaxX; WorldObj.Own["maxy"] = (double)MaxY; WorldObj.Own["maxz"] = (double)MaxZ;
            Turfs = new DObj[MaxX * MaxY * MaxZ];
            string plain = ToText(Get(WorldObj, "turf")), plainArea = ToText(Get(WorldObj, "area"));
            var things = new List<Tuple<DObj, DObj>>();
            var areas = new Dictionary<string, DObj>();
            // First everything exists as in the map editor.
            for (int i = 0; i < Turfs.Length; i++)
            {
                int x = i % MaxX + 1, y = i / MaxX % MaxY + 1, z = i / MaxX / MaxY + 1;
                Turfs[i] = new DObj { Type = Program.Type(plain) ?? Turf, X = x, Y = y, Z = z };
            }
            for (int i = 0; i < Turfs.Length; i++)
            {
                DObj turf = Turfs[i];
                var below = new List<Look>();
                bool has = false;
                foreach (Placed placed in map.At(turf.X, turf.Y, turf.Z) ?? new List<Placed>())
                {
                    TypeDef type = Program.Type(placed.Type);
                    if (type == null) { Problem("The game does not know " + placed.Type + ", so it is missing here"); continue; }
                    if (type.IsA(Turf))
                    {
                        if (has) below.Add(LookOf(turf, null));
                        turf.Type = type; turf.Own = new Dictionary<string, object>();
                        Fill(turf, placed);
                        has = true;
                    }
                    else if (type.IsA(AreaType))
                    {
                        DObj area;
                        if (!areas.TryGetValue(placed.Type, out area)) { areas[placed.Type] = area = new DObj { Type = type, IsArea = true }; Fill(area, placed); }
                        turf.Area = area;
                    }
                    else if (type.IsA(Movable))
                    {
                        var thing = new DObj { Type = type };
                        Fill(thing, placed);
                        things.Add(Tuple.Create(thing, turf));
                    }
                }
                if (!has) Fill(turf, null);
                foreach (Look look in below) { look.Layer = -1; look.Plane = FloatPlane; Pictures(turf, "underlays").Items.Add(look); }
                if (turf.Area == null)
                {
                    DObj area;
                    if (!areas.TryGetValue(plainArea, out area)) areas[plainArea] = area = new DObj { Type = Program.Type(plainArea) ?? AreaType, IsArea = true };
                    turf.Area = area;
                }
            }
            // Then the game starts.
            foreach (DObj turf in Turfs) Begin(turf, null);
            foreach (var pair in things) { Move(pair.Item1, pair.Item2); Begin(pair.Item1, pair.Item2); }
            RunUntil(End);
        }

        void Fill(DObj thing, Placed placed)
        {
            MakeVars(thing);
            if (placed == null || placed.Vars == null) return;
            foreach (var pair in placed.Vars)
                try { if (!TrySet(thing, pair.Item1, pair.Item2.Eval(new Frame(null, null)))) Problem(placed.Type + " has no " + pair.Item1); }
                catch (DmError e) { Problem(placed.Type + ": " + e.Message); }
        }

        void Begin(DObj thing, DObj loc)
        {
            ProcDef made = thing.Type.FindProc("New");
            if (made == null || thing.Deleted) return;
            Thread(() => Call(made, thing, loc == null ? new List<object>() : new List<object> { loc }, null));
        }

        // ---- Time

        void Thread(Action what)
        {
            int before = depth;
            limit = steps + 3000000;
            try { what(); }
            catch (StopThread) { }
            catch (DmError e) { Tell(e); }
            depth = before;
        }

        void Tell(DmError e) { Problem((place ?? "") + ": " + e.Message); }

        public void Later(double delay, Action what)
        {
            waiting[Tuple.Create(time + Math.Max(0, delay), sequence++)] = what;
        }

        void RunUntil(double end)
        {
            while (waiting.Count > 0)
            {
                var first = waiting.First();
                if (first.Key.Item1 > end) break;
                waiting.Remove(first.Key);
                if (first.Key.Item1 > time) { time = first.Key.Item1; WorldObj.Own["time"] = time; }
                Thread(first.Value);
            }
            if (end > time) { time = end; WorldObj.Own["time"] = time; }
        }

        void Sleep(double delay)
        {
            double until = time + Math.Max(0, delay);
            if (until > End || depth > 150) throw new StopThread();
            long before = limit - steps;
            int was = depth;
            depth += 20;
            RunUntil(until);
            depth = was;
            limit = steps + before;
        }

        public void Step(string where)
        {
            if (where != null) place = where;
            if (++steps > limit) throw new DmError("runs without an end");
        }

        // ---- Values

        public static bool Truthy(object v)
        {
            if (v == null) return false;
            if (v is double) return (double)v != 0;
            var s = v as string;
            if (s != null) return s != "";
            var o = v as DObj;
            return o == null || !o.Deleted;
        }

        public static double Num(object v)
        {
            if (v is double) return (double)v;
            if (v == null) return 0;
            throw new DmError("\"" + ToText(v) + "\" is no number");
        }

        public static bool Same(object a, object b)
        {
            var x = a as DObj; var y = b as DObj;
            if (x != null && x.Deleted) a = null;
            if (y != null && y.Deleted) b = null;
            if (ReferenceEquals(a, b)) return true;
            if (a == null || b == null) return false;
            if (a is double || a is string || a is Res || a is Look) return a.Equals(b);
            return false;
        }

        public static bool Contains(object list, object item)
        {
            if (list is DList) return ((DList)list).Find(item) > 0;
            if (list == null) return false;
            return Current.Each(list).Any(o => Same(o, item));
        }

        public static string ToText(object v)
        {
            if (v == null) return "";
            if (v is double) return ((double)v).ToString("G6", CultureInfo.InvariantCulture);
            var o = v as DObj;
            if (o != null) { object name; return Current.TryGet(o, "name", out name) && name is string ? (string)name : o.Type.Path; }
            if (v is DList) return "/list";
            return v.ToString();
        }

        public bool IsType(object o, string path)
        {
            if (o is Look) return path == "/image" || path == "/mutable_appearance";
            if (o is DList) return path == "/list";
            var thing = o as DObj;
            if (thing == null || thing.Deleted) return false;
            TypeDef type = Program.Type(path);
            return type != null && thing.Type.IsA(type);
        }

        public IEnumerable<object> Each(object place)
        {
            if (place is DList) return ((DList)place).Items.ToArray();
            var o = place as DObj;
            if (o == null) return new object[0];
            var all = new List<object>();
            if (o == WorldObj) foreach (DObj turf in Turfs) { all.Add(turf); if (turf.Inside != null) AddInside(turf, all); }
            else if (o.IsArea) foreach (DObj turf in Turfs) { if (turf.Area == o) { all.Add(turf); if (turf.Inside != null) all.AddRange(turf.Inside); } }
            else if (o.Inside != null) all.AddRange(o.Inside);
            return all;
        }

        static void AddInside(DObj o, List<object> all)
        {
            foreach (DObj thing in o.Inside) { all.Add(thing); if (thing.Inside != null) AddInside(thing, all); }
        }

        public DObj TurfAt(int x, int y, int z)
        {
            if (x < 1 || y < 1 || z < 1 || x > MaxX || y > MaxY || z > MaxZ) return null;
            return Turfs[(z - 1) * MaxX * MaxY + (y - 1) * MaxX + x - 1];
        }

        public DObj TurfOf(object o)
        {
            var thing = o as DObj;
            while (thing != null && !thing.Type.IsA(Turf)) thing = thing.Loc;
            return thing;
        }

        // ---- Variables

        public object Get(object o, string name)
        {
            object value;
            var thing = o as DObj;
            if (thing != null)
            {
                if (thing.Deleted) throw new DmError(name + " of something deleted");
                if (TryGet(thing, name, out value)) return value;
                throw new DmError(thing.Type.Path + " has no " + name);
            }
            if (o is DList && name == "len") return (double)((DList)o).Items.Count;
            var look = o as Look;
            if (look != null)
                switch (name)
                {
                    case "icon": return look.Icon; case "icon_state": return look.State; case "dir": return (double)look.Dir; case "layer": return look.Layer; case "plane": return look.Plane;
                    case "pixel_x": return look.X; case "pixel_y": return look.Y; case "color": return look.Color; case "alpha": return look.Alpha; case "name": return look.Name;
                    default: return null;
                }
            if (o is PathVal)
            {
                VarDecl decl; TypeDef type = Program.Type(((PathVal)o).Path);
                if (type != null && type.AllVars.TryGetValue(name, out decl)) return decl.IsFixed ? decl.Value : null;
            }
            throw new DmError(o == null ? name + " of nothing" : ToText(o) + " has no " + name);
        }

        public bool TryGet(DObj o, string name, out object value)
        {
            if (o.Own.TryGetValue(name, out value)) return true;
            VarDecl decl;
            if (o.Type.AllVars.TryGetValue(name, out decl))
            {
                if (decl.IsStatic) { value = Static(decl).Value; return true; }
                value = decl.Value;
                if (value == null && name == "name" && !decl.IsNew) value = null;
                if (name == "name" && value == null && o.IsAtom) value = o.Type.Path.Substring(o.Type.Path.LastIndexOf('/') + 1).Replace('_', ' ');
                return true;
            }
            switch (name)
            {
                case "type": value = PathVal.Of(o.Type.Path); return true;
                case "parent_type": value = o.Type.Parent != null ? PathVal.Of(o.Type.Parent.Path) : null; return true;
                case "vars": value = new DList(); return true;
                case "overlays": case "underlays": case "vis_contents":
                    if (!o.IsAtom && !o.Type.IsA(Image)) return false;
                    value = Pictures(o, name); return true;
            }
            if (o.IsAtom)
                switch (name)
                {
                    case "loc": value = o.Type.IsA(Turf) ? o.Area : o.Loc; return true;
                    case "x": value = TurfOf(o) == null ? 0.0 : (double)TurfOf(o).X; return true;
                    case "y": value = TurfOf(o) == null ? 0.0 : (double)TurfOf(o).Y; return true;
                    case "z": value = TurfOf(o) == null ? 0.0 : (double)TurfOf(o).Z; return true;
                    case "contents": { var list = new DList(); if (o.Inside != null) list.Items.AddRange(o.Inside); value = list; return true; }
                    case "appearance": value = LookOf(o, null); return true;
                }
            if (o == WorldObj && name == "contents") { var list = new DList(); list.Items.AddRange(Each(o)); value = list; return true; }
            return false;
        }

        Local Static(VarDecl decl)
        {
            Local shared;
            if (Statics.TryGetValue(decl, out shared)) return shared;
            Statics[decl] = shared = new Local { Type = decl.Type, IsStatic = true };
            if (decl.IsFixed) shared.Value = decl.Value;
            else if (decl.Init != null) shared.Value = decl.Init.Eval(new Frame(null, null));
            return shared;
        }

        public bool TrySet(DObj o, string name, object value)
        {
            if (o.Deleted) throw new DmError(name + " of something deleted");
            VarDecl decl;
            if (o.Type.AllVars.TryGetValue(name, out decl))
            {
                if (decl.IsStatic) Static(decl).Value = value;
                else o.Own[name] = value;
                return true;
            }
            bool isAtom = o.IsAtom;
            if (isAtom || o.Type.IsA(Image))
                switch (name)
                {
                    case "overlays": case "underlays": case "vis_contents":
                        var list = Pictures(o, name);
                        if (ReferenceEquals(list, value)) return true;
                        list.Items.Clear();
                        if (value != null) list.Add(value);
                        return true;
                    case "appearance": Wear(o, value); return true;
                }
            if (isAtom)
                switch (name)
                {
                    case "loc": if (!o.Type.IsA(Turf)) Move(o, value as DObj); return true;
                    case "x": case "y": case "z":
                        DObj at = TurfOf(o);
                        if (at != null && !o.Type.IsA(Turf)) Move(o, TurfAt(name == "x" ? (int)Num(value) : at.X, name == "y" ? (int)Num(value) : at.Y, name == "z" ? (int)Num(value) : at.Z));
                        return true;
                    case "contents": return true;
                }
            return false;
        }

        DList Pictures(DObj o, string name)
        {
            if (name == "vis_contents") return o.Vis ?? (o.Vis = new DList());
            if (name == "underlays") return o.Under ?? (o.Under = new DList { LooksOf = o });
            return o.Over ?? (o.Over = new DList { LooksOf = o });
        }

        public static void Move(DObj thing, DObj place)
        {
            if (thing.Loc != null && thing.Loc.Inside != null) thing.Loc.Inside.Remove(thing);
            thing.Loc = place;
            if (place != null) (place.Inside ?? (place.Inside = new List<DObj>())).Add(thing);
        }

        void MakeVars(DObj o)
        {
            foreach (VarDecl decl in o.Type.Made)
                try { o.Own[decl.Name] = decl.Init.Eval(new Frame(o, null)); }
                catch (DmError e) { Problem(o.Type.Path + "." + decl.Name + ": " + e.Message); o.Own[decl.Name] = null; }
        }

        // ---- Making and deleting

        public object Make(string path, List<object> given, Dictionary<string, object> named)
        {
            if (path == "/list")
            {
                var list = new DList();
                if (given.Count > 0) for (int i = 0; i < (int)Num(given[0]); i++) list.Items.Add(null);
                return list;
            }
            TypeDef type = Program.Type(path);
            if (type == null) throw new DmError("new of the unknown type " + path);
            if (path == "/image") return NewImage(type, given, named);
            object first = given.Count > 0 ? given[0] : null;
            var place = first as DObj;
            DObj made;
            if (type.IsA(Turf))
            {
                // A new turf takes the place of the old one, and everything on it stays.
                made = TurfOf(place);
                if (made == null) return null;
                made.Type = type; made.Own = new Dictionary<string, object>(); made.Over = made.Under = made.Vis = null;
            }
            else made = new DObj { Type = type };
            MakeVars(made);
            if (type.IsA(Movable) && place != null && place.IsAtom) Move(made, place);
            if (path == "/mutable_appearance") { if (first != null) Wear(made, first); return made; }
            if (path == "/icon") { made.Own["icon"] = first; made.Own["icon_state"] = given.Count > 1 ? given[1] : null; return made; }
            ProcDef begin = type.FindProc("New");
            if (begin != null) Call(begin, made, given, named);
            return made;
        }

        DObj NewImage(TypeDef type, List<object> given, Dictionary<string, object> named)
        {
            var made = new DObj { Type = type };
            var names = new[] { "icon", "loc", "icon_state", "layer", "dir", "pixel_x", "pixel_y" };
            var list = new List<object>(given);
            if (list.Count > 1 && !(list[1] is DObj) && list[1] != null) list.Insert(1, null);
            for (int i = 0; i < list.Count && i < names.Length; i++) Put(made, names[i], list[i]);
            if (named != null) foreach (var pair in named) Put(made, pair.Key, pair.Value);
            return made;
        }

        void Put(DObj image, string name, object value)
        {
            if (value == null || name == "loc") return;
            if (name == "icon" && (value is DObj && !((DObj)value).Type.IsA(Program.Type("/icon")) || value is Look || value is PathVal)) { Wear(image, value); return; }
            TrySet(image, name, value);
        }

        // Takes over how something else looks.
        void Wear(DObj image, object from)
        {
            Look look = from as Look ?? (from == null ? new Look { Layer = 1, Plane = 0 } : LookOf(from, null));
            var own = image.Own;
            own["icon"] = look.Icon; own["icon_state"] = look.State; own["dir"] = (double)look.Dir; own["layer"] = look.Layer; own["plane"] = look.Plane;
            own["pixel_x"] = look.X; own["pixel_y"] = look.Y; own["pixel_w"] = 0.0; own["pixel_z"] = 0.0; own["color"] = look.Color; own["alpha"] = look.Alpha;
            own["invisibility"] = look.Invisible; own["blend_mode"] = look.Blend; own["name"] = look.Name; own["transform"] = look.Transform; own["appearance_flags"] = look.Flags;
            image.Over = new DList { LooksOf = image, Items = look.Over == null ? new List<object>() : new List<object>(look.Over) };
            image.Under = new DList { LooksOf = image, Items = look.Under == null ? new List<object>() : new List<object>(look.Under) };
        }

        double NumberOf(DObj o, string name) { object v; return TryGet(o, name, out v) && v is double ? (double)v : 0; }

        public static Look LookOf(object o, DObj owner)
        {
            if (o is Look) return (Look)o;
            var w = Current;
            if (o is string) return new Look { Icon = null, State = (string)o };
            if (o is Res) return new Look { Icon = o, State = "" };
            if (o is PathVal)
            {
                TypeDef type = w.Program.Type(((PathVal)o).Path);
                if (type == null) return new Look();
                return LookOf(new DObj { Type = type }, null);
            }
            var thing = o as DObj;
            if (thing == null) return new Look();
            var look = new Look();
            object value;
            if (w.TryGet(thing, "icon", out value)) look.Icon = value is DObj ? w.Get(value, "icon") : value;
            if (w.TryGet(thing, "icon_state", out value)) look.State = ToText(value);
            if (w.TryGet(thing, "color", out value)) look.Color = value;
            if (w.TryGet(thing, "transform", out value)) look.Transform = value;
            if (w.TryGet(thing, "name", out value)) look.Name = value;
            look.Dir = (int)w.NumberOf(thing, "dir");
            look.Layer = w.NumberOf(thing, "layer"); look.Plane = w.NumberOf(thing, "plane");
            look.X = w.NumberOf(thing, "pixel_x") + w.NumberOf(thing, "pixel_w"); look.Y = w.NumberOf(thing, "pixel_y") + w.NumberOf(thing, "pixel_z");
            look.Alpha = w.TryGet(thing, "alpha", out value) && value is double ? (double)value : 255;
            look.Invisible = w.NumberOf(thing, "invisibility"); look.Blend = w.NumberOf(thing, "blend_mode"); look.Flags = w.NumberOf(thing, "appearance_flags");
            if (thing.Over != null && thing.Over.Items.Count > 0) look.Over = new List<object>(thing.Over.Items);
            if (thing.Under != null && thing.Under.Items.Count > 0) look.Under = new List<object>(thing.Under.Items);
            if (thing.Vis != null && thing.Vis.Items.Count > 0) look.Vis = new List<object>(thing.Vis.Items);
            return look;
        }

        public void Delete(object o)
        {
            var thing = o as DObj;
            if (thing == null || thing.Deleted) return;
            ProcDef end = thing.Type.FindProc("Del");
            if (end != null) Call(end, thing, new List<object>(), null);
            else Remove(thing);
        }

        void Remove(DObj thing)
        {
            if (thing.Type.IsA(Turf)) { Make(ToText(Get(WorldObj, "turf")), new List<object> { thing }, null); return; }
            if (thing.Inside != null) foreach (DObj inner in thing.Inside.ToArray()) Delete(inner);
            Move(thing, null);
            thing.Deleted = true;
        }

        // ---- Calling

        public static List<object> Given(List<Arg> args, Frame f, out Dictionary<string, object> named)
        {
            named = null;
            var given = new List<object>(args.Count);
            foreach (Arg arg in args)
            {
                if (arg.Key == null)
                {
                    var spread = arg.Value as CallE;
                    if (spread != null && spread.On == null && spread.Name == "arglist") { var list = spread.Args[0].Value.Eval(f) as DList; if (list != null) given.AddRange(list.Items); continue; }
                    given.Add(arg.Value.Eval(f));
                    continue;
                }
                string name = arg.Key is NameE ? ((NameE)arg.Key).Name : ToText(arg.Key.Eval(f));
                (named ?? (named = new Dictionary<string, object>()))[name] = arg.Value.Eval(f);
            }
            return given;
        }

        public object Call(ProcDef proc, DObj src, List<object> given, Dictionary<string, object> named)
        {
            if (proc.Broken != null) { Problem(proc.Broken); return null; }
            if (proc.Code == null)
                try { proc.Code = Parser.Block(proc.Body.Kids); }
                catch (DmError e) { proc.Broken = e.Message; Problem(proc.Broken); return null; }
            if (depth > 200) throw new DmError(proc.Name + "() calls itself without an end");
            var f = new Frame(src, proc) { Given = given };
            string before = place;
            depth++;
            try
            {
                for (int i = 0; i < proc.Params.Count; i++)
                {
                    Param p = proc.Params[i];
                    object value = null;
                    bool has = i < given.Count;
                    if (has) value = given[i];
                    if (named != null && named.ContainsKey(p.Name)) { value = named[p.Name]; has = true; }
                    if (!has && p.Default != null) value = p.Default.Eval(f);
                    f.Locals[p.Name] = new Local { Type = p.Type, Value = value };
                }
                proc.Code.Run(f);
                return f.Result;
            }
            catch (DmError e)
            {
                // Like in the game: only this proc ends.
                if (steps > limit) throw;
                Tell(e);
                return f.Result;
            }
            finally { depth--; place = before; }
        }

        public object CallGlobal(CallE call, Frame f)
        {
            Dictionary<string, object> named;
            string name = call.Name;
            if (name == "initial")
            {
                Expr e = call.Args[0].Value;
                object of = e is MemberE ? ((MemberE)e).Of.Eval(f) : f.Src;
                string var = e is MemberE ? ((MemberE)e).Name : e is NameE ? ((NameE)e).Name : "";
                VarDecl decl;
                TypeDef type = of is PathVal ? Program.Type(((PathVal)of).Path) : of is DObj ? ((DObj)of).Type : null;
                if (type != null && type.AllVars.TryGetValue(var, out decl)) return decl.IsFixed ? decl.Value : decl.Init.Eval(new Frame(of as DObj, null));
                return null;
            }
            if (name == "istype" && call.Args.Count == 1)
            {
                string type = call.Args[0].Value.Declared(f);
                return type != "" && IsType(call.Args[0].Value.Eval(f), type) ? 1.0 : 0.0;
            }
            if (name == "pick" && call.Args.Count > 1)
                return call.Args[Roll(f.Src, call.Args.Count)].Value.Eval(f);
            ProcDef proc = Program.Global.FindProc(name);
            var given = Given(call.Args, f, out named);
            if (proc != null) return Call(proc, null, given, named);
            return Known(name, given, named, f);
        }

        // Always the same for the same piece, so nothing flickers when the map is read again.
        int Roll(DObj src, int count)
        {
            if (count < 1) return 0;
            DObj at = TurfOf(src) ?? GlobalObj;
            int seed = at.X * 7919 + at.Y * 104729 + at.Z * 31 + (src == null ? 0 : src.Rolls++) * 611953;
            return new Random(seed).Next(count);
        }

        static object B(bool b) { return b ? 1.0 : 0.0; }

        // What BYOND does itself for a proc of a thing.
        public object BuiltIn(DObj src, string name, List<object> given)
        {
            switch (name)
            {
                case "Del": if (src != null) Remove(src); return null;
                case "Move":
                    if (src != null && given.Count > 0) Move(src, given[0] as DObj);
                    return 1.0;
                case "New": case "Enter": case "Entered": case "Exit": case "Exited": case "Cross": case "Crossed": case "Uncross": case "Uncrossed": case "Bump":
                case "Click": case "DblClick": case "MouseEntered": case "MouseExited": case "MouseDown": case "MouseUp": case "Stat": case "Topic": case "Login": case "Logout": case "Read": case "Write":
                    return null;
            }
            // Pictures that are drawn by code, matrices and the like.
            if (src != null && !src.IsAtom && Program.Type("/" + src.Type.Path.Split('/')[1]) != null && new[] { "/icon", "/matrix", "/regex", "/sound", "/savefile", "/world", "/client" }.Contains("/" + src.Type.Path.Split('/')[1]))
                return src;
            throw new DmError(name + "() is not known here");
        }

        public static object OnList(DList list, string name, List<object> given)
        {
            switch (name)
            {
                case "Add": foreach (object o in given) list.Add(o); return null;
                case "Remove": foreach (object o in given) list.Remove(o); return null;
                case "Cut":
                {
                    int from = given.Count > 0 ? (int)Num(given[0]) : 1, to = given.Count > 1 ? (int)Num(given[1]) : 0;
                    if (to <= 0) to = list.Items.Count + 1;
                    from = Math.Max(1, from);
                    if (to > from) list.Items.RemoveRange(from - 1, Math.Min(to - from, list.Items.Count - from + 1));
                    return null;
                }
                case "Copy": return list.Copy(given.Count > 0 ? (int)Num(given[0]) : 1, given.Count > 1 ? (int)Num(given[1]) : 0);
                case "Find": return (double)list.Find(given[0]);
                case "Insert":
                {
                    int at = (int)Num(given[0]);
                    if (at <= 0) at = list.Items.Count + 1;
                    for (int i = 1; i < given.Count; i++) list.Items.Insert(at++ - 1, given[i]);
                    return (double)at;
                }
                case "Swap": { int a = (int)Num(given[0]) - 1, b = (int)Num(given[1]) - 1; object o = list.Items[a]; list.Items[a] = list.Items[b]; list.Items[b] = o; return null; }
                case "Join": return string.Join(given.Count > 0 ? ToText(given[0]) : "", list.Items.Select(ToText));
            }
            throw new DmError("list." + name + "() is not known here");
        }

        DList Near(object center, int range, bool withCenter)
        {
            var list = new DList();
            DObj at = TurfOf(center);
            if (at == null) return list;
            for (int r = 0; r <= Math.Min(range, Math.Max(MaxX, MaxY)); r++)
                for (int x = at.X - r; x <= at.X + r; x++)
                    for (int y = at.Y - r; y <= at.Y + r; y++)
                    {
                        if (Math.Max(Math.Abs(x - at.X), Math.Abs(y - at.Y)) != r) continue;
                        DObj turf = TurfAt(x, y, at.Z);
                        if (turf == null) continue;
                        if (withCenter || turf != center && !(turf == at && !(center == (object)at))) list.Items.Add(turf);
                        if (turf.Inside != null) foreach (DObj thing in turf.Inside) if (withCenter || thing != center && turf != center) list.Items.Add(thing);
                    }
            return list;
        }

        static int DirTo(DObj a, DObj b)
        {
            if (a == null || b == null) return 0;
            return (b.Y > a.Y ? 1 : b.Y < a.Y ? 2 : 0) | (b.X > a.X ? 4 : b.X < a.X ? 8 : 0);
        }

        static readonly int[] around = { 1, 9, 8, 10, 2, 6, 4, 5 };

        object Known(string name, List<object> a, Dictionary<string, object> named, Frame f)
        {
            Func<int, object> at = i => i < a.Count ? a[i] : null;
            Func<int, double> n = i => Num(at(i));
            switch (name)
            {
                case "istype": return B(at(1) is PathVal ? IsType(at(0), ((PathVal)at(1)).Path) : at(1) is DObj && IsType(at(0), ((DObj)at(1)).Type.Path));
                case "ispath":
                    if (!(at(0) is PathVal)) return 0.0;
                    if (a.Count < 2) return 1.0;
                    { TypeDef t = Program.Type(((PathVal)at(0)).Path), u = at(1) is PathVal ? Program.Type(((PathVal)at(1)).Path) : null; return B(t != null && u != null && t.IsA(u)); }
                case "isnull": return B(!(at(0) != null && !(at(0) is DObj && ((DObj)at(0)).Deleted)));
                case "isnum": return B(at(0) is double);
                case "istext": return B(at(0) is string);
                case "islist": return B(at(0) is DList);
                case "isicon": return B(at(0) is Res);
                case "isfile": return B(at(0) is Res);
                case "isturf": return B(a.All(o => IsType(o, "/turf")));
                case "isobj": return B(a.All(o => IsType(o, "/obj")));
                case "ismob": return B(a.All(o => IsType(o, "/mob")));
                case "isarea": return B(a.All(o => IsType(o, "/area")));
                case "ismovable": return B(a.All(o => IsType(o, "/atom/movable")));
                case "isloc": return B(a.All(o => IsType(o, "/atom")));
                case "get_step": case "get_step_to": case "get_step_towards": case "get_step_away":
                {
                    DObj t = TurfOf(at(0));
                    if (t == null) return null;
                    int d = name == "get_step" ? (int)n(1) : DirTo(t, TurfOf(at(1)));
                    return TurfAt(t.X + ((d & 4) != 0 ? 1 : 0) - ((d & 8) != 0 ? 1 : 0), t.Y + ((d & 1) != 0 ? 1 : 0) - ((d & 2) != 0 ? 1 : 0), t.Z + ((d & 16) != 0 ? 1 : 0) - ((d & 32) != 0 ? 1 : 0));
                }
                case "get_dir": return (double)DirTo(TurfOf(at(0)), TurfOf(at(1)));
                case "get_dist":
                {
                    DObj t = TurfOf(at(0)), u = TurfOf(at(1));
                    if (t == null || u == null) return 127.0;
                    if (t == u && at(0) == at(1)) return -1.0;
                    return (double)Math.Max(Math.Abs(t.X - u.X), Math.Abs(t.Y - u.Y));
                }
                case "turn":
                {
                    if (!(at(0) is double)) return at(0);
                    int i = Array.IndexOf(around, (int)n(0));
                    if (i < 0) return 0.0;
                    return (double)around[(((i + (int)Math.Round(n(1) / 45)) % 8) + 8) % 8];
                }
                case "range": case "view": case "viewers": case "hearers": case "orange": case "oview": case "oviewers": case "ohearers":
                {
                    object center = f.Src; double range = 5;
                    foreach (object o in a) if (o is double) range = (double)o; else if (o != null) center = o;
                    var list = Near(center, (int)range, name[0] != 'o');
                    if (name.EndsWith("ers")) list.Items.RemoveAll(o => !IsType(o, "/mob"));
                    return list;
                }
                case "block":
                {
                    var list = new DList();
                    DObj t = TurfOf(at(0)), u = TurfOf(at(1));
                    if (t == null || u == null) return list;
                    for (int z = Math.Min(t.Z, u.Z); z <= Math.Max(t.Z, u.Z); z++)
                        for (int y = Math.Min(t.Y, u.Y); y <= Math.Max(t.Y, u.Y); y++)
                            for (int x = Math.Min(t.X, u.X); x <= Math.Max(t.X, u.X); x++) list.Items.Add(TurfAt(x, y, z));
                    return list;
                }
                case "image": return NewImage(Image, a, named);
                case "icon": case "matrix": case "regex": case "sound":
                    return Program.Type("/" + name) == null ? null : Make("/" + name, a, named);
                case "typesof": case "subtypesof":
                {
                    var list = new DList();
                    foreach (object o in a)
                    {
                        string path = o is PathVal ? ((PathVal)o).Path : o is DObj ? ((DObj)o).Type.Path : ToText(o);
                        TypeDef type = Program.Type(path);
                        if (type != null) foreach (TypeDef t in Program.Types.Values) if (t.IsA(type) && (name == "typesof" || t != type)) list.Items.Add(PathVal.Of(t.Path));
                    }
                    return list;
                }
                case "text2path": return at(0) is string && Program.Type((string)at(0)) != null ? PathVal.Of((string)at(0)) : null;
                case "text2num":
                {
                    double d;
                    if (at(0) is double) return at(0);
                    var m = System.Text.RegularExpressions.Regex.Match(ToText(at(0)), @"^\s*[-+]?\d*\.?\d+");
                    return m.Success && double.TryParse(m.Value, NumberStyles.Any, CultureInfo.InvariantCulture, out d) ? (object)(double)(float)d : null;
                }
                case "num2text": return ToText(at(0));
                case "length": return at(0) is DList ? (double)((DList)at(0)).Items.Count : at(0) is string ? (double)((string)at(0)).Length : 0.0;
                case "copytext":
                {
                    string s = ToText(at(0)); int from = a.Count > 1 ? (int)n(1) : 1, to = a.Count > 2 ? (int)n(2) : 0;
                    if (from < 0) from = s.Length + 1 + from;
                    if (to <= 0) to = s.Length + 1 + to;
                    from = Math.Max(1, from); to = Math.Min(to, s.Length + 1);
                    return to > from ? s.Substring(from - 1, to - from) : "";
                }
                case "findtext": case "findtextEx":
                {
                    int from = a.Count > 2 ? (int)n(2) - 1 : 0; string s = ToText(at(0));
                    if (from < 0 || from > s.Length) return 0.0;
                    return (double)(s.IndexOf(ToText(at(1)), from, name == "findtext" ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal) + 1);
                }
                case "replacetext": return System.Text.RegularExpressions.Regex.Replace(ToText(at(0)), System.Text.RegularExpressions.Regex.Escape(ToText(at(1))), ToText(at(2)).Replace("$", "$$"), System.Text.RegularExpressions.RegexOptions.IgnoreCase);
                case "splittext": { var list = new DList(); list.Items.AddRange(ToText(at(0)).Split(new[] { ToText(at(1)) }, StringSplitOptions.None)); return list; }
                case "jointext": return OnList((DList)at(0), "Join", a.Skip(1).ToList());
                case "uppertext": return ToText(at(0)).ToUpperInvariant();
                case "lowertext": return ToText(at(0)).ToLowerInvariant();
                case "ckey": return new string(ToText(at(0)).ToLowerInvariant().Where(char.IsLetterOrDigit).ToArray());
                case "text": return string.Concat(a.Select(ToText));
                case "ascii2text": return ((char)(int)n(0)).ToString();
                case "text2ascii": { string s = ToText(at(0)); int i = a.Count > 1 ? (int)n(1) - 1 : 0; return i >= 0 && i < s.Length ? (double)s[i] : 0.0; }
                case "rgb":
                {
                    string s = "#";
                    for (int i = 0; i < a.Count && i < 4; i++) s += ((int)Math.Max(0, Math.Min(255, n(i)))).ToString("x2");
                    return s;
                }
                case "abs": return Math.Abs(n(0));
                case "floor": return Math.Floor(n(0));
                case "ceil": return Math.Ceiling(n(0));
                case "trunc": return Math.Truncate(n(0));
                case "fract": return n(0) - Math.Truncate(n(0));
                case "sign": return (double)Math.Sign(n(0));
                case "round": return a.Count < 2 ? Math.Floor(n(0)) : n(1) == 0 ? n(0) : (double)(float)(Math.Floor(n(0) / n(1) + 0.5) * n(1));
                case "sqrt": return (double)(float)Math.Sqrt(n(0));
                case "sin": return (double)(float)Math.Sin(n(0) * Math.PI / 180);
                case "cos": return (double)(float)Math.Cos(n(0) * Math.PI / 180);
                case "tan": return (double)(float)Math.Tan(n(0) * Math.PI / 180);
                case "arctan": return (double)(float)((a.Count > 1 ? Math.Atan2(n(1), n(0)) : Math.Atan(n(0))) * 180 / Math.PI);
                case "clamp": return Math.Max(n(1), Math.Min(n(2), n(0)));
                case "min": case "max":
                {
                    var all = a.Count == 1 && at(0) is DList ? ((DList)at(0)).Items : a;
                    if (all.Count == 0) return null;
                    return name == "min" ? all.Min(o => Num(o)) : all.Max(o => Num(o));
                }
                case "rand":
                {
                    if (a.Count == 0) return Roll(f.Src, 10000) / 10000.0;
                    double low = a.Count > 1 ? n(0) : 0, high = a.Count > 1 ? n(1) : n(0);
                    if (low > high) { double t = low; low = high; high = t; }
                    return low + Roll(f.Src, (int)(high - low) + 1);
                }
                case "prob": return B(Roll(f.Src, 100) < n(0));
                case "pick": { var list = at(0) as DList; if (list == null) return at(0); if (list.Items.Count == 0) throw new DmError("pick() from nothing"); return list.Items[Roll(f.Src, list.Items.Count)]; }
                case "sleep": Sleep(n(0)); return null;
                case "animate":
                {
                    // Only the end of an animation counts, and one that goes round and round has none.
                    var o = at(0) as DObj;
                    if (o != null) animated = o;
                    if (animated == null || animated.Deleted || named == null) return null;
                    if (named.ContainsKey("loop") && !Same(named["loop"], 1.0)) { animated = null; return null; }
                    foreach (var pair in named)
                        if (pair.Key != "time" && pair.Key != "loop" && pair.Key != "easing" && pair.Key != "flags" && pair.Key != "delay" && pair.Key != "tag") TrySet(animated, pair.Key, pair.Value);
                    return null;
                }
                case "hascall": return B(at(0) is DObj && ((DObj)at(0)).Type.FindProc(ToText(at(1))) != null);
                case "nameof": return ToText(at(0));
                case "params2list": return new DList();
                case "icon_states": return new DList();
                case "html_encode": case "html_decode": case "url_encode": case "url_decode": return ToText(at(0));
                // Nothing of this belongs to a preview, and most of it must not happen.
                case "filter": case "output": case "browse": case "browse_rsc": case "winset": case "winget": case "winexists": case "winclone": case "winshow": case "file": case "file2text": case "text2file":
                case "fcopy": case "fdel": case "flist": case "fcopy_rsc": case "fexists": case "ftime": case "shell": case "link": case "run": case "ftp": case "startup": case "shutdown": case "walk": case "walk_to":
                case "walk_rand": case "walk_towards": case "walk_away": case "flick": case "missile": case "stat": case "statpanel": case "alert": case "input": case "list2params": case "json_encode": case "json_decode":
                case "md5": case "sha1": case "time2text": case "gradient": case "generator": case "load_resource": case "refcount": case "bounds": case "obounds": case "step": case "step_to": case "step_rand": case "step_towards": case "step_away": case "CRASH": case "ASSERT":
                    return null;
            }
            throw new DmError(name + "() is not known here");
        }
    }

    // ==== The map file

    public class Dmm
    {
        public int Width, Height, Depth;
        readonly Dictionary<string, List<World.Placed>> keys = new Dictionary<string, List<World.Placed>>();
        readonly Dictionary<Tuple<int, int, int>, List<World.Placed>> tiles = new Dictionary<Tuple<int, int, int>, List<World.Placed>>();

        public List<World.Placed> At(int x, int y, int z)
        {
            List<World.Placed> list;
            return tiles.TryGetValue(Tuple.Create(x, y, z), out list) ? list : null;
        }

        public static Dmm Read(string text, Lexer lexer)
        {
            var map = new Dmm();
            int pos = 0, length = 0;
            while (true)
            {
                while (pos < text.Length && text[pos] != '"' && text[pos] != '(')
                {
                    if (text[pos] == '/' && pos + 1 < text.Length && text[pos + 1] == '/') while (pos < text.Length && text[pos] != '\n') pos++;
                    else pos++;
                }
                if (pos >= text.Length) break;
                if (text[pos] == '"')
                {
                    int end = Need(text, "\"", pos + 1);
                    string key = text.Substring(pos + 1, end - pos - 1);
                    int start = Need(text, "(", end) + 1;
                    pos = Closing(text, start);
                    length = key.Length;
                    map.keys[key] = Things(text.Substring(start, pos - start), lexer);
                    pos++;
                    continue;
                }
                int close = Need(text, ")", pos);
                var at = text.Substring(pos + 1, close - pos - 1).Split(',').Select(s => int.Parse(s.Trim(), CultureInfo.InvariantCulture)).ToArray();
                int from = Need(text, "{\"", close) + 2, to = Need(text, "\"}", from);
                var rows = text.Substring(from, to - from).Replace("\r", "").Split('\n').Where(r => r.Length > 0).ToList();
                pos = to + 2;
                for (int r = 0; r < rows.Count; r++)
                {
                    if (length == 0 || rows[r].Length % length != 0) throw new DmError("the map is only half saved");
                    for (int c = 0; c < rows[r].Length / length; c++)
                    {
                        List<World.Placed> things;
                        if (!map.keys.TryGetValue(rows[r].Substring(c * length, length), out things)) throw new DmError("the map is only half saved");
                        int x = at[0] + c, y = at[1] + rows.Count - 1 - r;
                        map.tiles[Tuple.Create(x, y, at[2])] = things;
                        map.Width = Math.Max(map.Width, x); map.Height = Math.Max(map.Height, y); map.Depth = Math.Max(map.Depth, at[2]);
                    }
                }
            }
            if (map.Width == 0) throw new DmError("the map is empty");
            return map;
        }

        static int Need(string text, string what, int from)
        {
            int at = from <= text.Length ? text.IndexOf(what, from, StringComparison.Ordinal) : -1;
            if (at < 0) throw new DmError("the map is only half saved");
            return at;
        }

        // The ")" that belongs to the "(" before `pos`.
        static int Closing(string text, int pos)
        {
            int depth = 0;
            for (; pos < text.Length; pos++)
            {
                char c = text[pos];
                if (c == '"') { for (pos++; pos < text.Length && text[pos] != '"'; pos++) if (text[pos] == '\\') pos++; }
                else if (c == '\'') pos = Need(text, "'", pos + 1);
                else if (c == '(') depth++;
                else if (c == ')' && depth-- == 0) return pos;
            }
            throw new DmError("the map is only half saved");
        }

        static List<World.Placed> Things(string text, Lexer lexer)
        {
            var words = lexer.ReadText(text, "map").Where(t => t.Kind != T.Line).ToList();
            var result = new List<World.Placed>();
            int i = 0;
            while (i < words.Count)
            {
                if (words[i].Is(",")) { i++; continue; }
                var p = new Parser(words, i);
                var thing = new World.Placed { Type = p.PathHere() };
                i = p.Pos;
                result.Add(thing);
                if (i >= words.Count || !words[i].Is("{")) continue;
                thing.Vars = new List<Tuple<string, Expr>>();
                i++;
                while (!words[i].Is("}"))
                {
                    if (words[i].Is(";")) { i++; continue; }
                    string name = words[i].Text;
                    int from = i + 2, depth = 0;
                    for (i = from; depth > 0 || !words[i].Is(";") && !words[i].Is("}"); i++)
                    {
                        if (words[i].Is("(")) depth++;
                        else if (words[i].Is(")")) depth--;
                    }
                    thing.Vars.Add(Tuple.Create(name, new Parser(words.GetRange(from, i - from)).Whole()));
                }
                i++;
            }
            return result;
        }
    }
}
