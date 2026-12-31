#!/usr/bin/env python3
"""match-fuzz.py --yo <yo> [--seed N] [--seconds S | --programs N] [--via tree,yir,llvm]

Random `match` programs, compiled by each printer and run over their inputs.

A program is 24 functions of one `match` each: or-patterns at any depth (in an alternative of another one too),
constants, ranges, bindings, whole-value bindings, guards, enums, tuples and structs, over a value that is copied,
owned (with a `String` in it, so a wrong move or drop is a report of the address sanitizer) or lent. Some calls match
a value that is known when the program is compiled. The answer of each call is computed here: `matches` interprets the
pattern. So no printer is the reference of another one, and `--via` names those to run:
  tree  YO_EMIT_VIA=tree       C from the evaluated tree
  yir   YO_EMIT_VIA=yir        C from the lowered bodies; a body that is left is an error
  llvm  YO_BACKEND=llvm        IR from the lowered bodies; a body that is left is an error
Some matches end in an or-pattern instead of a `_`: a test that leaves for the wrong place then leaves the match
without a value.

It exists because an or-pattern inside an alternative of another one left for the next ARM when it failed, not for the
next alternative (2026-12-31), and no test had such a pattern.

A failing program stays in --out. `--seed <seed> --programs 1` makes it again.
EXIT: 0 when every program compiled and gave every answer.
"""
import argparse, os, random, re, subprocess, sys, tempfile, time

U8 = "u8"
BOOL = "bool"
STR = "String"
# name -> [(variant, [payload types])]
ENUMS = {
    "Hue": [("Red", []), ("Blue", []), ("Mix", [U8])],
    "Item": [("Empty", []), ("One", [U8]), ("Two", [U8, BOOL]), ("Hued", ["Hue"])],
    "Word": [("Quiet", []), ("Said", [STR]), ("Count", [STR, U8])],
}
STRUCTS = {"Point": [("x", U8), ("on", BOOL)]}
# The last value of each of the two is in no constant and no range: it stands for all the others.
U8_VALUES = [0, 1, 2, 3, 4, 5, 6, 200]
STR_VALUES = ["", "a", "bc", "other"]


def parts_of(t):
    """The types of the parts of `t`, of all its variants."""
    if isinstance(t, tuple):
        return list(t)
    if t in STRUCTS:
        return [x for _, x in STRUCTS[t]]
    return [x for _, ts in ENUMS.get(t, []) for x in ts]


def holds(t, want):
    return t == want or any(holds(x, want) for x in parts_of(t))


def spell_type(t):
    return "Tuple(" + ", ".join(map(spell_type, t)) + ")" if isinstance(t, tuple) else t


def product(lists):
    out = [()]
    for xs in lists:
        out = [o + (x,) for o in out for x in xs]
    return out


def values(t):
    if t == U8:
        return U8_VALUES
    if t == BOOL:
        return [False, True]
    if t == STR:
        return STR_VALUES
    if t in ENUMS:
        return [(v, p) for v, ts in ENUMS[t] for p in product([values(x) for x in ts])]
    return product([values(x) for x in parts_of(t)])


def spell(v, t):
    if t == U8:
        return f"u8({v})"
    if t == BOOL:
        return "true" if v else "false"
    if t == STR:
        return f'String.from("{v}")'
    if isinstance(t, tuple):
        return "(" + ", ".join(spell(a, x) for a, x in zip(v, t)) + ")"
    if t in STRUCTS:
        return f"{t}(" + ", ".join(f"{n} : {spell(a, x)}" for a, (n, x) in zip(v, STRUCTS[t])) + ")"
    ts = dict(ENUMS[t])[v[0]]
    return f"{t}.{v[0]}" + ("(" + ", ".join(spell(a, x) for a, x in zip(v[1], ts)) + ")" if ts else "")


# A pattern is ("_",), ("lit", value, type), ("range", lo, hi, inclusive), ("bind", name), ("at", name, pattern),
# ("or", [pattern]) or ("sub", head, [pattern]), whose head is ("enum", name, variant), ("struct", name) or ("tuple",).
def matches(p, v):
    """The bindings when `p` matches `v`, None when it does not."""
    k = p[0]
    if k == "_":
        return {}
    if k == "lit":
        return {} if v == p[1] else None
    if k == "range":
        return {} if p[1] <= v and (v <= p[2] if p[3] else v < p[2]) else None
    if k == "bind":
        return {p[1]: v}
    if k == "at":
        m = matches(p[2], v)
        return None if m is None else {**m, p[1]: v}
    if k == "or":
        for q in p[1]:
            m = matches(q, v)
            if m is not None:
                return m
        return None
    if p[1][0] == "enum":
        if v[0] != p[1][2]:
            return None
        v = v[1]
    out = {}
    for q, x in zip(p[2], v):
        m = matches(q, x)
        if m is None:
            return None
        out.update(m)
    return out


