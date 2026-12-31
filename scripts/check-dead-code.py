#!/usr/bin/env python3
"""Finds code of src/ that nothing reaches. Stdlib only, no compiler, about ten seconds.

  python3 -I scripts/check-dead-code.py              the check: fails on what KEPT does not name
  python3 -I scripts/check-dead-code.py --list       every finding, also the kinds that prove nothing
  python3 -I scripts/check-dead-code.py --self-test

The compiler's roots are ROOTS and every program of scripts/. From there it follows names: a
definition is reached when a reached statement names it, in its own file or through an import, so a
chain or a cycle of definitions that only name each other is found too. A method is reached when its
type is and some reached code says `.name`; a trait's methods are reached with their type. It reads
names, not types: where two things share a name, both count as reached, so it finds less than there
is and what it finds is dead.

  definition   no root reaches it, no test either
  test-only    only tests/ reaches it
  import       an imported name that its file does not use
  method       a method of an inherent `impl` that nobody names
  variable     a module variable that nobody reads
  field        a struct field that nobody reads

What stays on purpose has a line `<kind>\\t<file>\\t<name>\\t<why>` in KEPT, sorted; the name `*` stands
for all of that kind in the file. A line that names nothing dead fails too.

`--list` adds, as hints to be read one by one:
  variant      an enum variant that is matched or compared and never made
  parameter    a parameter of a top-level function that its body does not name
               (not of one that is also used as a value)
  clause-only  a module variable that only contract clauses read
  export       an exported name that no file imports
"""

import bisect
import collections
import multiprocessing
import re
import sys
import tempfile
from pathlib import Path

ROOTS = {"src/main.yo", "src/main-system.yo"}
KEPT = "scripts/dead-code-kept.tsv"
CHECKED = ("definition", "test-only", "import", "method", "variable", "field")
HINTS = ("variant", "parameter", "clause-only", "export")

TOKEN = re.compile(
    r"//[^\n]*|/\*.*?\*/|\"(?:\\.|[^\"\\])*\"|'(?:\\.[^']*|[^'\\])'|[A-Za-z_]\w*|\d[\w.]*"
    r"|::|:=|=>|->|==|!=|<=|>=|&&|\|\||\.\.\.?|[(){}\[\];:,.`]|[^\s\w(){}\[\];:,.`\"'/]+|/",
    re.S,
)
TEMPLATE = re.compile(r"\\.|`|\$\{|[^\\`$]+|\$", re.S)
CLAUSES = {"requires", "ensures", "invariant", "decreases"}
OPEN, CLOSE = {"(", "[", "{"}, {")", "]", "}"}


def tokenize(text):
    """[(kind, text, position)]: kind `i` a name, `s` the text of a literal, `o` the rest."""
    out, braces, at, end, literal = [], [], 0, len(text), None
    while at < end:
        if literal is not None:
            m = TEMPLATE.match(text, at)
            piece, at = m.group(), m.end()
            if piece == "`" or piece == "${":
                out.append(("s", "".join(literal), start))
                literal = None
                if piece == "${":
                    braces.append("$")
            else:
                literal.append(piece)
            continue
        m = TOKEN.search(text, at)
        if not m:
            break
        piece, position, at = m.group(), m.start(), m.end()
        first = piece[0]
        if piece[:2] in ("//", "/*"):
            continue
        if first == "`":
            literal, start = [], position
        elif first == '"':
            out.append(("s", piece[1:-1], position))
        elif first == "}" and braces and braces[-1] == "$":
            braces.pop()
            literal, start = [], at
        else:
            if first == "{":
                braces.append("{")
            elif first == "}" and braces:
                braces.pop()
            out.append(("i" if first.isalpha() or first == "_" else "o", piece, position))
    return out


def statements(tokens):
    """The top-level statements, as [start, end) into `tokens`."""
    depth, start = 0, 0
    for i, (kind, text, _) in enumerate(tokens):
        if kind == "o":
            if text in OPEN:
                depth += 1
            elif text in CLOSE:
                depth -= 1
            elif text == ";" and depth == 0:
                if i > start:
                    yield start, i
                start = i + 1
    if start < len(tokens):
        yield start, len(tokens)


