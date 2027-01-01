#!/usr/bin/env python3
"""Checks src/module-variables.tsv, the census of the module variables.

Evaluated std is to be stored as an image of the compiler's memory
(plans/backlog/COMPILE_TIME.md section 5.2), and a variable that is taken for
evaluated state when it is not goes wrong without a message. So every variable
at the top level of a module of src/ or std/ has one line here with its class:

  state    evaluated state: in the image
  key      an option evaluation reads: an image is good for one value of it
  mode     an option in which `check` and `compile` differ: a `check` takes the
           image of a `compile` and keeps its own value
  process  a fact of the process or of the command: never in the image
  cache    a memo that may name a directory of this machine: dropped
  later    written after evaluation only: at its first value when an image is made

A line is `<module>\\t<variable>\\t<class>\\t<note>`, sorted by module and name;
the note may be empty. The check fails on a variable without a line, a line
without a variable, an unknown class and a line out of order. Stdlib only, well
under a second.

It also fails when src/ names a `YO_*` variable of the environment that is
neither in `_READ_BY_EVALUATION` (src/std-image.yo) nor in OUTSIDE_EVALUATION
below, or in both. Those of the first list belong to an image's key; one of the
second changes nothing that std evaluates to, so it must not refuse an image.
In doubt a name goes into the first.

An image is refused by comparing the `key` and `mode` variables with those of
the process, one word each. So one of a declared type that needs more than a
word (a `String`, an `Option(usize)`) fails, unless `_SAID_BY_THE_KEY` of
src/std-image.yo names it: the writer of the image refuses it too, but only a
compiler with the tables runs that. A `key` variable whose first value comes
from a variable of OUTSIDE_EVALUATION fails as well: the two contradict each
other.

  python3 -I scripts/check-module-variables.py
  python3 -I scripts/check-module-variables.py --self-test
"""

import re
import sys
import tempfile
from pathlib import Path

CENSUS = "src/module-variables.tsv"
IMAGE = "src/std-image.yo"
CLASSES = {"state", "key", "mode", "process", "cache", "later"}
# A top-level binding that is no `::` definition: `(name : T) = v;`, `name := v;`,
# each with `mut(...)` and `thread_local(...)`.
BINDING = re.compile(r"^(?:\((?:thread_local\()?(?:mut\()?(\w+)\)*\s*:\s|(?:thread_local\()?(?:mut\()?(\w+)\)*\s*:=\s)", re.M)

OUTSIDE_EVALUATION = {
    # the image itself
    "YO_IMAGE YO_IMAGE_WRITE YO_IMAGE_MODULES YO_IMAGE_VERBOSE",
    # where files are, or how a process runs; the key has the content of std
    "YO_STD YO_EXE YO_CACHE_DIR YO_CACHE_MAX YO_TOOLCHAIN_DIR YO_MAIN_STACK_MB YO_ASSUME_MEMORY_MB YO_JOBS YO_ORIGINAL_CWD YO_VERSION_DISPATCHED YO_NO_UPDATE_CHECK YO_OFFLINE YO_REPO YO_GIT_TOKEN_ YO_GIT_TOKEN_CODEBERG_ORG",
    # how a message is printed
    "YO_COLOR YO_ERROR_FORMAT YO_LANG",
    # which printer writes the functions, and what the LLVM printer writes
    "YO_BACKEND YO_BACKEND_C YO_IR_CHECK YO_BODY_TYPES",
    # the C compiler and the shared builds
    "YO_BUILD_NO_CACHE YO_CC_IN_PROCESS YO_CC_CHECKED YO_CC_ANSWERS",
    # the rounds of a watch
    "YO_BUILD_ROUND_NOTES YO_DEBUG_WATCH_PROCESSES",
    # `yo test`
    "YO_TEST_FORK YO_TEST_INDEX YO_TEST_IN_PROCESS YO_TEST_LEAK_VERDICT YO_TEST_MAX_RSS_MB YO_TEST_PART YO_TEST_SANITIZE YO_KEEP_BATCH",
    # what is left out of the C, after evaluation
    "YO_ERASE_PROVED_CHECKS",
    # `yo context`, `yo fix` and the solver
    "YO_CONTEXT_CACHE YO_CONTEXT_DOCS YO_CONTEXT_PACK YO_DEBUG_FIX YO_VERIFY_CACHE_DIR YO_Z3_PATH",
    # read by the program that is compiled
    "YO_ASYNC_STATS YO_ASYNC_STRICT YO_DEBUG_ALLOC_TRAP YO_DEBUG_ALLOC_VERDICT YO_IO_BACKEND YO_REPORT_SPAWNS",
}
NAMED = re.compile(r'["`](YO_[A-Z0-9_]+)["`]')
READ = re.compile(r'^_READ_BY_EVALUATION :: "([^"]*)";', re.M)

