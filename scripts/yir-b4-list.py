#!/usr/bin/env python3
"""List what B4 deletes of the tree checker, from the tree itself.

plans/backlog/LOAN_FACTS_PASS.md §8.4, B4: the loans pass decides, and the
tree checker's tables, look-ahead, loop replay and pins are deleted. The
pass owns five codes (E0910, E0911, E0912, E0923, E0942), so what it replaces
is found from them:

1. a *raise* is a top-level definition of src/evaluator or src/types that
   names one of the five constants of src/diagnostics.yo;
2. a definition that every use of is inside the list is *dead with it*
   (a helper, a table, a type), and joins the list; repeated until nothing
   joins.

The check of an impl member's signature against its trait's (O7) raises the
same codes and is not the pass's: a definition that calls
`note_signature_rejection` is printed as `signature` and stays, with the
raises it calls directly.

The list is a superset to be read, not a patch: a raise that also computes
what the evaluator keeps (an origin, a lend) loses its rejection and keeps
the rest. `kind` says which a row is: `raise`, `dead-with`, `signature`.
`used outside` names the definitions outside the list that use a row's
name: for a raise those are the call sites B4 edits.

  python3 -I scripts/yir-b4-list.py            # the list, tab-separated
  python3 -I scripts/yir-b4-list.py --summary  # counts by file
  python3 -I scripts/yir-b4-list.py --self-test

Run from the repository root. It reads src/ and tests/internal/ as text:
a name is a use wherever the word stands outside a comment, a plain string,
an `export(...)` and an import.
"""

import argparse
import collections
import os
import re
import sys
import tempfile

OWNED = {"E0910", "E0911", "E0912", "E0923", "E0942"}
SEED_DIRS = ("src/evaluator/", "src/types/")
PASS_DIRS = ("src/evaluator/loans/", "src/yir/", "src/evaluator/yir-build/")
DEF = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*) :: ")
STATE = re.compile(r"^\((?:mut\()?([A-Za-z_][A-Za-z0-9_]*)\)? : ")
IMPORT = re.compile(r"^\{([^}]*)\} :: import\(\"([^\"]+)\"\)")
WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
PLAIN_STRING = re.compile(r'"(?:\\.|[^"\\])*"')
CONSTANT = re.compile(r'^(E_[A-Z0-9_]+) :: "(E\d{4})";')


class Def:
    def __init__(self, path, line, name):
        self.path = path
        self.line = line
        self.name = name
        self.words = set()


def code_of(line):
    """The line without its comment and its plain strings."""
    line = PLAIN_STRING.sub('""', line)
    cut = line.find("//")
    return line if cut < 0 else line[:cut]


def read_file(path, root):
    """The definitions of one file, and the names it imports with their files."""
    defs = []
    imports = {}
    current = None
    with open(os.path.join(root, path), errors="replace") as f:
        lines = f.read().split("\n")
    # An import or an export may run over several lines: join each into one.
    joined = []
    n = 0
    while n < len(lines):
        raw = lines[n]
        start = n + 1
        if raw.startswith("{") or raw.startswith("export("):
            while not raw.rstrip().endswith(";") and n + 1 < len(lines):
                n += 1
                raw += " " + lines[n].strip()
        joined.append((start, raw))
        n += 1
    in_template = False  # inside a template string that runs over lines
    for n, raw in joined:
        if in_template:
            in_template = raw.count("`") % 2 == 0
            current.words.update(WORD.findall(raw))
            continue
        m = IMPORT.match(raw)
        if m:
            target = m.group(2)
            if target.startswith("."):
                target = os.path.normpath(os.path.join(os.path.dirname(path), target))
            for name in m.group(1).split(","):
                name = name.strip().split(":")[-1].strip()
                if name:
                    imports[name] = target
            current = None
            continue
        if raw.startswith("export("):
            current = None
            continue
        m = DEF.match(raw) or STATE.match(raw)
        if m:
            current = Def(path, n, m.group(1))
            defs.append(current)
        elif raw[:1] not in ("", " ", "\t", ")", "}", "/"):
            # Any other top-level form (an `impl(...)`, a `test(...)`, a bare
            # call) uses names and is never deleted by this list.
            current = Def(path, n, f"<top-level form at line {n}>")
            defs.append(current)
        if current is not None:
            current.words.update(WORD.findall(code_of(raw)))
            in_template = code_of(raw).count("`") % 2 == 1
    return defs, imports


def collect(root):
    files = []
    for top in ("src", "tests/internal"):
        for base, _, names in os.walk(os.path.join(root, top)):
            for name in sorted(names):
                if name.endswith(".yo"):
                    files.append(os.path.relpath(os.path.join(base, name), root))
    files.sort()
    defs = []
    imports = {}
    for path in files:
        d, i = read_file(path, root)
        defs += d
        imports[path] = i
    return defs, imports


def owned_constants(root):
    names = {}
    path = os.path.join(root, "src/diagnostics.yo")
    with open(path) as f:
        for line in f:
            m = CONSTANT.match(line)
            if m and m.group(2) in OWNED:
                names[m.group(1)] = m.group(2)
    return names