def closing(tokens, at):
    """The index of the bracket that closes the one at `at`."""
    depth = 0
    for i in range(at, len(tokens)):
        if tokens[i][0] == "o":
            if tokens[i][1] in OPEN:
                depth += 1
            elif tokens[i][1] in CLOSE:
                depth -= 1
                if depth == 0:
                    return i
    return len(tokens) - 1


def arguments(tokens, at):
    """The arguments between the bracket at `at` and its closing one, as [start, end)."""
    end, depth, start, out = closing(tokens, at), 0, at + 1, []
    for i in range(at + 1, end):
        kind, text, _ = tokens[i]
        if kind == "o":
            if text in OPEN:
                depth += 1
            elif text in CLOSE:
                depth -= 1
            elif text == "," and depth == 0:
                out.append((start, i))
                start = i + 1
    if start < end:
        out.append((start, end))
    return out


class Node:
    """A definition, a variable, a method or a statement that always runs."""

    __slots__ = ("file", "name", "kind", "line", "lines", "names", "plain", "members", "owners", "fields", "variants", "unread")

    def __init__(self, file, name, kind, line, lines):
        self.file, self.name, self.kind, self.line, self.lines = file, name, kind, line, lines
        self.names, self.plain, self.members = collections.Counter(), set(), set()
        self.owners, self.fields, self.variants, self.unread = [], [], [], []


class Module:
    """What one file says, before names are looked up."""

    def __init__(self):
        self.imports, self.aliases, self.nodes, self.exports, self.reads = {}, {}, [], {}, collections.Counter()
        self.taken, self.made, self.values = set(), set(), set()


def binding_name(tokens, start, end):
    """`x` of `x :: …`, `x := …`, `(x : T) = …`, with `mut(…)` and `thread_local(…)`; and where the operator is."""
    i = start
    while i < end and (tokens[i][1] in ("(", "mut", "thread_local")):
        i += 1
    if i >= end or tokens[i][0] != "i":
        return None, None, None
    name, j, depth = tokens[i][1], start, 0
    while j < end:
        text = tokens[j][1]
        if tokens[j][0] == "o":
            if text in OPEN:
                depth += 1
            elif text in CLOSE:
                depth -= 1
            elif depth == 0 and text in ("::", ":=", "="):
                return name, text, j
        if depth == 0 and j > i + 6 and tokens[start][1] != "(":
            break
        j += 1
    return None, None, None


def read_names(module, node, tokens, start, end):
    """Adds what tokens[start:end] name to `node`."""
    clause = 0
    for i in range(start, end):
        kind, text, _ = tokens[i]
        if kind != "i":
            continue
        if text in CLAUSES and i + 1 < end and tokens[i + 1][1] == "(":
            clause = max(clause, closing(tokens, i + 1))
        before = tokens[i - 1][1] if i > start and tokens[i - 1][0] == "o" else ""
        after = tokens[i + 1][1] if i + 1 < end and tokens[i + 1][0] == "o" else ""
        if before == ".":
            node.members.add(text)
            if i > start + 1 and tokens[i - 2][0] == "i" and tokens[i - 2][1] in module.aliases:
                node.names[(tokens[i - 2][1], text)] += 1
            if after != "=":
                module.reads[text] += 1
        elif after in (":", ":=", "::"):
            continue
        elif after == "=":
            node.names[(text, "=")] += 1
        else:
            node.names[text] += 1
            if i > clause:
                node.plain.add(text)
            if after != "(":
                module.values.add(text)