SAID = re.compile(r'^_SAID_BY_THE_KEY :: "([^"]*)";', re.M)
ENUM = re.compile(r"^(\w+) :: enum\(([^()]*)\);", re.M)
WORDS = {"bool", "u8", "u16", "u32", "u64", "usize", "i8", "i16", "i32", "i64", "isize"}
HALVES = WORDS - {"u64", "usize", "i64", "isize"}


def balanced(text, start):
    """The end of the parenthesis that opens at `start`."""
    depth = 0
    for i in range(start, len(text)):
        depth += (text[i] == "(") - (text[i] == ")")
        if depth == 0:
            return i
    return len(text)


def declaration(text, name):
    """The declared type of the top-level variable `name` and its first value; two empty texts when it declares none."""
    typed = re.search(rf"^\((?:thread_local\()?(?:mut\()?{re.escape(name)}\)*\s*:\s", text, re.M)
    if not typed:
        return "", ""
    close = balanced(text, typed.start())
    return text[typed.end():close].strip(), text[close:text.find(";\n", close)]


def one_word(kind, enums):
    """Does a value of the type `kind` fit into eight bytes? A type that is not known does not."""
    inner = re.fullmatch(r"(Cell|Option)\((.*)\)", kind)
    if inner and inner.group(1) == "Option":
        return inner.group(2) in HALVES or inner.group(2) in enums
    return one_word(inner.group(2), enums) if inner else (kind in WORDS or kind in enums)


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
    errors, rows, class_of = [], [], {}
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
        class_of[rows[-1]] = cells[2]
    if rows != sorted(set(rows)):
        errors.append(f"{CENSUS}: the lines are not sorted by module and variable, or one is there twice")
    found = variables(root)
    for module, name in sorted(found - set(rows)):
        errors.append(f"{module}: `{name}` has no line in {CENSUS}: say what it holds, by one of the classes in {Path(__file__).name}")
    for module, name in sorted(set(rows) - found):
        errors.append(f"{CENSUS}: {module} has no variable `{name}`: delete the line")
    outside = {name for names in OUTSIDE_EVALUATION for name in names.split()}
    listed = READ.search((root / IMAGE).read_text(encoding="utf-8"))
    read = set(listed.group(1).split()) if listed else set()
    named = {}
    for path in sorted((root / "src").rglob("*.yo")):
        for name in NAMED.findall(READ.sub("", path.read_text(encoding="utf-8"))):
            named.setdefault(name, path.relative_to(root).as_posix())
    for name in sorted(set(named) - outside - read):
        errors.append(f"{named[name]}: name the variable `{name}` in `_READ_BY_EVALUATION` of {IMAGE} when evaluation can read it, else in OUTSIDE_EVALUATION of {Path(__file__).name}")
    for name in sorted((read & outside) | (read - set(named))):
        errors.append(f"{IMAGE}: `{name}` is " + ("on both lists" if name in outside else "read nowhere: delete it"))
    image = SAID.search((root / IMAGE).read_text(encoding="utf-8"))
    said = image.group(1).split() if image else []
    texts = {path.relative_to(root).as_posix(): path.read_text(encoding="utf-8") for top in ("src", "std") for path in sorted((root / top).rglob("*.yo"))}
    enums = {name for text in texts.values() for name, _ in ENUM.findall(text)}
    for module, name in sorted(found):
        kind_of = class_of.get((module, name))
        if kind_of not in ("key", "mode"):
            continue
        kind, value = declaration(texts[module], name)
        if f"{module.split('/')[-1]}:{name}" not in said and not (kind and one_word(kind, enums)):
            errors.append(f"{module}: `{name}` is a `{kind_of}` of type {kind or 'unknown (declare it)'}, which one word does not hold: let the key say it and name it in `_SAID_BY_THE_KEY` of {IMAGE}, or give it another class")
        if kind_of == "key":
            for knob in sorted(set(NAMED.findall(value)) & outside):
                errors.append(f"{module}: `{name}` is a `key` and comes from `{knob}`, which OUTSIDE_EVALUATION of {Path(__file__).name} says evaluation does not read: one of the two is wrong")
    return errors


