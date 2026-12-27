#!/usr/bin/env python3
"""Checks scripts/module-variables.tsv, the census of the module variables.

Evaluated std is to be stored as an image of the compiler's memory
(plans/backlog/COMPILE_TIME.md section 5.2), and a variable that is taken for
evaluated state when it is not goes wrong without a message. So every variable
at the top level of a module of src/ or std/ has one line here with its class:

  state    evaluated state: in the image
  key      an option evaluation reads: an image is good for one value of it
  process  a fact of the process or of the command: never in the image
  cache    a memo that may name a directory of this machine: dropped
  later    written after evaluation only: at its first value when an image is made

A line is `<module>\\t<variable>\\t<class>\\t<note>`, sorted by module and name;
the note may be empty. The check fails on a variable without a line, a line
without a variable, an unknown class and a line out of order. Stdlib only, well
under a second.

  python3 -I scripts/check-module-variables.py
  python3 -I scripts/check-module-variables.py --self-test
"""

import re
import sys
import tempfile
from pathlib import Path

CENSUS = "scripts/module-variables.tsv"
CLASSES = {"state", "key", "process", "cache", "later"}
# A top-level binding that is no `::` definition: `(name : T) = v;`, `name := v;`,
# each with `mut(...)` and `thread_local(...)`.
BINDING = re.compile(r"^(?:\((?:thread_local\()?(?:mut\()?(\w+)\)*\s*:\s|(?:thread_local\()?(?:mut\()?(\w+)\)*\s*:=\s)", re.M)


def variables(root):
    found = set()
    for top in ("src", "std"):
        for path in sorted((root / top).rglob("*.yo")):
            if path.name.endswith(".test.yo"):
                continue
            for m in BINDING.finditer(path.read_text(encoding="utf-8")):
                found.add((path.relative_to(root).as_posix(), m.group(1) or m.group(2)))
    return found


def check(root):
    errors, rows = [], []
    for number, line in enumerate((root / CENSUS).read_text(encoding="utf-8").splitlines(), 1):
        if not line or line.startswith("#"):
            continue
        cells = line.split("\t")
        if len(cells) != 4:
            errors.append(f"{CENSUS}:{number}: a line is <module>\\t<variable>\\t<class>\\t<note>")
            continue
        if cells[2] not in CLASSES:
            errors.append(f"{CENSUS}:{number}: `{cells[2]}` is no class: one of {', '.join(sorted(CLASSES))}")
        rows.append((cells[0], cells[1]))
    if rows != sorted(set(rows)):
        errors.append(f"{CENSUS}: the lines are not sorted by module and variable, or one is there twice")
    found = variables(root)
    for module, name in sorted(found - set(rows)):
        errors.append(f"{module}: `{name}` has no line in {CENSUS}: say what it holds, by one of the classes in {Path(__file__).name}")
    for module, name in sorted(set(rows) - found):
        errors.append(f"{CENSUS}: {module} has no variable `{name}`: delete the line")
    return errors


def self_test():
    source = "(a : T) = v;\n(mut(b) : T) = v;\nmut(c) := v;\nd := v;\n(thread_local(mut(e)) : T) = v;\nthread_local(mut(g)) := v;\nz :: v;\n  h := v;\n"
    good = "".join(f"src/m.yo\t{n}\tstate\t\n" for n in "abcdeg")
    cases = [
        (good, 0),
        (good.replace("src/m.yo\tc\tstate\t\n", ""), 1),
        (good + "src/m.yo\tz\tstate\t\n", 1),
        (good.replace("b\tstate", "b\tother"), 1),
        ("src/m.yo\tg\tstate\t\n" + good.replace("src/m.yo\tg\tstate\t\n", ""), 1),
        (good.replace("a\tstate\t", "a\tstate"), 2),
    ]
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for d in ("src", "std", "scripts"):
            (root / d).mkdir()
        (root / "src/m.yo").write_text(source, encoding="utf-8")
        for text, expected in cases:
            (root / CENSUS).write_text(text, encoding="utf-8")
            got = check(root)
            if len(got) != expected:
                sys.exit(f"self-test: {expected} errors expected, got {got} for:\n{text}")
    print(f"self-test: {len(cases)} cases")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        self_test()
        sys.exit(0)
    problems = check(Path(__file__).resolve().parent.parent)
    for problem in problems:
        print(problem, file=sys.stderr)
    sys.exit(1 if problems else 0)