def patterns(module, tokens, start, end):
    """The names taken out of a struct by name, and which variants are matched or made."""
    stack, in_pattern = [], [False] * (end - start)
    for i in range(start, end):
        if tokens[i][0] == "o" and tokens[i][1] == "(" and i > start and tokens[i - 1][1] == "match":
            for a, b in arguments(tokens, i)[1:]:
                depth = 0
                for j in range(a, b):
                    if tokens[j][0] == "o":
                        text = tokens[j][1]
                        if text in OPEN:
                            depth += 1
                        elif text in CLOSE:
                            depth -= 1
                        elif text == "=>" and depth == 0:
                            for k in range(a, j):
                                in_pattern[k - start] = True
                            break
    for i in range(start, end):
        kind, text, _ = tokens[i]
        if kind == "o" and text == "{" and i + 1 < end:
            shut = closing(tokens, i)
            after = tokens[shut + 1][1] if shut + 1 < end else ""
            if after in (":=", "::", "=>", "(") or in_pattern[i - start]:
                module.taken.update(tokens[a][1] for a, b in arguments(tokens, i) if tokens[a][0] == "i")
        if kind != "i" or i == start or tokens[i - 1][1] != "." or tokens[i - 1][0] != "o":
            continue
        head = i - 1
        while head > start and tokens[head - 1][0] == "i":
            head -= 2 if head - 1 > start and tokens[head - 2][1] == "." else 1
        compared = head > start and tokens[head - 1][1] in ("==", "!=")
        after = tokens[i + 1][1] if i + 1 < end else ""
        if in_pattern[i - start]:
            if after == "(":
                module.taken.update(tokens[a][1] for a, b in arguments(tokens, i + 1) if tokens[a][0] == "i")
        elif not compared and after not in ("==", "!="):
            module.made.add(text)


def parts_of_type(node, tokens, at, end, line_of):
    """The fields of `struct(…)`, the variants of `enum(…)` in a definition's value."""
    while at < end and tokens[at][1] == "(":
        at += 1
    if at + 1 >= end or tokens[at][1] not in ("struct", "enum", "union") or tokens[at + 1][1] != "(":
        return
    for a, b in arguments(tokens, at + 1):
        while a < b and tokens[a][1] in ("(", "mut"):
            a += 1
        if tokens[a][0] != "i":
            continue
        row = (tokens[a][1], line_of(tokens[a][2]))
        if tokens[at][1] == "enum":
            node.variants.append(row)
        elif a + 1 < b and tokens[a + 1][1] == ":":
            node.fields.append(row)


def parameters(node, tokens, at, end, line_of):
    """The parameters of `(fn(…) -> R)(body)` that nothing after them names."""
    if at + 2 >= end or tokens[at][1] != "(" or tokens[at + 1][1] not in ("fn", "unsafe_fn") or tokens[at + 2][1] != "(":
        return
    if closing(tokens, at) + 1 >= end:  # the type of a function, without a body
        return
    for a, b in arguments(tokens, at + 2):
        if tokens[a][0] != "i" or a + 1 >= b or tokens[a + 1][1] != ":" or tokens[a][1].startswith("_") or tokens[a][1] == "self":
            continue
        name = tokens[a][1]
        if not any(t[1] == name for i, t in enumerate(tokens[at:end], at) if t[0] == "i" and i != a and tokens[i - 1][1] != "."):
            node.unread.append((name, line_of(tokens[a][2])))