def self_test():
    source = "(a : T) = v;\n(mut(b) : T) = v;\nmut(c) := v;\nd := v;\n(thread_local(mut(e)) : T) = v;\nthread_local(mut(g)) := v;\nz :: v;\n  h := v;\n  env.var(\"YO_A\");\n  env.var(\"YO_STD\");\n"
    good = "".join(f"src/m.yo\t{n}\tstate\t\n" for n in "abcdeg")
    cases = [
        (good, 0),
        (good.replace("src/m.yo\tc\tstate\t\n", ""), 1),
        (good + "src/m.yo\tz\tstate\t\n", 1),
        (good.replace("b\tstate", "b\tother"), 1),
        ("src/m.yo\tg\tstate\t\n" + good.replace("src/m.yo\tg\tstate\t\n", ""), 1),
        (good.replace("a\tstate\t", "a\tstate"), 2),
    ]
    listed = '_READ_BY_EVALUATION :: "YO_A";\n'
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for d in ("src", "std", "scripts"):
            (root / d).mkdir()
        (root / "src/m.yo").write_text(source, encoding="utf-8")
        (root / IMAGE).write_text(listed, encoding="utf-8")
        for text, expected in cases:
            (root / CENSUS).write_text(text, encoding="utf-8")
            got = check(root)
            if len(got) != expected:
                sys.exit(f"self-test: {expected} errors expected, got {got} for:\n{text}")
        (root / CENSUS).write_text(good, encoding="utf-8")
        for text in ("YO_B", "YO_A YO_B", "YO_A YO_STD"):
            (root / IMAGE).write_text(listed.replace("YO_A", text), encoding="utf-8")
            expected = 2 if text == "YO_B" else 1
            if len(check(root)) != expected:
                sys.exit(f"self-test: {expected} errors expected for the list {text!r}, got {check(root)}")
    keys = [
        ("(a : bool) = v;", 0),
        ("(mut(a) : Cell(u32)) = v;", 0),
        ("(a : Option(Kind)) = v;", 0),
        ("(a : Kind) = f(`YO_A`);", 0),
        ("(a : String) = v;", 1),
        ("(a : Option(String)) = v;", 1),
        ("(a : Option(usize)) = v;", 1),
        ("(a : ArrayList(u8)) = ArrayList(u8).new();", 1),
        ("(a : Holds) = v;", 1),
        ("a := v;", 1),
        ("(said : String) = v;", 0),
        ("(a : bool) = env.var(\"YO_STD\").is_ok();", 1),
        ("(a : Option(String)) = match(\n  env.var(`YO_STD`),\n  .Ok(v) => .Some(v),\n  .Err(_) => .None\n);", 2),
    ]
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for d in ("src", "std"):
            (root / d).mkdir()
        (root / IMAGE).write_text(listed + '_SAID_BY_THE_KEY :: " m.yo:said ";\n', encoding="utf-8")
        for text, expected in keys:
            name = "said" if "said" in text else "a"
            (root / "src/m.yo").write_text(f"Kind :: enum(One, Two);\nHolds :: enum(One, Two(n : usize));\nf :: `YO_A`;\n{text}\n(z : T) = v;\n", encoding="utf-8")
            for kind in ("key", "mode", "process"):
                (root / CENSUS).write_text(f"src/m.yo\t{name}\t{kind}\t\nsrc/m.yo\tz\tstate\t\n", encoding="utf-8")
                got = check(root)
                # The contradiction with OUTSIDE_EVALUATION is one of a `key` alone.
                want = 0 if kind == "process" else expected - (kind == "mode" and "YO_STD" in text)
                if len(got) != want:
                    sys.exit(f"self-test: {want} errors expected for a {kind}, got {got} for: {text}")
    print(f"self-test: {len(cases) + 3 + 3 * len(keys)} cases")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        self_test()
        sys.exit(0)
    problems = check(Path(__file__).resolve().parent.parent)
    for problem in problems:
        print(problem, file=sys.stderr)
    sys.exit(1 if problems else 0)