def build(root):
    defs, imports = collect(root)
    constants = owned_constants(root)
    by_name = collections.defaultdict(list)
    for d in defs:
        if not d.name.startswith("<"):
            by_name[d.name].append(d)

    def resolve(user, name):
        """The definitions `name` means inside `user`."""
        found = by_name.get(name, [])
        if len(found) <= 1:
            return found
        same = [d for d in found if d.path == user.path]
        if same:
            return same
        target = imports.get(user.path, {}).get(name)
        if target:
            there = [d for d in found if d.path == target]
            if there:
                return there
        return found

    users = collections.defaultdict(set)  # id(def) -> the defs that use it
    index = {id(d): d for d in defs}
    for user in defs:
        for word in user.words:
            for d in resolve(user, word):
                if d is not user:
                    users[id(d)].add(id(user))

    listed = {}  # id(def) -> (kind, why)
    signature = set()
    for d in defs:
        if "note_signature_rejection" in d.words and not d.path.startswith(PASS_DIRS):
            signature.add(id(d))
    for d in defs:
        if d.name.startswith("<") or not d.path.startswith(SEED_DIRS) or d.path.startswith(PASS_DIRS):
            continue
        codes = sorted({constants[w] for w in d.words if w in constants})
        if not codes:
            continue
        if id(d) in signature or (users[id(d)] and users[id(d)] <= signature):
            listed[id(d)] = ("signature", "raises " + ",".join(codes))
        else:
            listed[id(d)] = ("raise", "raises " + ",".join(codes))
    deleted = {k for k, v in listed.items() if v[0] == "raise"}
    changed = True
    while changed:
        changed = False
        for d in defs:
            k = id(d)
            if k in listed or d.name.startswith("<") or d.path.startswith(PASS_DIRS) or not d.path.startswith("src/"):
                continue
            if d.name in constants or d.path == "src/diagnostics.yo":
                continue
            if users[k] and users[k] <= deleted:
                names = sorted({index[u].name for u in users[k]})
                listed[k] = ("dead-with", "only used by " + ", ".join(names[:4]) + (" …" if len(names) > 4 else ""))
                deleted.add(k)
                changed = True
    rows = []
    for k, (kind, why) in listed.items():
        d = index[k]
        outside = sorted({f"{index[u].name} ({index[u].path})" for u in users[k] if u not in deleted})
        rows.append((d.path, d.line, d.name, kind, why, "; ".join(outside) if outside else "-"))
    rows.sort()
    return rows


def self_test():
    with tempfile.TemporaryDirectory() as root:
        os.makedirs(os.path.join(root, "src/evaluator/loans"))
        os.makedirs(os.path.join(root, "tests/internal"))
        files = {
            "src/diagnostics.yo": 'E_LOCAL_BORROW_CONFLICT :: "E0911";\nE_OTHER :: "E0601";\n',
            "src/evaluator/a.yo": (
                '{ E_LOCAL_BORROW_CONFLICT } :: import("../diagnostics.yo");\n'
                "(g_table : usize) = usize(0);\n"
                "_helper :: (fn() -> usize)(g_table);\n"
                "_shared :: (fn() -> usize)(usize(1));\n"
                "// _commented mentions check_conflict\n"
                "check_conflict :: (fn() -> unit)({\n"
                "  raise(E_LOCAL_BORROW_CONFLICT, _helper() + _shared());\n"
                "});\n"
                "evaluate :: (fn() -> unit)({\n"
                '  println("check_conflict");\n'
                "  check_conflict();\n"
                "  _shared();\n"
                "});\n"
                "member_check :: (fn() -> unit)(raise(E_LOCAL_BORROW_CONFLICT));\n"
                "impl_member :: (fn() -> unit)({\n"
                "  note_signature_rejection(member_check());\n"
                "});\n"
                "export(evaluate, check_conflict);\n"
            ),
            "src/evaluator/loans/solve.yo": '{ E_LOCAL_BORROW_CONFLICT } :: import("../../diagnostics.yo");\nsolve :: (fn() -> unit)(raise(E_LOCAL_BORROW_CONFLICT));\n',
            "tests/internal/a.test.yo": 'test("t", {\n  evaluate();\n});\n',
        }
        for path, text in files.items():
            with open(os.path.join(root, path), "w") as f:
                f.write(text)
        got = [(r[2], r[3], r[4], r[5]) for r in build(root)]
        want = [
            ("g_table", "dead-with", "only used by _helper", "-"),
            ("_helper", "dead-with", "only used by check_conflict", "-"),
            ("check_conflict", "raise", "raises E0911", "evaluate (src/evaluator/a.yo)"),
            ("member_check", "signature", "raises E0911", "impl_member (src/evaluator/a.yo)"),
        ]
        if got != want:
            print("self-test FAILED")
            for row in got:
                print("  got   ", row)
            for row in want:
                print("  wanted", row)
            return 1
    print("self-test ok")
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--summary", action="store_true")
    p.add_argument("--self-test", action="store_true")
    args = p.parse_args()
    if args.self_test:
        return self_test()
    if not os.path.exists("src/diagnostics.yo"):
        print("run from the repository root", file=sys.stderr)
        return 2
    rows = build(".")
    if args.summary:
        count = collections.Counter((r[0], r[3]) for r in rows)
        for (path, kind), n in sorted(count.items()):
            print(f"{n:5d}  {kind:10s} {path}")
        print(f"{len(rows):5d}  in all")
        return 0
    print("file\tline\tname\tkind\twhy\tused outside")
    for r in rows:
        print("\t".join(str(x) for x in r))
    return 0


if __name__ == "__main__":
    sys.exit(main())