def read_module(job):
    """One file as a Module. `job` is (root, path)."""
    root, file = job
    text = (Path(root) / file).read_text(encoding="utf-8")
    tokens, module = tokenize(text), Module()
    breaks = [m.start() for m in re.finditer("\n", text)]

    def line_of(position):
        return bisect.bisect_left(breaks, position) + 1

    rows = text.split("\n")

    def node_of(name, kind, start, end):
        line, last = line_of(tokens[start][2]), line_of(tokens[min(end, len(tokens) - 1)][2])
        first = line
        while first > 1 and rows[first - 2].lstrip().startswith("//"):
            first -= 1
        node = Node(file, name, kind, line, last - first + 1)
        module.nodes.append(node)
        return node

    for start, end in statements(tokens):
        head = tokens[start][1]
        named = tokens[start][0] == "i"
        if head == "{":
            shut = closing(tokens, start)
            if shut + 1 < end and tokens[shut + 1][1] == "::":
                pairs = []
                for a, b in arguments(tokens, start):
                    if tokens[a][0] == "i":
                        pairs.append((tokens[a][1], tokens[b - 1][1], line_of(tokens[a][2])))
                if tokens[shut + 2][1] == "import" and tokens[shut + 4][0] == "s":
                    for theirs, ours, line in pairs:
                        module.imports[ours] = (tokens[shut + 4][1], theirs, line)
                    continue
                node = node_of(None, "statement", start, end)
                read_names(module, node, tokens, shut + 2, end)
                for theirs, ours, line in pairs:
                    module.imports[ours] = (None, theirs, line)
                continue
        if named and head == "import" and tokens[start + 1][1] == "(":
            continue
        if named and head == "export" and tokens[start + 1][1] == "(":
            for a, b in arguments(tokens, start + 1):
                if tokens[a][0] == "i":
                    module.exports[tokens[a][1]] = tokens[b - 1][1]
            continue
        if named and head in ("impl", "derive") and tokens[start + 1][1] == "(":
            parts = arguments(tokens, start + 1)
            if parts and tokens[parts[0][0]][1] == "generic":
                parts = parts[1:]
            if not parts:
                continue
            whole = node_of(None, "impl", start, end)
            owner = Node(file, None, "owner", 0, 0)
            read_names(module, owner, tokens, *parts[0])
            whole.owners = [n for n in owner.names if isinstance(n, str)]
            if head == "derive":
                whole.kind = "derive"
                for a, b in parts[1:]:  # `derive(T, Debug)` needs the name `Debug`
                    read_names(module, whole, tokens, a, b)
                continue
            read_names(module, whole, tokens, *parts[0])
            for a, b in parts[1:]:
                patterns(module, tokens, a, b)
                if tokens[a][0] == "i" and a + 1 < b and tokens[a + 1][1] in (":", "::"):
                    method = node_of(tokens[a][1], "method", a, b)
                    method.owners = whole.owners
                    read_names(module, method, tokens, a + 2, b)
                    parameters(method, tokens, a + 2, b, line_of)
                    whole.lines -= method.lines
                else:
                    read_names(module, whole, tokens, a, b)
            continue
        name, operator, at = binding_name(tokens, start, end)
        if operator == "::" and at + 1 < end and tokens[at + 1][1] == "import" and tokens[at + 3][0] == "s":
            module.aliases[name] = tokens[at + 3][1]
            module.imports[name] = (tokens[at + 3][1], None, line_of(tokens[start][2]))
            continue
        if name is None or (operator == "=" and tokens[start][1] != "("):
            node = node_of(None, "statement", start, end)
            read_names(module, node, tokens, start, end)
        else:
            # `_x_init := (fn() -> …)({ … })();` installs hooks when the module is loaded.
            node = node_of(name, {"::": "definition", "=": "variable"}.get(operator, "initializer"), start, end)
            read_names(module, node, tokens, at + 1, end)
            if tokens[start][1] == "(":
                read_names(module, node, tokens, start, at)
            parts_of_type(node, tokens, at + 1, end, line_of)
            parameters(node, tokens, at + 1, end, line_of)
        patterns(module, tokens, start, end)
    nested_imports(module, tokens, line_of)
    return file, module


def nested_imports(module, tokens, line_of):
    """The imports inside a block, as in `global_allocator :: cond(a => { { x } :: import("./x.yo"); x() }, …)`.
    A name is looked up in the whole file, so where two blocks bind one name the first one stands for both."""
    depth = 0
    for at, (kind, text, position) in enumerate(tokens):
        if text in OPEN and kind == "o":
            depth += 1
        elif text in CLOSE and kind == "o":
            depth -= 1
        if not (depth and text == "::" and at + 3 < len(tokens) and tokens[at + 1][1] == "import" and tokens[at + 3][0] == "s"):
            continue
        source = tokens[at + 3][1]
        if tokens[at - 1][1] != "}":
            module.aliases.setdefault(tokens[at - 1][1], source)
            module.imports.setdefault(tokens[at - 1][1], (source, None, line_of(position)))
            continue
        opening = at - 1
        while tokens[opening][1] != "{":
            opening -= 1
        for a, b in arguments(tokens, opening):
            if tokens[a][0] == "i":
                module.imports.setdefault(tokens[b - 1][1], (source, tokens[a][1], line_of(tokens[a][2])))