def spell_pattern(p):
    k = p[0]
    if k == "_":
        return "_"
    if k == "lit":
        return f'"{p[1]}"' if p[2] == STR else spell(p[1], p[2])
    if k == "range":
        return f"(u8({p[1]}) {'..=' if p[3] else '..'} u8({p[2]}))"
    if k == "bind":
        return p[1]
    if k == "at":
        return f"({p[1]} := {spell_pattern(p[2])})"
    if k == "or":
        return "(" + " | ".join(spell_pattern(q) for q in p[1]) + ")"
    subs = [spell_pattern(q) for q in p[2]]
    if p[1][0] == "enum":
        return f".{p[1][2]}" + (f"({', '.join(subs)})" if subs else "")
    if p[1][0] == "struct":
        return f"{p[1][1]}(" + ", ".join(f"{n} : {s}" for (n, _), s in zip(STRUCTS[p[1][1]], subs)) + ")"
    return "(" + ", ".join(subs) + ")"


class Give(Exception):
    """This pattern cannot be made: another is drawn."""


class Maker:
    def __init__(self, rng, mode):
        self.r = rng
        self.mode = mode

    def split(self, binds, ts):
        """Give each name to one part that can hold it."""
        parts = [[] for _ in ts]
        for b in binds:
            can = [i for i, t in enumerate(ts) if holds(t, b[1])]
            if not can:
                raise Give
            parts[self.r.choice(can)].append(b)
        return parts

    def pattern(self, t, binds, depth):
        r = self.r
        # An alternative over an owned value that leaves a part to drop is refused.
        if depth > 0 and r.random() < 0.45 and not (self.mode == "own" and holds(t, STR)):
            return ("or", [self.pattern(t, binds, depth - 1) for _ in range(r.choice([2, 2, 3]))])
        if len(binds) == 1 and binds[0][1] == t:
            sub = self.pattern(t, [], depth - 1) if t == U8 and r.random() < 0.5 else ("_",)
            return ("bind", binds[0][0]) if sub == ("_",) else ("at", binds[0][0], sub)
        if not binds and r.random() < 0.2:
            return ("_",)
        if t in (U8, BOOL, STR):
            if binds:
                raise Give
            if t == U8 and r.random() < 0.4:
                lo = r.randrange(0, 5)
                return ("range", lo, lo + r.randrange(1, 4), r.random() < 0.5)
            return ("lit", r.choice(values(t) if t == BOOL else values(t)[:-1]), t)
        if t in ENUMS:
            for _ in range(6):
                v, ts = r.choice(ENUMS[t])
                try:
                    given = self.split(binds, ts)
                except Give:
                    continue
                return ("sub", ("enum", t, v), [self.pattern(x, b, depth - 1) for x, b in zip(ts, given)])
            raise Give
        ts = parts_of(t)
        head = ("struct", t) if t in STRUCTS else ("tuple",)
        return ("sub", head, [self.pattern(x, b, depth - 1) for x, b in zip(ts, self.split(binds, ts))])


def alternatives(p):
    """For each alternative inside `p`: `p` with that one alone, and `p` with those before it (None for none)."""
    if p[0] == "or":
        for i, q in enumerate(p[1]):
            yield q, (("or", p[1][:i]) if i else None)
            for a, b in alternatives(q):
                before = p[1][:i] + ([b] if b else [])
                yield a, (("or", before) if before else None)
    elif p[0] == "at":
        for a, b in alternatives(p[2]):
            yield ("at", p[1], a), (("at", p[1], b) if b else None)
    elif p[0] == "sub":
        for i, q in enumerate(p[2]):
            for a, b in alternatives(q):
                put = lambda x: ("sub", p[1], p[2][:i] + [x] + p[2][i + 1 :])
                yield put(a), (put(b) if b else None)


def is_useful(p, free):
    """Whether each alternative of `p` takes one of the values `free`, which no arm before takes: another is refused."""
    return all(any(matches(one, v) is not None and (before is None or matches(before, v) is None) for v in free) for one, before in [(p, None), *alternatives(p)])


