// Map Preview, part 1: reads the game's own .dm files and runs what the pieces do when the game
// starts (New(), spawn(), Join() and so on), so the preview never needs rules of its own.
// Reads files only. Everything that could write, connect or start something does nothing here.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;

namespace MapPreview
{
    public class DmError : Exception { public DmError(string text) : base(text) { } }
    // Ends a spawned piece of code that waits for something after the start of the game.
    public class StopThread : Exception { }

    // ==== Words

    public enum T { Id, Num, Str, Res, Op, Line }

    public class Tok
    {
        public T Kind;
        public string Text;
        public double Number;
        // For texts: string or List<Tok> for what stands in [ ].
        public List<object> Parts;
        public string File;
        public int LineNo;
        public int Indent;
        public bool Spaced;
        public bool Is(string op) { return Kind == T.Op && Text == op; }
        public bool IsId(string id) { return Kind == T.Id && Text == id; }
        public string Place { get { return File + ":" + LineNo; } }
    }

    public class Macro { public List<string> Names; public List<Tok> Body; }

    public class Lexer
    {
        static readonly string[] Ops = {
            "<<=", ">>=", "**=", "&&=", "||=", "%%=", "...",
            "<<", ">>", "<=", ">=", "==", "!=", "<>", "~=", "~!", "&&", "||", "++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "**", "%%", "?.", "?[", "::", ".." };
        public Dictionary<string, Macro> Macros = new Dictionary<string, Macro>();
        public List<string> Files = new List<string>();
        readonly HashSet<string> included = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        string text, file, folder;
        int pos, line;

        public List<Tok> ReadProject(string path)
        {
            var all = new List<Tok>();
            folder = Path.GetDirectoryName(path);
            Include(Path.GetFileName(path), all, null);
            return all;
        }

        public List<Tok> ReadText(string source, string name)
        {
            var all = new List<Tok>();
            text = source; file = name; pos = 0; line = 1;
            Lines(all);
            return all;
        }

        public static string ReadShared(string path)
        {
            // Never stands in the way of a program that saves the same file.
            using (var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var reader = new StreamReader(stream, new UTF8Encoding(false)))
                return reader.ReadToEnd();
        }

        void Include(string name, List<Tok> all, string from)
        {
            string path = Path.GetFullPath(Path.Combine(folder, name));
            if (from != null && !File.Exists(path)) path = Path.GetFullPath(Path.Combine(Path.GetDirectoryName(Path.Combine(folder, from)), name));
            string end = Path.GetExtension(path).ToLowerInvariant();
            if (end != ".dm" && end != ".dme") return;
            if (!included.Add(path)) return;
            if (!File.Exists(path)) throw new DmError(name + " is missing");
            Files.Add(path);
            string oldText = text, oldFile = file; int oldPos = pos, oldLine = line;
            text = ReadShared(path); file = name; pos = 0; line = 1;
            Lines(all);
            text = oldText; file = oldFile; pos = oldPos; line = oldLine;
        }

        char At(int i) { return i < text.Length ? text[i] : '\0'; }

        void Lines(List<Tok> all)
        {
            var conditions = new Stack<bool>();
            while (pos < text.Length)
            {
                int indent = 0;
                while (true)
                {
                    char c = At(pos);
                    if (c == ' ') indent++; else if (c == '\t') indent += 4; else if (c == '\uFEFF' || c == '\r') { } else break;
                    pos++;
                }
                if (At(pos) == '\n') { pos++; line++; continue; }
                if (pos >= text.Length) break;
                bool active = !conditions.Contains(false);
                if (At(pos) == '#') { Directive(all, conditions, active); continue; }
                if (!active) { while (pos < text.Length && At(pos) != '\n') pos++; continue; }
                var words = new List<Tok>();
                int depth = 0, start = line;
                while (true)
                {
                    Tok t = Next(depth > 0);
                    if (t == null) break;
                    if (t.Is("(") || t.Is("[") || t.Is("?[")) depth++;
                    else if ((t.Is(")") || t.Is("]")) && depth > 0) depth--;
                    words.Add(t);
                }
                if (words.Count == 0) continue;
                all.Add(new Tok { Kind = T.Line, Indent = indent, File = file, LineNo = start });
                all.AddRange(Expand(words, null));
            }
        }

        void Directive(List<Tok> all, Stack<bool> conditions, bool active)
        {
            var b = new StringBuilder();
            while (pos < text.Length && At(pos) != '\n')
            {
                if (At(pos) == '\\' && (At(pos + 1) == '\n' || At(pos + 1) == '\r' && At(pos + 2) == '\n'))
                {
                    pos += At(pos + 1) == '\r' ? 3 : 2; line++; b.Append(' ');
                    continue;
                }
                b.Append(At(pos++));
            }
            string all_text = b.ToString().Trim().Substring(1).Trim();
            int n = 0;
            while (n < all_text.Length && char.IsLetter(all_text[n])) n++;
            string word = all_text.Substring(0, n), rest = all_text.Substring(n).Trim();
            switch (word)
            {
                case "ifdef": conditions.Push(Macros.ContainsKey(FirstWord(rest))); return;
                case "ifndef": conditions.Push(!Macros.ContainsKey(FirstWord(rest))); return;
                case "if": conditions.Push(active && Condition(rest)); return;
                case "elif": if (conditions.Count > 0) { bool was = conditions.Pop(); conditions.Push(!was && Condition(rest)); } return;
                case "else": if (conditions.Count > 0) conditions.Push(!conditions.Pop()); return;
                case "endif": if (conditions.Count > 0) conditions.Pop(); return;
            }
            if (!active) return;
            if (word == "include")
            {
                string name = rest.Split('"').Length > 1 ? rest.Split('"')[1] : rest.Trim('<', '>');
                Include(name.Replace('\\', Path.DirectorySeparatorChar), all, file);
            }
            else if (word == "undef") Macros.Remove(FirstWord(rest));
            else if (word == "define")
            {
                string name = FirstWord(rest);
                if (name == "FILE_DIR") return;
                string body = rest.Substring(name.Length);
                var macro = new Macro();
                if (body.StartsWith("("))
                {
                    int end = body.IndexOf(')');
                    macro.Names = body.Substring(1, end - 1).Split(',').Select(p => p.Trim()).Where(p => p != "").ToList();
                    body = body.Substring(end + 1);
                }
                macro.Body = Part(body);
                Macros[name] = macro;
            }
        }

        bool Condition(string rest)
        {
            try
            {
                var words = Expand(Part(System.Text.RegularExpressions.Regex.Replace(rest, @"defined\s*\(?\s*(\w+)\s*\)?", m => Macros.ContainsKey(m.Groups[1].Value) ? "1" : "0")), null);
                return World.Truthy(new Parser(words).Whole().Eval(new Frame(null, null)));
            }
            catch (Exception) { return false; }
        }

        static string FirstWord(string s)
        {
            int n = 0;
            while (n < s.Length && (char.IsLetterOrDigit(s[n]) || s[n] == '_')) n++;
            return s.Substring(0, n);
        }

        // The words of a short text, in the same file.
        List<Tok> Part(string source)
        {
            string oldText = text; int oldPos = pos, oldLine = line;
            text = source; pos = 0;
            var words = new List<Tok>();
            for (Tok t = Next(true); t != null; t = Next(true)) words.Add(t);
            text = oldText; pos = oldPos; line = oldLine;
            return words;
        }

        List<Tok> Expand(List<Tok> words, HashSet<string> busy)
        {
            var result = new List<Tok>(words.Count);
            for (int i = 0; i < words.Count; i++)
            {
                Tok t = words[i];
                if (t.Kind == T.Str && t.Parts != null)
                {
                    for (int p = 0; p < t.Parts.Count; p++)
                        if (t.Parts[p] is List<Tok>)
                        {
                            var copy = new Tok { Kind = T.Str, Text = t.Text, File = t.File, LineNo = t.LineNo, Spaced = t.Spaced, Parts = t.Parts.Select(x => x is List<Tok> ? Expand((List<Tok>)x, busy) : x).ToList() };
                            t = copy;
                            break;
                        }
                    result.Add(t);
                    continue;
                }
                Macro macro;
                if (t.Kind != T.Id || !Macros.TryGetValue(t.Text, out macro) || busy != null && busy.Contains(t.Text)) { result.Add(t); continue; }
                var inner = new HashSet<string>(busy ?? new HashSet<string>()); inner.Add(t.Text);
                var body = macro.Body;
                if (macro.Names != null)
                {
                    if (i + 1 >= words.Count || !words[i + 1].Is("(")) { result.Add(t); continue; }
                    var given = new List<List<Tok>> { new List<Tok>() };
                    int depth = 0, k = i + 1;
                    for (; k < words.Count; k++)
                    {
                        Tok w = words[k];
                        if (w.Is("(") || w.Is("[")) { if (depth++ == 0) continue; }
                        else if (w.Is(")") || w.Is("]")) { if (--depth == 0) break; }
                        else if (w.Is(",") && depth == 1) { given.Add(new List<Tok>()); continue; }
                        given[given.Count - 1].Add(w);
                    }
                    i = k;
                    var filled = new List<Tok>();
                    foreach (Tok w in body)
                    {
                        int index = w.Kind == T.Id ? macro.Names.IndexOf(w.Text) : -1;
                        if (index >= 0) { if (index < given.Count) filled.AddRange(Expand(given[index], busy)); }
                        else filled.Add(w);
                    }
                    body = filled;
                }
                foreach (Tok w in Expand(body, inner))
                    result.Add(new Tok { Kind = w.Kind, Text = w.Text, Number = w.Number, Parts = w.Parts, Spaced = w.Spaced, File = t.File, LineNo = t.LineNo });
            }
            return result;
        }

        // The next word, or null at the end of the line.
        Tok Next(bool acrossLines)
        {
            bool spaced = false;
            while (true)
            {
                char c = At(pos);
                if (pos >= text.Length) return null;
                if (c == ' ' || c == '\t' || c == '\r') { pos++; spaced = true; }
                else if (c == '\n')
                {
                    pos++; line++;
                    if (!acrossLines) return null;
                    spaced = true;
                }
                else if (c == '\\' && (At(pos + 1) == '\n' || At(pos + 1) == '\r')) { pos += At(pos + 1) == '\r' ? 3 : 2; line++; spaced = true; }
                else if (c == '/' && At(pos + 1) == '/') { while (pos < text.Length && At(pos) != '\n') pos++; }
                else if (c == '/' && At(pos + 1) == '*')
                {
                    int depth = 1; pos += 2;
                    while (pos < text.Length && depth > 0)
                    {
                        if (At(pos) == '/' && At(pos + 1) == '*') { depth++; pos += 2; }
                        else if (At(pos) == '*' && At(pos + 1) == '/') { depth--; pos += 2; }
                        else { if (At(pos) == '\n') line++; pos++; }
                    }
                    spaced = true;
                }
                else break;
            }
            var t = new Tok { File = file, LineNo = line, Spaced = spaced };
            char ch = At(pos);
            if (char.IsLetter(ch) || ch == '_')
            {
                int s = pos;
                while (char.IsLetterOrDigit(At(pos)) || At(pos) == '_') pos++;
                t.Kind = T.Id; t.Text = text.Substring(s, pos - s);
                return t;
            }
            if (char.IsDigit(ch) || ch == '.' && char.IsDigit(At(pos + 1)))
            {
                int s = pos;
                t.Kind = T.Num;
                if (ch == '0' && (At(pos + 1) == 'x' || At(pos + 1) == 'X'))
                {
                    pos += 2;
                    while (Uri.IsHexDigit(At(pos))) pos++;
                    t.Number = Convert.ToInt64(text.Substring(s + 2, pos - s - 2), 16);
                    return t;
                }
                while (char.IsDigit(At(pos))) pos++;
                if (At(pos) == '.' && At(pos + 1) != '.') { pos++; while (char.IsDigit(At(pos))) pos++; }
                if ((At(pos) == 'e' || At(pos) == 'E') && (char.IsDigit(At(pos + 1)) || (At(pos + 1) == '-' || At(pos + 1) == '+') && char.IsDigit(At(pos + 2))))
                {
                    pos += 2;
                    while (char.IsDigit(At(pos))) pos++;
                }
                t.Number = (float)double.Parse(text.Substring(s, pos - s), CultureInfo.InvariantCulture);
                return t;
            }
            if (ch == '\'')
            {
                int end = text.IndexOf('\'', pos + 1);
                if (end < 0) throw new DmError(t.Place + " has a file name without an end");
                t.Kind = T.Res; t.Text = text.Substring(pos + 1, end - pos - 1).Replace('\\', '/');
                pos = end + 1;
                return t;
            }
            if (ch == '@' && (At(pos + 1) == '"' || At(pos + 1) == '{' && At(pos + 2) == '"'))
            {
                bool isLong = At(pos + 1) == '{';
                pos += isLong ? 3 : 2;
                int end = text.IndexOf(isLong ? "\"}" : "\"", pos, StringComparison.Ordinal);
                if (end < 0) throw new DmError(t.Place + " has a text without an end");
                t.Kind = T.Str; t.Text = text.Substring(pos, end - pos);
                line += t.Text.Count(x => x == '\n');
                pos = end + (isLong ? 2 : 1);
                return t;
            }
            if (ch == '"' || ch == '{' && At(pos + 1) == '"') { ReadString(t, ch == '{'); return t; }
            foreach (string op in Ops)
                if (string.CompareOrdinal(text, pos, op, 0, op.Length) == 0)
                {
                    t.Kind = T.Op; t.Text = op; pos += op.Length;
                    return t;
                }
            t.Kind = T.Op; t.Text = ch.ToString(); pos++;
            return t;
        }

        void ReadString(Tok t, bool isLong)
        {
            t.Kind = T.Str;
            pos += isLong ? 2 : 1;
            var parts = new List<object>();
            var b = new StringBuilder();
            while (true)
            {
                if (pos >= text.Length) throw new DmError(t.Place + " has a text without an end");
                char c = At(pos);
                if (c == '"' && (!isLong || At(pos + 1) == '}')) { pos += isLong ? 2 : 1; break; }
                if (c == '\n') { if (!isLong) throw new DmError(t.Place + " has a text without an end"); line++; }
                if (c == '\\')
                {
                    char n = At(pos + 1);
                    if (n == '\r' || n == '\n')
                    {
                        pos += n == '\r' ? 3 : 2; line++;
                        while (At(pos) == ' ' || At(pos) == '\t') pos++;
                        continue;
                    }
                    if (char.IsLetter(n))
                    {
                        int s = pos + 1, e = s;
                        while (char.IsLetter(At(e))) e++;
                        string word = text.Substring(s, e - s);
                        if (new[] { "the", "The", "a", "A", "an", "An", "improper", "proper", "himself", "herself", "his", "her", "he", "she", "him", "th", "s", "icon", "ref", "roman", "Roman", "black", "red", "blue", "green", "bold", "italic" }.Contains(word)) { pos = e; continue; }
                        if (n == 'n') b.Append('\n'); else if (n == 't') b.Append('\t'); else b.Append(n);
                        pos += 2;
                        continue;
                    }
                    b.Append(n); pos += 2;
                    continue;
                }
                if (c == '[')
                {
                    pos++;
                    var inner = new List<Tok>();
                    int depth = 0;
                    while (true)
                    {
                        Tok w = Next(true);
                        if (w == null) throw new DmError(t.Place + " has a [ without an end");
                        if (w.Is("[") || w.Is("?[")) depth++;
                        else if (w.Is("]") && depth-- == 0) break;
                        inner.Add(w);
                    }
                    parts.Add(b.ToString()); b.Clear();
                    parts.Add(inner);
                    continue;
                }
                b.Append(c); pos++;
            }
            if (parts.Count == 0) { t.Text = b.ToString(); return; }
            parts.Add(b.ToString());
            t.Text = ""; t.Parts = parts;
        }
    }

    // ==== Lines and what is indented below them

    public class Node
    {
        public List<Tok> Words = new List<Tok>();
        public List<Node> Kids = new List<Node>();
        public string Place = "";

        public static Node Tree(List<Tok> all)
        {
            var root = new Node();
            var nodes = new Stack<Node>(); var indents = new Stack<int>(); var fences = new Stack<int>();
            nodes.Push(root); indents.Push(-1);
            Node current = null; int depth = 0;
            foreach (Tok t in all)
            {
                if (t.Kind == T.Line)
                {
                    int floor = fences.Count > 0 ? fences.Peek() : 1;
                    while (nodes.Count > floor && indents.Peek() >= t.Indent) { nodes.Pop(); indents.Pop(); }
                    current = Add(nodes.Peek(), t.Place);
                    nodes.Push(current); indents.Push(t.Indent);
                    depth = 0;
                    continue;
                }
                if (t.Is("(") || t.Is("[") || t.Is("?[")) depth++;
                else if (t.Is(")") || t.Is("]")) depth--;
                if (depth == 0 && t.Is("{"))
                {
                    fences.Push(nodes.Count);
                    current = null;
                    continue;
                }
                if (depth == 0 && t.Is("}") && fences.Count > 0)
                {
                    int count = fences.Pop();
                    while (nodes.Count > count) { nodes.Pop(); indents.Pop(); }
                    current = null;
                    // What follows on the same line belongs beside the owner of the braces.
                    if (nodes.Count > 1) { int indent = indents.Peek(); nodes.Pop(); indents.Pop(); nodes.Push(new Node()); indents.Push(indent); }
                    continue;
                }
                if (depth == 0 && t.Is(";"))
                {
                    current = null;
                    continue;
                }
                if (current == null)
                {
                    int floor = fences.Count > 0 ? fences.Peek() : 1, indent = nodes.Count > floor ? indents.Peek() : 1000;
                    if (nodes.Count > floor) { nodes.Pop(); indents.Pop(); }
                    current = Add(nodes.Peek(), t.Place);
                    nodes.Push(current); indents.Push(indent);
                }
                current.Words.Add(t);
            }
            return root;
        }

        static Node Add(Node parent, string place)
        {
            var node = new Node { Place = place };
            parent.Kids.Add(node);
            return node;
        }
    }

    // ==== Types

    public class PathVal
    {
        public readonly string Path;
        static readonly Dictionary<string, PathVal> all = new Dictionary<string, PathVal>();
        PathVal(string path) { Path = path; }
        public static PathVal Of(string path)
        {
            lock (all)
            {
                PathVal value;
                if (!all.TryGetValue(path, out value)) all[path] = value = new PathVal(path);
                return value;
            }
        }
        public override string ToString() { return Path; }
    }

    public class Res
    {
        public string Name;
        public override bool Equals(object other) { return other is Res && string.Equals(((Res)other).Name, Name, StringComparison.OrdinalIgnoreCase); }
        public override int GetHashCode() { return Name.ToLowerInvariant().GetHashCode(); }
        public override string ToString() { return Name; }
    }

    public class VarDecl
    {
        public string Name, Type = "";
        public bool IsNew, IsStatic;
        public Expr Init;
        // Known at once, the same for everything of the type.
        public bool IsFixed;
        public object Value;
    }

    public class Param { public string Name, Type = ""; public Expr Default; }

    public class ProcDef
    {
        public string Name;
        public TypeDef Owner;
        public List<Param> Params = new List<Param>();
        public Node Body;
        public ProcDef Earlier;
        public Stmt Code;
        public string Broken;
        // What ..() calls.
        public ProcDef Super { get { return Earlier ?? (Owner.Parent != null ? Owner.Parent.FindProc(Name) : null); } }
    }

    public class TypeDef
    {
        public string Path;
        public TypeDef Parent;
        public string GivenParent;
        public readonly Dictionary<string, VarDecl> Vars = new Dictionary<string, VarDecl>();
        public readonly Dictionary<string, ProcDef> Procs = new Dictionary<string, ProcDef>();
        Dictionary<string, VarDecl> allVars;
        readonly Dictionary<string, ProcDef> found = new Dictionary<string, ProcDef>();
        List<VarDecl> made;

        public ProcDef FindProc(string name)
        {
            ProcDef proc;
            if (found.TryGetValue(name, out proc)) return proc;
            if (!Procs.TryGetValue(name, out proc) && Parent != null) proc = Parent.FindProc(name);
            found[name] = proc;
            return proc;
        }

        public Dictionary<string, VarDecl> AllVars
        {
            get
            {
                if (allVars != null) return allVars;
                allVars = Parent != null ? new Dictionary<string, VarDecl>(Parent.AllVars) : new Dictionary<string, VarDecl>();
                foreach (var own in Vars.Values)
                {
                    VarDecl before;
                    allVars.TryGetValue(own.Name, out before);
                    var merged = own;
                    if (!own.IsNew && before != null)
                        merged = new VarDecl { Name = own.Name, Type = before.Type, IsStatic = before.IsStatic, Init = own.Init, IsNew = true };
                    if (merged.Init == null) merged.IsFixed = true;
                    else
                    {
                        if (merged.Init is NewE) ((NewE)merged.Init).Hint = merged.Type;
                        if (merged.Init.IsFixed) { merged.IsFixed = true; merged.Value = merged.Init.Eval(new Frame(null, null)); }
                    }
                    allVars[own.Name] = merged;
                }
                return allVars;
            }
        }

        // The variables that need a value of their own in every single object.
        public List<VarDecl> Made { get { return made ?? (made = AllVars.Values.Where(v => !v.IsFixed && !v.IsStatic).ToList()); } }

        public bool IsA(TypeDef other)
        {
            for (var t = this; t != null; t = t.Parent) if (t == other) return true;
            return false;
        }
    }

    public class Program
    {
        public readonly Dictionary<string, TypeDef> Types = new Dictionary<string, TypeDef>();
        // Variables and procs that belong to nothing.
        public readonly TypeDef Global = new TypeDef { Path = "" };
        public readonly List<string> Notes = new List<string>();
        public List<string> Files;
        public Lexer Lexer;

        public static Program Read(string dme)
        {
            var program = new Program();
            var lexer = program.Lexer = new Lexer();
            var words = lexer.ReadText(Prelude.Text, "BYOND");
            words.AddRange(lexer.ReadProject(dme));
            program.Files = lexer.Files;
            foreach (Node node in Node.Tree(words).Kids) program.Define(node, new List<string>());
            program.Link();
            return program;
        }

        public TypeDef Type(string path) { TypeDef t; Types.TryGetValue(path, out t); return t; }

        TypeDef Need(string path)
        {
            if (path == "" || path == "/") return Global;
            TypeDef type;
            if (Types.TryGetValue(path, out type)) return type;
            Types[path] = type = new TypeDef { Path = path };
            int cut = path.LastIndexOf('/');
            if (cut > 0) Need(path.Substring(0, cut));
            return type;
        }

        void Link()
        {
            foreach (var type in Types.Values.ToList())
            {
                string parent = type.GivenParent;
                if (parent == null)
                {
                    int cut = type.Path.LastIndexOf('/');
                    if (cut > 0) parent = type.Path.Substring(0, cut);
                    else if (type.Path == "/obj" || type.Path == "/mob") parent = "/atom/movable";
                    else if (type.Path == "/turf" || type.Path == "/area") parent = "/atom";
                    else if (type.Path != "/datum" && type.Path != "/world" && type.Path != "/list" && type.Path != "/client") parent = "/datum";
                }
                if (parent != null) type.Parent = Type(parent) ?? Need(parent);
            }
            foreach (var type in Types.Values)
            {
                int steps = 0;
                for (var t = type; t != null; t = t.Parent) if (++steps > 200) throw new DmError(type.Path + " is its own parent");
            }
        }

        void Define(Node node, List<string> context)
        {
            try { DefineOne(node, context); }
            catch (DmError e) { Notes.Add(node.Place + ": " + e.Message); }
        }

        static string PathOf(IEnumerable<string> parts) { return string.Concat(parts.Select(p => "/" + p)); }

        void DefineOne(Node node, List<string> context)
        {
            var words = node.Words;
            if (words.Count == 0) { foreach (Node kid in node.Kids) Define(kid, context); return; }
            int i = 0;
            var path = new List<string>(context);
            if (words[i].Is("/")) i++;
            while (i < words.Count && words[i].Kind == T.Id)
            {
                path.Add(words[i++].Text);
                if (i < words.Count && words[i].Is("/")) i++; else break;
            }
            Tok next = i < words.Count ? words[i] : null;
            if (path.Contains("operator")) return;
            if (next != null && next.Is("(") && !path.Contains("var"))
            {
                DefineProc(node, path, i);
                return;
            }
            int at = path.IndexOf("var");
            if (at >= 0)
            {
                if (next == null && node.Kids.Count > 0 || at == path.Count - 1 && next == null)
                {
                    foreach (Node kid in node.Kids) Define(kid, path);
                    return;
                }
                var owner = Need(PathOf(path.Take(at)));
                foreach (var decl in new Parser(words, i).VarList(path.Skip(at + 1).ToList()))
                {
                    decl.IsNew = true;
                    if (owner == Global) decl.IsStatic = true;
                    owner.Vars[decl.Name] = decl;
                }
                return;
            }
            if (next != null && next.Is("="))
            {
                var owner = Need(PathOf(path.Take(path.Count - 1)));
                string name = path[path.Count - 1];
                Expr value = new Parser(words, i + 1).Whole();
                if (name == "parent_type")
                {
                    if (value is ConstE && ((ConstE)value).Value is PathVal) owner.GivenParent = ((PathVal)((ConstE)value).Value).Path;
                    return;
                }
                VarDecl own;
                // A later file may set the value of something declared in the same type.
                if (owner.Vars.TryGetValue(name, out own)) own.Init = value;
                else owner.Vars[name] = new VarDecl { Name = name, Init = value, IsStatic = owner == Global };
                return;
            }
            if (next != null) throw new DmError("not understood");
            if (path.Count > 0 && path[path.Count - 1] != "proc" && path[path.Count - 1] != "verb") Need(PathOf(path));
            foreach (Node kid in node.Kids) Define(kid, path);
        }

        void DefineProc(Node node, List<string> path, int at)
        {
            var proc = new ProcDef { Name = path[path.Count - 1] };
            path.RemoveAt(path.Count - 1);
            if (path.Count > 0 && (path[path.Count - 1] == "proc" || path[path.Count - 1] == "verb")) path.RemoveAt(path.Count - 1);
            proc.Owner = Need(PathOf(path));
            var parser = new Parser(node.Words, at);
            proc.Params = parser.ParamList();
            proc.Body = new Node { Place = node.Place, Kids = node.Kids };
            if (parser.Pos < node.Words.Count)
            {
                proc.Body = new Node { Place = node.Place };
                proc.Body.Kids.Add(new Node { Place = node.Place, Words = node.Words.Skip(parser.Pos).ToList(), Kids = node.Kids });
            }
            proc.Owner.Procs.TryGetValue(proc.Name, out proc.Earlier);
            proc.Owner.Procs[proc.Name] = proc;
        }
    }

    // ==== Sentences

    public class Parser
    {
        readonly List<Tok> words;
        public int Pos;
        int inTernary;

        public Parser(List<Tok> words, int pos = 0) { this.words = words; Pos = pos; }

        Tok Now { get { return Pos < words.Count ? words[Pos] : null; } }
        bool Is(string op) { return Pos < words.Count && words[Pos].Is(op); }
        bool IsId(string id) { return Pos < words.Count && words[Pos].IsId(id); }
        bool Take(string op) { if (!Is(op)) return false; Pos++; return true; }
        void Need(string op) { if (!Take(op)) throw Wrong(); }
        DmError Wrong() { return new DmError(Now == null ? "unexpected end of the line" : "unexpected " + (Now.Text ?? Now.Number.ToString(CultureInfo.InvariantCulture))); }

        public Expr Whole()
        {
            Expr e = Expression();
            if (Now != null) throw Wrong();
            return e;
        }

        public Expr Expression()
        {
            Expr e = Assignment();
            while (IsId("in")) { Pos++; e = new InE { Item = e, List = Assignment() }; }
            return e;
        }

        static readonly HashSet<string> assigning = new HashSet<string> { "=", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<=", ">>=", "&&=", "||=", "**=", "%%=" };

        Expr Assignment()
        {
            Expr left = Ternary();
            if (Now != null && Now.Kind == T.Op && assigning.Contains(Now.Text))
            {
                string op = words[Pos++].Text;
                Expr right = Assignment();
                if (right is NewE && ((NewE)right).What == null && ((NewE)right).Hint == null) ((NewE)right).HintFrom = left;
                return new AssignE { Left = left, Right = right, Op = op.Substring(0, op.Length - 1) };
            }
            return left;
        }

        Expr Ternary()
        {
            Expr e = Binary(0);
            if (!Take("?")) return e;
            inTernary++;
            Expr yes = Is(":") ? new ConstE(null) : Assignment();
            inTernary--;
            Expr no = Take(":") ? Ternary() : new ConstE(null);
            return new TernaryE { If = e, Yes = yes, No = no };
        }

        static readonly string[][] levels = {
            new[] { "||" }, new[] { "&&" }, new[] { "|" }, new[] { "^" }, new[] { "&" }, new[] { "==", "!=", "<>", "~=", "~!" },
            new[] { "<<", ">>" }, new[] { "<", "<=", ">", ">=" }, new[] { "+", "-" }, new[] { "*", "/", "%", "%%" }, new[] { "**" } };

        Expr Binary(int level)
        {
            if (level == levels.Length) return Unary();
            Expr left = Binary(level + 1);
            while (Now != null && Now.Kind == T.Op && Array.IndexOf(levels[level], Now.Text) >= 0)
            {
                string op = words[Pos++].Text;
                Expr right = Binary(level + 1);
                left = op == "&&" || op == "||" ? (Expr)new LogicE { Left = left, Right = right, IsAnd = op == "&&" } : new BinaryE { Left = left, Right = right, Op = op };
            }
            return left;
        }

        Expr Unary()
        {
            if (Now != null && Now.Kind == T.Op)
            {
                string op = Now.Text;
                if (op == "!" || op == "-" || op == "~") { Pos++; return new UnaryE { Of = Unary(), Op = op }; }
                if (op == "+") { Pos++; return Unary(); }
                if (op == "++" || op == "--") { Pos++; return new StepE { Of = Unary(), By = op == "++" ? 1 : -1, First = true }; }
            }
            Expr e = Postfix(Primary());
            if (Is("++") || Is("--")) return new StepE { Of = e, By = words[Pos++].Is("++") ? 1 : -1 };
            return e;
        }

        Expr Postfix(Expr e)
        {
            while (Now != null && Now.Kind == T.Op)
            {
                bool hasName = Pos + 1 < words.Count && words[Pos + 1].Kind == T.Id;
                if ((Is(".") || Is("?.")) && hasName || Is(":") && inTernary == 0 && hasName && !Now.Spaced && !words[Pos + 1].Spaced)
                {
                    bool safe = Is("?.");
                    string name = words[Pos + 1].Text;
                    Pos += 2;
                    if (Is("(")) e = new CallE { On = e, Name = name, Args = Args(), Safe = safe };
                    else e = new MemberE { Of = e, Name = name, Safe = safe };
                }
                else if (Is("[") || Is("?["))
                {
                    Pos++;
                    int before = inTernary; inTernary = 0;
                    e = new IndexE { Of = e, At = Expression() };
                    inTernary = before;
                    Need("]");
                }
                else break;
            }
            return e;
        }

        public List<Arg> Args()
        {
            var args = new List<Arg>();
            Need("(");
            int before = inTernary; inTernary = 0;
            while (!Is(")"))
            {
                if (Take(",") || Take(";")) { if (Is(",")) args.Add(new Arg { Value = new ConstE(null) }); continue; }
                Expr e = Ternary();
                if (IsId("in")) { Pos++; e = new InE { Item = e, List = Ternary() }; }
                if (Take("=")) args.Add(new Arg { Key = e, Value = Ternary() });
                else args.Add(new Arg { Value = e });
                if (IsId("as")) { Pos++; while (Now != null && !Is(",") && !Is(")")) Pos++; }
                if (!Is(",") && !Is(")") && !Is(";")) throw Wrong();
            }
            Pos++;
            inTernary = before;
            return args;
        }

        public string PathHere()
        {
            var b = new StringBuilder();
            while (Is("/") && Pos + 1 < words.Count && words[Pos + 1].Kind == T.Id) { b.Append('/').Append(words[Pos + 1].Text); Pos += 2; }
            if (b.Length == 0) throw Wrong();
            return b.ToString();
        }

        Expr Primary()
        {
            Tok t = Now;
            if (t == null) throw Wrong();
            if (t.Kind == T.Num) { Pos++; return new ConstE(t.Number); }
            if (t.Kind == T.Res) { Pos++; return new ConstE(new Res { Name = t.Text }); }
            if (t.Kind == T.Str)
            {
                Pos++;
                if (t.Parts == null) return new ConstE(t.Text);
                return new TextE { Parts = t.Parts.Select(p => p is string ? (Expr)new ConstE(p) : ((List<Tok>)p).Count == 0 ? new ConstE("") : new Parser((List<Tok>)p).Whole()).ToList() };
            }
            if (t.Is("(")) {
                Pos++;
                int before = inTernary; inTernary = 0;
                Expr e = Expression();
                inTernary = before;
                Need(")");
                return e;
            }
            if (t.Is("/")) return new ConstE(PathVal.Of(PathHere()));
            if (t.Is("..")) { Pos++; if (!Is("(")) throw Wrong(); return new SuperE { Args = Args() }; }
            if (t.Is(".")) { Pos++; if (Is("(")) throw new DmError("a proc that calls itself with .()"); return new NameE { Name = "." }; }
            if (t.Kind != T.Id) throw Wrong();
            Pos++;
            if (t.Text == "null") return new ConstE(null);
            if (t.Text == "new")
            {
                var made = new NewE { Place = t.Place };
                if (Is("/")) made.What = new ConstE(PathVal.Of(PathHere()));
                else if (Now != null && Now.Kind == T.Id && !IsId("in"))
                {
                    made.What = new NameE { Name = words[Pos++].Text };
                    while (Is(".") && Pos + 1 < words.Count && words[Pos + 1].Kind == T.Id) { made.What = new MemberE { Of = made.What, Name = words[Pos + 1].Text }; Pos += 2; }
                }
                made.Args = Is("(") ? Args() : new List<Arg>();
                return made;
            }
            if (Is("("))
            {
                var args = Args();
                if (t.Text == "list") return new ListE { Args = args };
                if (t.Text == "call") throw new DmError("call() is not known here");
                if (t.Text == "locate")
                {
                    var e = new LocateE { Args = args };
                    if (IsId("in")) { Pos++; e.In = Binary(0); }
                    return e;
                }
                if (IsId("as")) { Pos++; while (Now != null && (Now.Kind == T.Id && !IsId("in") || Is("|"))) Pos++; }
                return new CallE { Name = t.Text, Args = args, Place = t.Place };
            }
            return new NameE { Name = t.Text };
        }

        // ---- Variables

        // `parts` are the names after "var" until here, the last one is the variable.
        public List<VarDecl> VarList(List<string> parts)
        {
            var result = new List<VarDecl>();
            while (true)
            {
                var decl = new VarDecl { Name = parts[parts.Count - 1] };
                foreach (string part in parts.Take(parts.Count - 1))
                {
                    if (part == "static" || part == "global") decl.IsStatic = true;
                    else if (part != "tmp" && part != "const" && part != "final") decl.Type += "/" + part;
                }
                Expr size = null;
                while (Take("[")) { decl.Type = "/list"; if (!Is("]")) size = Expression(); Need("]"); }
                if (size != null) decl.Init = new NewE { What = new ConstE(PathVal.Of("/list")), Args = new List<Arg> { new Arg { Value = size } } };
                if (Take("=")) decl.Init = Assignment();
                if (decl.Init is NewE) ((NewE)decl.Init).Hint = decl.Type;
                if (decl.Init is LocateE) ((LocateE)decl.Init).Hint = decl.Type;
                if (IsId("as")) { Pos++; while (Now != null && !Is(",") && !IsId("in")) Pos++; }
                if (IsId("in")) { Pos++; Assignment(); }
                result.Add(decl);
                if (!Take(",")) break;
                parts = new List<string>(parts.Take(parts.Count - 1));
                while (Now != null && Now.Kind == T.Id) { parts.Add(words[Pos++].Text); if (!Take("/")) break; }
            }
            if (Now != null) throw Wrong();
            return result;
        }

        public List<Param> ParamList()
        {
            var result = new List<Param>();
            Need("(");
            while (!Take(")"))
            {
                if (Take(",")) continue;
                if (Is("...")) { Pos++; continue; }
                var param = new Param();
                Take("/");
                var parts = new List<string>();
                while (Now != null && Now.Kind == T.Id) { parts.Add(words[Pos++].Text); if (!Take("/")) break; }
                if (parts.Count > 0 && parts[0] == "var") parts.RemoveAt(0);
                if (parts.Count == 0) throw Wrong();
                param.Name = parts[parts.Count - 1];
                param.Type = string.Concat(parts.Take(parts.Count - 1).Where(p => p != "tmp").Select(p => "/" + p));
                while (Take("[")) { param.Type = "/list"; if (!Is("]")) Expression(); Need("]"); }
                if (Take("=")) param.Default = Ternary();
                while (Now != null && !Is(",") && !Is(")")) { if (Is("(")) Args(); else Pos++; }
                result.Add(param);
            }
            return result;
        }

        // ---- What a proc does

        public static Stmt Block(List<Node> nodes)
        {
            var block = new BlockS();
            for (int i = 0; i < nodes.Count; i++)
            {
                if (nodes[i].Words.Count == 0) { block.All.Add(Block(nodes[i].Kids)); continue; }
                try { block.All.Add(One(nodes, ref i)); }
                catch (DmError e)
                {
                    if (e.Message.Contains(".dm:")) throw;
                    throw new DmError(nodes[Math.Min(i, nodes.Count - 1)].Place + ": " + e.Message);
                }
            }
            return block;
        }

        static Stmt One(List<Node> nodes, ref int i)
        {
            Node node = nodes[i];
            var p = new Parser(node.Words);
            Stmt made = p.Statement(node, nodes, ref i);
            if (made.Place == null) made.Place = node.Place;
            return made;
        }

        // What stands behind an if() on the same line, or what is indented below it.
        Stmt Inner(Node node)
        {
            if (Now == null) return Block(node.Kids);
            return Block(new List<Node> { new Node { Place = node.Place, Words = words.Skip(Pos).ToList(), Kids = node.Kids } });
        }

        Stmt Statement(Node node, List<Node> nodes, ref int i)
        {
            Tok t = Now;
            if (t.Is("/") && Pos + 1 < words.Count && words[Pos + 1].IsId("var")) { Pos++; t = Now; }
            if (t.Kind == T.Id)
            {
                bool hasParens = Pos + 1 < words.Count && words[Pos + 1].Is("(");
                switch (t.Text)
                {
                    case "var": return Variables(node);
                    case "if":
                    {
                        Pos++; Need("(");
                        var s = new IfS { If = Expression() };
                        Need(")");
                        s.Yes = Inner(node);
                        if (i + 1 < nodes.Count && nodes[i + 1].Words.Count > 0 && nodes[i + 1].Words[0].IsId("else"))
                        {
                            Node other = nodes[++i];
                            var rest = new Node { Place = other.Place, Words = other.Words.Skip(1).ToList(), Kids = other.Kids };
                            if (rest.Words.Count == 0) s.No = Block(rest.Kids);
                            else
                            {
                                // else if(): the following else belongs to it.
                                var chain = new List<Node> { rest };
                                while (rest.Words[0].IsId("if") && i + 1 < nodes.Count && nodes[i + 1].Words.Count > 0 && nodes[i + 1].Words[0].IsId("else"))
                                {
                                    chain.Add(nodes[++i]);
                                    if (nodes[i].Words.Count < 2 || !nodes[i].Words[1].IsId("if")) break;
                                }
                                s.No = Block(chain);
                            }
                        }
                        return s;
                    }
                    case "else": throw new DmError("else without if");
                    case "for": return For(node);
                    case "while":
                    {
                        Pos++; Need("(");
                        var s = new WhileS { If = Expression() };
                        Need(")");
                        s.Do = Inner(node);
                        return s;
                    }
                    case "do":
                    {
                        Pos++;
                        var s = new WhileS { Do = Inner(node), AtLeastOnce = true };
                        if (++i >= nodes.Count) throw new DmError("do without while");
                        var p = new Parser(nodes[i].Words);
                        if (!p.IsId("while")) throw new DmError("do without while");
                        p.Pos++;
                        s.If = p.Whole();
                        return s;
                    }
                    case "switch":
                    {
                        Pos++; Need("(");
                        var s = new SwitchS { On = Expression() };
                        Need(")");
                        foreach (Node kid in node.Kids)
                        {
                            var p = new Parser(kid.Words);
                            if (p.IsId("else")) { p.Pos++; s.Else = p.Inner(kid); continue; }
                            if (!p.IsId("if")) throw p.Wrong();
                            p.Pos++; p.Need("(");
                            var one = new SwitchS.Case();
                            while (!p.Take(")"))
                            {
                                if (p.Take(",")) continue;
                                Expr low = p.Ternary(), high = null;
                                if (p.IsId("to")) { p.Pos++; high = p.Ternary(); }
                                one.Values.Add(Tuple.Create(low, high));
                            }
                            one.Do = p.Inner(kid);
                            s.Cases.Add(one);
                        }
                        return s;
                    }
                    case "return": Pos++; return new ReturnS { Value = Now == null ? null : Whole() };
                    case "break": if (words.Count > Pos + 1) throw new DmError("break with a name"); return new FlowS { What = Flow.Break };
                    case "continue": if (words.Count > Pos + 1) throw new DmError("continue with a name"); return new FlowS { What = Flow.Continue };
                    case "set": return new BlockS();
                    case "goto": throw new DmError("goto is not known here");
                    case "del":
                    {
                        Pos++;
                        return new DelS { What = Whole() };
                    }
                    case "spawn":
                    {
                        Pos++;
                        var s = new SpawnS();
                        if (Is("(")) { var args = Args(); if (args.Count > 0) s.Delay = args[0].Value; }
                        s.Do = Inner(node);
                        return s;
                    }
                    case "try":
                    {
                        Pos++;
                        var s = new TryS { Do = Inner(node) };
                        if (i + 1 < nodes.Count && nodes[i + 1].Words.Count > 0 && nodes[i + 1].Words[0].IsId("catch"))
                        {
                            Node other = nodes[++i];
                            var p = new Parser(other.Words, 1);
                            if (p.Is("(")) { while (!p.Is(")")) { if (p.Now.Kind == T.Id) s.Name = p.Now.Text; p.Pos++; } p.Pos++; }
                            s.Catch = p.Inner(other);
                        }
                        return s;
                    }
                    case "throw": Pos++; Whole(); return new ThrowS();
                }
            }
            if (node.Kids.Count > 0) throw new DmError("something is indented too far");
            return new ExprS { Value = Whole() };
        }

        List<string> VarParts()
        {
            Pos++;
            var parts = new List<string>();
            while (Take("/")) { if (Now == null || Now.Kind != T.Id) throw Wrong(); parts.Add(words[Pos++].Text); }
            return parts;
        }

        Stmt Variables(Node node)
        {
            var parts = VarParts();
            var s = new VarS();
            if (Now == null && node.Kids.Count > 0)
            {
                foreach (Node kid in node.Kids)
                {
                    var p = new Parser(kid.Words);
                    var all = new List<string>(parts);
                    p.Take("/");
                    while (p.Now != null && p.Now.Kind == T.Id) { all.Add(p.words[p.Pos++].Text); if (!p.Take("/")) break; }
                    s.All.AddRange(p.VarList(all));
                }
            }
            else s.All.AddRange(VarList(parts));
            return s;
        }

        Stmt For(Node node)
        {
            Pos++;
            if (!Is("(")) throw Wrong();
            int start = Pos + 1, depth = 0, end = Pos;
            var cuts = new List<int>();
            int split = -1;
            for (; end < words.Count; end++)
            {
                Tok w = words[end];
                if (w.Is("(") || w.Is("[") || w.Is("?[")) depth++;
                else if (w.Is(")") || w.Is("]")) { if (--depth == 0) break; }
                else if (depth == 1 && (w.Is(",") || w.Is(";"))) cuts.Add(end);
                else if (depth == 1 && w.IsId("in") && split < 0) split = end;
            }
            if (end >= words.Count) throw new DmError("for() without an end");
            Pos = end + 1;
            Stmt body = Inner(node);
            var inside = words.GetRange(start, end - start);
            if (cuts.Count == 0 && inside.Count > 0)
            {
                var s = new ForS { Do = body };
                var p = new Parser(inside);
                if (p.Is("/")) p.Pos++;
                if (p.IsId("var"))
                {
                    var parts = p.VarParts();
                    s.IsNew = true;
                    s.Name = parts[parts.Count - 1];
                    s.Type = string.Concat(parts.Take(parts.Count - 1).Select(x => "/" + x));
                }
                else if (inside[p.Pos].Kind == T.Id) s.Name = inside[p.Pos++].Text;
                else throw p.Wrong();
                if (p.IsId("as")) { while (p.Now != null && !p.IsId("in")) { if (p.IsId("anything")) s.Type = ""; p.Pos++; } }
                Expr first = null;
                if (p.Take("=")) first = p.Ternary();
                else if (p.IsId("in")) { p.Pos++; first = p.Ternary(); }
                else if (p.Now != null) throw p.Wrong();
                s.In = first;
                if (p.IsId("to"))
                {
                    p.Pos++;
                    s.To = p.Ternary();
                    if (p.IsId("step")) { p.Pos++; s.Step = p.Ternary(); }
                }
                if (p.Now != null) throw p.Wrong();
                return s;
            }
            var pieces = new List<List<Tok>>();
            int from = start;
            foreach (int cut in cuts) { pieces.Add(words.GetRange(from, cut - from)); from = cut + 1; }
            pieces.Add(words.GetRange(from, end - from));
            var loop = new WhileS { Do = body, If = new ConstE(1.0) };
            var block = new BlockS();
            if (pieces[0].Count > 0) block.All.Add(Block(new List<Node> { new Node { Place = node.Place, Words = pieces[0] } }));
            if (pieces.Count > 1 && pieces[1].Count > 0) loop.If = new Parser(pieces[1]).Whole();
            if (pieces.Count > 2 && pieces[2].Count > 0) loop.After = Block(new List<Node> { new Node { Place = node.Place, Words = pieces[2] } });
            loop.Place = node.Place;
            block.All.Add(loop);
            return block;
        }
    }
}