def files_of(root):
    """The files of src/, and every program elsewhere that imports one."""
    src = sorted(p.relative_to(root).as_posix() for p in (root / "src").rglob("*.yo"))
    outside = []
    for top in ("tests", "scripts"):
        for path in sorted((root / top).rglob("*.yo")) if (root / top).is_dir() else []:
            if "/src/" in path.read_text(encoding="utf-8", errors="replace"):
                outside.append(path.relative_to(root).as_posix())
    return src, outside


def target_of(file, text):
    """The file that `import(text)` of `file` names, `None` outside the project."""
    if not text or not text.startswith("."):
        return None
    parts = file.split("/")[:-1]
    for piece in text.split("/"):
        if piece == "..":
            parts = parts[:-1]
        elif piece != ".":
            parts.append(piece)
    path = "/".join(parts)
    return path if path.endswith(".yo") else path + ".yo"


class Program:
    def __init__(self, root):
        src, outside = files_of(root)
        jobs = [(str(root), f) for f in src + outside]
        if len(jobs) > 40:
            with multiprocessing.Pool() as pool:
                self.modules = dict(pool.imap_unordered(read_module, jobs, 8))
        else:
            self.modules = dict(map(read_module, jobs))
        self.src, self.outside = src, outside
        self.by_name, self.impls = {}, collections.defaultdict(list)
        for f, m in self.modules.items():
            for n in m.nodes:
                if n.name and n.kind != "method":
                    self.by_name[(f, n.name)] = n
        for f, m in self.modules.items():
            for n in m.nodes:
                if n.kind in ("impl", "method", "derive"):
                    owners = [o for o in (self.look_up(f, x) for x in n.owners) if o]
                    n.owners = owners[:1]
                    for o in n.owners:
                        self.impls[id(o)].append(n)

    def look_up(self, file, name, seen=()):
        """The node a name of `file` stands for, `None` for one of std, of a builtin or of a local."""
        module = self.modules.get(file)
        if module is None or (file, name) in seen:
            return None
        if isinstance(name, tuple):
            if name[1] == "=":
                return None
            return self.exported(target_of(file, module.aliases[name[0]]), name[1], seen)
        node = self.by_name.get((file, name))
        if node or name not in module.imports:
            return node
        text, theirs, _ = module.imports[name]
        return self.exported(target_of(file, text), theirs, seen + ((file, name),)) if theirs else None

    def exported(self, file, name, seen=()):
        module = self.modules.get(file)
        return self.look_up(file, module.exports.get(name, name), seen) if module else None

    def reach(self, roots):
        """The ids of the nodes that the files `roots` reach."""
        reached, work, members, waiting = set(), [], set(), collections.defaultdict(list)

        def add(node):
            if id(node) in reached:
                return
            if node.kind == "method" and node.name not in members:
                waiting[node.name].append(node)
                return
            reached.add(id(node))
            work.append(node)

        for f, m in self.modules.items():
            if f in roots:
                for n in m.nodes:
                    add(n)
                    members.add(n.name)
            elif f.startswith("src/"):
                for n in m.nodes:
                    if n.kind in ("statement", "initializer") or (n.kind in ("impl", "method", "derive") and not n.owners):
                        add(n)
        # What a root exports is asked of it by name, a re-export too.
        for f in roots & set(self.modules):
            for name in self.modules[f].exports:
                found = self.exported(f, name)
                if found:
                    add(found)
        while work:
            node = work.pop()
            for name in node.names:
                found = self.look_up(node.file, name)
                if found:
                    add(found)
            for name in node.members - members:
                members.add(name)
                for method in waiting.pop(name, ()):
                    add(method)
            for part in self.impls.get(id(node), ()):
                add(part)
        return reached

    def findings(self):
        """[(kind, file, name, line, lines)]"""
        out = []
        programs = {f for f in self.outside if f.startswith("scripts/")}
        built = self.reach(ROOTS | programs)
        tested = self.reach(ROOTS | set(self.outside))
        reads, taken, made, values = collections.Counter(), set(), set(), set()
        for m in self.modules.values():
            reads.update(m.reads)
            taken |= m.taken
            made |= m.made
            values |= m.values
        wanted = set()
        for f, m in self.modules.items():
            for name, (text, theirs, _) in m.imports.items():
                if text and theirs:
                    wanted.add((target_of(f, text), theirs))
            for n in m.nodes:
                for name in n.names:
                    if isinstance(name, tuple) and name[1] != "=" and name[0] in m.aliases:
                        wanted.add((target_of(f, m.aliases[name[0]]), name[1]))
        used_from = collections.defaultdict(list)
        for f, m in self.modules.items():
            for n in m.nodes:
                for name in n.names:
                    found = self.look_up(f, name)
                    if found and found is not n:
                        used_from[id(found)].append(name in n.plain or not isinstance(name, str))
        for f in self.src:
            m = self.modules[f]
            used = collections.Counter()
            for n in m.nodes:
                for name, count in n.names.items():
                    used[name[0] if isinstance(name, tuple) else name] += count
                used.update(o.name for o in n.owners)
            for name, (text, theirs, line) in m.imports.items():
                if not used[name] and name not in m.exports.values() and not (name in m.aliases and name in used):
                    out.append(("import", f, name, line, 1))
            for name in m.exports:
                if (f, name) not in wanted and f not in ROOTS:
                    out.append(("export", f, name, 1, 0))
            for n in m.nodes:
                if n.kind in ("definition", "variable", "method"):
                    name = n.name if n.kind != "method" else f"{n.owners[0].name if n.owners else '?'}.{n.name}"
                    if id(n) not in tested:
                        if n.kind == "method" and n.owners and id(n.owners[0]) not in tested:
                            continue
                        kind = "definition" if n.kind != "method" else "method"
                        extra = sum(p.lines for p in self.impls.get(id(n), ()))
                        out.append((kind, f, name, n.line, n.lines + extra))
                        continue
                    if id(n) not in built:
                        if n.kind == "method" and n.owners and id(n.owners[0]) not in built:
                            continue
                        out.append(("test-only", f, name, n.line, n.lines + sum(p.lines for p in self.impls.get(id(n), ()))))
                        continue
                    users = used_from.get(id(n), ())
                    if n.kind == "variable" and not any(users):
                        out.append(("clause-only" if users else "variable", f, name, n.line, n.lines))
                    for field, line in n.fields:
                        if not reads[field] and field not in taken and not field.startswith("_"):
                            out.append(("field", f, f"{n.name}.{field}", line, 1))
                    for variant, line in n.variants:
                        if variant not in made:
                            out.append(("variant", f, f"{n.name}.{variant}", line, 1))
                    # The type of a function that is passed as a value fixes its parameters.
                    for parameter, line in n.unread if n.name not in values else ():
                        out.append(("parameter", f, f"{name}({parameter})", line, 0))
        return sorted(set(out), key=lambda r: (r[0], r[1], r[3], r[2]))