TYPES = {
    "copy": [(U8, BOOL), (U8, U8), "Hue", "Item", ("Item", BOOL), ("Hue", "Hue"), "Point", ("Point", U8), (("Hue", U8), BOOL)],
    "own": ["Word", ("Word", BOOL), (STR, U8), ("Word", "Hue")],
    "lend": ["Word", ("Word", BOOL), (STR, U8), "Item", ("Item", U8), "Point"],
}
WORTH = {U8: lambda x: x, BOOL: lambda x: 300 if x else 0, STR: lambda x: 400 * len(x)}


def draw_arms(rng, mode, t):
    """The arms of one match over a `t`, as (pattern, names, guard, base of its answer); None for a draw to throw away."""
    maker = Maker(rng, mode)
    free = values(t)
    arms = []
    for k in range(rng.randrange(2, 6)):
        for _ in range(30):
            binds = [(f"b{i}", rng.choice([U8, U8, BOOL, STR] if holds(t, STR) else [U8, U8, BOOL])) for i in range(rng.choice([0, 0, 1, 1, 2]))]
            try:
                p = maker.pattern(t, binds, rng.choice([1, 2, 3, 4]))
            except Give:
                continue
            if p[0] not in ("_", "bind") and is_useful(p, free):
                break
        else:
            continue
        guard = None
        if rng.random() < 0.35:
            nums = [b for b, bt in binds if bt == U8]
            guard = (rng.choice(nums), rng.choice([1, 2, 3, 4])) if nums else ("flag", None)
        arms.append((p, binds, guard, (k + 1) * 1000))
        if guard is None:
            free = [v for v in free if matches(p, v) is None]
        if not free:
            return arms
    if not arms:
        return None
    last = ("_",)
    if rng.random() < 0.4 and mode != "own":
        for _ in range(20):
            try:
                q = maker.pattern(t, [], 3)
            except Give:
                continue
            if q[0] != "_" and is_useful(("or", [q, ("_",)]), free):
                last = ("or", [q, ("_",)])
                break
    return arms + [(last, [], None, 9000)]


def answer(arms, v, flag):
    for p, binds, guard, base in arms:
        m = matches(p, v)
        if m is not None and (guard is None or (flag if guard[0] == "flag" else m[guard[0]] > guard[1])):
            return base + sum(WORTH[bt](m[b]) for b, bt in binds)
    raise AssertionError("no arm takes the value")


def function(rng, n):
    """One function and its variants over known values: their text, and calls with their answers."""
    mode = rng.choice(["copy", "copy", "own", "lend"])
    t = rng.choice(TYPES[mode])
    arms = None
    while arms is None:
        arms = draw_arms(rng, mode, t)
    ref = ".*" if mode == "lend" else ""
    amp = "&" if mode == "lend" else ""
    out = []
    for p, binds, guard, base in arms:
        text = spell_pattern(p)
        if guard:
            text = f"({text} && ({'flag' if guard[0] == 'flag' else f'{guard[0]}{ref} > u8({guard[1]})'}))"
        body = f"i32({base})"
        for b, bt in binds:
            body = f"({body} + {({U8: f'i32({b}{ref})', BOOL: f'if({b}{ref}, i32(300), i32(0))', STR: f'i32({b}.len() * usize(400))'})[bt]})"
        out.append(f"    {text} => {body}")
    arms_text = ",\n".join(out)
    src = f"f{n} :: (fn(e : {amp}{spell_type(t)}, flag : bool) -> i32)(\n  match(\n    e,\n{arms_text}\n  )\n);\n"
    if mode == "lend":
        src += f"l{n} :: (fn(e : {spell_type(t)}, flag : bool) -> i32)(f{n}(&e, flag));\n"
    every = values(t)
    picked = every if len(every) <= 24 else rng.sample(every, 24)
    calls = [(f"{'l' if mode == 'lend' else 'f'}{n}({spell(v, t)}, {str(flag).lower()})", answer(arms, v, flag)) for v in picked for flag in (False, True)]
    if mode == "copy":
        for j, v in enumerate(rng.sample(picked, 2)):
            src += f"k{n}_{j} :: (fn(flag : bool) -> i32)(\n  match(\n    {spell(v, t)},\n{arms_text}\n  )\n);\n"
            calls += [(f"k{n}_{j}({str(flag).lower()})", answer(arms, v, flag)) for flag in (False, True)]
    return src, calls