def kept_rows(root):
    path = root / KEPT
    lines = path.read_text(encoding="utf-8").splitlines() if path.exists() else []
    return [line for line in lines if line and not line.startswith("#")]


def check(root):
    errors, kept = [], kept_rows(root)
    keys = []
    for line in kept:
        cells = line.split("\t")
        if len(cells) != 4 or not cells[3].strip():
            errors.append(f"{KEPT}: `{line}`: a line is <kind>\\t<file>\\t<name>\\t<why>")
        else:
            keys.append(tuple(cells[:3]))
    if keys != sorted(set(keys)):
        errors.append(f"{KEPT}: the lines are not sorted, or one is there twice")
    found = {(r[0], r[1], r[2]): r for r in Program(root).findings() if r[0] in CHECKED}
    for key, (kind, file, name, line, _) in found.items():
        if key not in keys and (kind, file, "*") not in keys:
            errors.append(f"{file}:{line}: {name}: {SAYS[kind]}")
    for key in keys:
        if key not in found and not (key[2] == "*" and any(k[:2] == key[:2] for k in found)):
            errors.append(f"{KEPT}: `{key[0]} {key[1]} {key[2]}` is not dead, or not there: delete the line")
    return errors


SAYS = {
    "definition": "nothing reaches this definition",
    "test-only": "only tests reach this definition: it belongs in the test, or the test and it go",
    "import": "this file does not use the imported name",
    "method": "nothing calls this method",
    "variable": "nothing reads this module variable",
    "field": "nothing reads this field",
}


def self_test():
    source = {
        "src/main.yo": """{ used, Pair, Kind, kind, unused, seam } :: import("./m.yo");
other :: import("./m.yo");
// dead_in_a_comment() and "text" name nothing
global_allocator :: cond(
  true => {
    { heap } :: import("./m.yo");
    heap()
  },
  true => ()
);
{ again } :: import("./m.yo");
export(main, again);
main :: (fn() -> unit)({
  p := Pair(a : i32(1), b : i32(2));
  println(`${used(p.a)} dead_in_a_text`);
  match(kind(), .Red => p.go(), .Blue => other.by_module());
  g_set = i32(1);
});
(mut(g_set) : i32) = i32(0);
""",
        "src/m.yo": """Pair :: struct(a : i32, b : i32);
impl(Pair, go : (fn(self : &Self) -> unit)(()), stop : (fn(self : &Self) -> unit)(chain_a()));
Kind :: enum(Red, Blue);
{ Debug, Hash } :: import("std/fmt");
derive(Kind, Debug);
used :: (fn(x : i32, y : i32) -> i32)(x);
by_module :: (fn() -> unit)(());
unused :: i32(1);
chain_a :: (fn() -> unit)(chain_b());
chain_b :: (fn() -> unit)(chain_a());
seam :: (fn() -> unit)(());
heap :: (fn() -> unit)(());
again :: i32(3);
kind :: (fn() -> Kind)(Kind.Red);
export(used, Pair, Kind, kind, unused, seam, by_module, heap, again);
""",
        "tests/t.test.yo": """{ seam } :: import("../src/m.yo");
test("a", seam());
""",
    }
    wanted = {
        "import src/main.yo Kind",
        "import src/main.yo unused",
        "import src/main.yo seam",
        "import src/m.yo Hash",
        "variable src/main.yo g_set",
        "definition src/m.yo unused",
        "definition src/m.yo chain_a",
        "definition src/m.yo chain_b",
        "test-only src/m.yo seam",
        "method src/m.yo Pair.stop",
        "field src/m.yo Pair.b",
        "variant src/m.yo Kind.Blue",
        "parameter src/m.yo used(y)",
    }
    failed = 0
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for file, text in source.items():
            (root / file).parent.mkdir(parents=True, exist_ok=True)
            (root / file).write_text(text, encoding="utf-8")
        found = {" ".join(r[:3]) for r in Program(root).findings() if r[0] != "export"}
        for row in sorted(found ^ wanted):
            failed += 1
            print(f"self-test: {'not ' if row in wanted else 'wrongly '}found: {row}")
        checked = sorted(r.split(" ") for r in wanted if r.split(" ")[0] in CHECKED)
        (root / "scripts").mkdir()
        for lines, errors in ((checked, 0), (checked[1:], 1), (checked + [["variable", "src/m.yo", "seam"]], 1), ([["definition", "src/m.yo", "*"]] + [r for r in checked if r[:2] != ["definition", "src/m.yo"]], 0)):
            rows = sorted("\t".join(r + ["a reason"]) for r in lines)
            (root / KEPT).write_text("# a comment\n" + "\n".join(rows) + "\n", encoding="utf-8")
            got = check(root)
            if len(got) != errors:
                failed += 1
                print(f"self-test: {len(got)} errors instead of {errors}: {got}")
    print("check-dead-code: self-test", "FAILED" if failed else "ok")
    return 1 if failed else 0


def main():
    if "--self-test" in sys.argv:
        return self_test()
    arguments = [a for a in sys.argv[1:] if not a.startswith("--")]
    root = Path(arguments[0]) if arguments else Path(__file__).resolve().parent.parent
    if "--list" in sys.argv:
        for row in Program(root).findings():
            print("\t".join(map(str, row)))
        return 0
    errors = check(root)
    for error in errors:
        print(error)
    print(f"check-dead-code: {len(errors)} finding(s)")
    if errors:
        print(f"Delete what is dead, or say in {KEPT} why it stays (the kinds are in {Path(__file__).name}).")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