PRELUDE = """{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ exit } :: import("std/process");
Hue :: enum(Red, Blue, Mix(depth : u8));
derive(Hue, Copy, Clone);
Item :: enum(Empty, One(a : u8), Two(a : u8, b : bool), Hued(h : Hue));
derive(Item, Copy, Clone);
Word :: enum(Quiet, Said(s : String), Count(s : String, n : u8));
Point :: struct(x : u8, on : bool);
derive(Point, Copy, Clone);
expect :: (fn(got : i32, want : i32, call : &str) -> i32)({
  if(got == want, {
    return(i32(0));
  });
  println(`${call}: ${got}, and it is ${want}`);
  i32(1)
});
"""


def program(seed, functions):
    rng = random.Random(seed)
    parts = [PRELUDE]
    for n in range(functions):
        src, calls = function(rng, n)
        lines = "".join("  wrong = (wrong + expect({}, i32({}), \"{}\"));\n".format(c, a, c.replace('"', "'")) for c, a in calls)
        parts.append(f"{src}check{n} :: (fn() -> i32)({{\n  mut(wrong) := i32(0);\n{lines}  wrong\n}});\n")
    total = "".join(f"  wrong = (wrong + check{n}());\n" for n in range(functions))
    parts.append(f"main :: (fn() -> unit)({{\n  mut(wrong) := i32(0);\n{total}  println(`${{wrong}} wrong`);\n  if(wrong > i32(0), exit(usize(1)));\n}});\nexport(main);\n")
    return "".join(parts)


KNOBS = {"tree": ("YO_EMIT_VIA", "tree"), "yir": ("YO_EMIT_VIA", "yir"), "llvm": ("YO_BACKEND", "llvm")}


def fault(a, src, exe, via):
    """What is wrong with the program `src` by the printer `via`, None when nothing is."""
    env = {k: v for k, v in os.environ.items() if k not in ("YO_EMIT_VIA", "YO_BACKEND")}
    env[KNOBS[via][0]] = KNOBS[via][1]
    env.setdefault("YO_MAIN_STACK_MB", "4096")
    cmd = [a.yo, "compile", src, "-o", exe, "--cc", a.cc]
    cmd += [] if a.no_sanitize else ["--sanitize", "address"]
    cmd += ["--std-path", a.std_path] if a.std_path else []
    c = subprocess.run(cmd, env=env, capture_output=True, text=True, errors="replace")
    if c.returncode:
        text = c.stdout + c.stderr
        at = re.search(r"^(yo: )?error", text, re.M)
        return "does not compile\n" + text[at.start() if at else 0 :][:1500]
    try:
        p = subprocess.run([exe], capture_output=True, text=True, errors="replace", timeout=60)
    except subprocess.TimeoutExpired:
        return "still runs after 60 s"
    if p.returncode or not p.stdout.endswith("0 wrong\n"):
        return f"exit {p.returncode}\n{p.stdout[:1200]}{p.stderr[:1200]}"
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--yo", required=True)
    ap.add_argument("--seed", type=int, default=0, help="the first seed; each program takes the next one")
    ap.add_argument("--seconds", type=float, help="start no program after this time")
    ap.add_argument("--programs", type=int, help="how many programs (8 without --seconds)")
    ap.add_argument("--functions", type=int, default=24)
    ap.add_argument("--via", default="tree,yir")
    ap.add_argument("--cc", default="clang")
    ap.add_argument("--std-path")
    ap.add_argument("--no-sanitize", action="store_true")
    ap.add_argument("--out", help="where failing programs stay (default: a new temporary directory)")
    ap.add_argument("--print", action="store_true", help="print the program of --seed and stop")
    a = ap.parse_args()
    if a.print:
        sys.stdout.write(program(a.seed, a.functions))
        return 0
    work = a.out or tempfile.mkdtemp(prefix="match-fuzz-")
    os.makedirs(work, exist_ok=True)
    limit = a.programs or (None if a.seconds else 8)
    start, done, red = time.monotonic(), 0, 0
    while (limit is None or done < limit) and (a.seconds is None or time.monotonic() - start < a.seconds):
        seed = a.seed + done
        src = os.path.join(work, f"match-{seed}.yo")
        with open(src, "w") as f:
            f.write(program(seed, a.functions))
        exe = os.path.join(work, f"match-{seed}.bin")
        faults = [(via, fault(a, src, exe, via)) for via in a.via.split(",")]
        for via, what in faults:
            if what:
                print(f"FAIL seed {seed}, {via}: {src}\n{what}", flush=True)
        if any(what for _, what in faults):
            red += 1
        else:
            os.remove(src)
        for x in (exe, exe + ".c"):
            if os.path.exists(x):
                os.remove(x)
        done += 1
    print(f"{done} programs of {a.functions} functions by {a.via} from seed {a.seed}: {red} failed")
    return 1 if red or not done else 0


sys.exit(main())
