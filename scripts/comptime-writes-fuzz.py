#!/usr/bin/env python3
"""Generated functions that write everywhere, run while compiling and at run time.

Each function declares variables of every shape (a scalar, an array, a struct, a
struct with both inside, an array of structs, an array of arrays, a tuple) and
then writes them in random statements: assignments of a place, copies of a whole
array or struct, writes through a `&mut` argument, `if`, `match`, loops with
`break` and `continue`, early returns. The same text is emitted twice, once with
compile-time variables (`c<i>`) and once with run-time ones (`r<i>`), and Python
computes the answer. A program prints `BAD` where Yo's answer is another one; a
function that the compiler refuses is reported and left out of the rest (one with an
argument that overwrites what an earlier argument lends, E0910, without a report).

    scripts/comptime-writes-fuzz.py --yo <yo> --seed 1 --seeds 4 --functions 16

`--modes r` or `--modes c` emits one of the two; `--only 3,7` keeps the named
functions of a seed; `--keep <dir>` leaves the programs there. Exit code 1 when a
function gave a wrong value or was refused.
"""

import argparse
import copy
import os
import random
import re
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# A path's segments: `I` an index of 0..2, `J` an index of 0..1, a digit a tuple
# field, any other word a variable or a struct field.
SCALARS = "a b xs.I p.x p.y r.p.x r.p.y r.xs.I r.n ps.J.x ps.J.y g.J.I t.0 t.1.x t.1.y".split()
AGGREGATES = {"array": ["xs", "r.xs", "g.J"], "struct": ["p", "r.p", "ps.J", "t.1"]}

HEADER = """{ println } :: import("std/fmt");
A3 :: Array(i32, usize(3));
Pt :: struct(x : i32, y : i32);
derive(Pt, Copy, Clone);
Rec :: struct(p : Pt, xs : A3, n : i32);
derive(Rec, Copy, Clone);
cset :: (fn(comptime(a) : &mut i32, comptime(v) : i32) -> comptime(unit))({ a.* = v; });
cadd :: (fn(comptime(a) : &mut i32, comptime(v) : i32) -> comptime(unit))({ a.* = ((a.* % i32(50)) + v); });
ctwice :: (fn(comptime(a) : &mut i32, comptime(v) : i32) -> comptime(unit))({ cset(a, v); cadd(a, i32(1)); a.* = (v + i32(1)); });
cpositive :: (fn(comptime(x) : i32) -> comptime(Option(i32)))(if(x > i32(0), Option(i32).Some(x), Option(i32).None));
csub :: (fn(comptime(a) : i32, comptime(b) : i32) -> comptime(i32))(a - b);
rset :: (fn(a : &mut i32, v : i32) -> unit)({ a.* = v; });
radd :: (fn(a : &mut i32, v : i32) -> unit)({ a.* = ((a.* % i32(50)) + v); });
rtwice :: (fn(a : &mut i32, v : i32) -> unit)({ rset(a, v); radd(a, i32(1)); a.* = (v + i32(1)); });
rpositive :: (fn(x : i32) -> Option(i32))(if(x > i32(0), Option(i32).Some(x), Option(i32).None));
rsub :: (fn(a : i32, b : i32) -> i32)(a - b);
"""

VARIABLES = [
    ("a", "i32", "n"),
    ("b", "i32", "i32(1)"),
    ("xs", "A3", "[i32(1), i32(2), n]"),
    ("p", "Pt", "Pt(x : i32(3), y : n)"),
    ("r", "Rec", "Rec(p : Pt(x : i32(1), y : i32(2)), xs : A3(i32(4), i32(5), i32(6)), n : i32(7))"),
    ("ps", "Array(Pt, usize(2))", "[Pt(x : i32(1), y : i32(2)), Pt(x : i32(3), y : i32(4))]"),
    ("g", "Array(A3, usize(2))", "[A3(i32(1), i32(2), i32(3)), A3(i32(4), i32(5), i32(6))]"),
    ("t", "Tuple(i32, Pt)", "(i32(8), Pt(x : i32(9), y : i32(10)))"),
]


def initial_state(n):
    """The values of VARIABLES, in Python."""
    return dict(
        a=n,
        b=1,
        xs=[1, 2, n],
        p=dict(x=3, y=n),
        r=dict(p=dict(x=1, y=2), xs=[4, 5, 6], n=7),
        ps=[dict(x=1, y=2), dict(x=3, y=4)],
        g=[[1, 2, 3], [4, 5, 6]],
        t=[8, dict(x=9, y=10)],
    )


class Return(Exception):
    pass


class Break(Exception):
    pass


class Continue(Exception):
    pass


def remainder(a, m):
    """`%` of Yo: the sign of the dividend."""
    return abs(a) % m * (1 if a >= 0 else -1)


def all_scalars():
    """Every scalar place, as a path of keys."""
    paths = []
    for text in SCALARS:
        found = [[]]
        for seg in text.split("."):
            keys = range(3) if seg == "I" else range(2) if seg == "J" else [int(seg)] if seg.isdigit() else [seg]
            indexed = seg in "IJ"
            found = [p + [("[]" if indexed else ".", k)] for p in found for k in keys]
        paths += found
    return paths


def text_of(path):
    return path[0][1] + "".join(f"(usize({k}))" if kind == "[]" else f".{k}" for kind, k in path[1:])


def read(state, path):
    for _, key in path:
        state = state[key]
    return state


def write(state, path, value):
    read(state, path[:-1])[path[-1][1]] = value


class Generator:
    """Every method gives the Yo text and a Python function over the state.

    `@` stands for the mode's letter, `~=` for its binding operator, `~w1;` for a
    counter's declaration and `~W(…)` for a loop's condition; `emit` writes each
    mode's form.
    """

    def __init__(self, rng):
        self.rng, self.depth, self.counters, self.nested_loops = rng, 0, 0, 0
        self.values, self.nested_values, self.scope = 0, 0, ()

    def place(self, pool):
        path = []
        for seg in self.rng.choice(pool).split("."):
            if seg in ("I", "J"):
                path.append(("[]", self.rng.randrange(3 if seg == "I" else 2)))
            else:
                path.append((".", int(seg) if seg.isdigit() else seg))
        return path

    def expr(self, depth=0):
        k = self.rng.random()
        if depth < 3 and k < 0.2 and self.nested_values < 3:
            self.nested_values += 1
            value = self.value_that_runs(depth + 1)
            self.nested_values -= 1
            return value
        k = self.rng.random()
        if self.scope and k < 0.1:
            name = self.rng.choice(self.scope)
            return name, lambda s: s[name]
        if depth > 2 or k < 0.3:
            v = self.rng.randrange(-9, 10)
            return f"i32({v})", lambda s: v
        if k < 0.7:
            p = self.place(SCALARS)
            return text_of(p), lambda s: read(s, p)
        (a, fa), (b, fb) = self.expr(depth + 1), self.expr(depth + 1)
        if self.rng.random() < 0.5:
            return f"({a} + {b})", lambda s: fa(s) + fb(s)
        return f"({a} - {b})", lambda s: fa(s) - fb(s)

    def value_that_runs(self, depth):
        """A value that is more than an operator over places: some of its parts write or do not run."""
        k = self.rng.random()
        e, f = self.expr(depth)
        if k < 0.3:
            t, ft = self.assignment()
            return f"{{ {t} {e} }}", lambda s: (ft(s), f(s))[1]
        g, h = self.expr(depth)
        if k < 0.5:
            c, fc = self.cond()
            return f"if({c}, {e}, {g})", lambda s: f(s) if fc(s) else h(s)
        if k < 0.7:
            x, fx = self.expr(depth)
            key = self.rng.randrange(-3, 4)
            return f"match({x} % i32(4), i32({key}) => {e}, _ => {g})", lambda s: f(s) if remainder(fx(s), 4) == key else h(s)
        if k < 0.85:
            return f"@sub({e}, {g})", lambda s: f(s) - h(s)
        v = self.rng.randrange(-5, 6)
        return f"match(@positive({e}), .Some(z_) => z_, .None => i32({v}))", lambda s: (lambda x: x if x > 0 else v)(f(s))

    def cond(self):
        if self.rng.random() < 0.15 and self.nested_values < 3:
            self.nested_values += 1
            (a, fa), (b, fb) = self.cond(), self.cond()
            self.nested_values -= 1
            if self.rng.random() < 0.5:
                return f"({a} && {b})", lambda s: fa(s) and fb(s)
            return f"({a} || {b})", lambda s: fa(s) or fb(s)
        (a, fa), (b, fb) = self.expr(1), self.expr(1)
        op = self.rng.choice(["<", ">", "==", "!=", "<=", ">="])
        holds = {
            "<": lambda x, y: x < y,
            ">": lambda x, y: x > y,
            "==": lambda x, y: x == y,
            "!=": lambda x, y: x != y,
            "<=": lambda x, y: x <= y,
            ">=": lambda x, y: x >= y,
        }[op]
        return f"({a} {op} {b})", lambda s: holds(fa(s), fb(s))

    def block(self, count, in_loop):
        parts = [self.stmt(in_loop) for _ in range(count)]

        def run(s):
            for _, f in parts:
                f(s)

        return " ".join(t for t, _ in parts), run

    def stmt(self, in_loop):
        self.depth += 1
        try:
            k = self.rng.random()
            if self.depth > 4:
                k *= 0.55
            if k < 0.38:
                return self.assignment()
            if k < 0.5:
                return self.aggregate_copy()
            if k < 0.55:
                return self.write_by_reference()
            if k < 0.7:
                return self.if_statement(in_loop)
            if k < 0.84:
                return self.match_statement(in_loop)
            if k < 0.91 and self.nested_loops < 2:
                return self.loop()
            if k < 0.93:
                return self.new_variable(in_loop)
            c, fc = self.cond()
            if in_loop and k < 0.98:
                word, error = self.rng.choice([("break", Break), ("continue", Continue)])
                e, fe = word, None
            else:
                (e, fe), error = self.expr(), Return
                e = f"return({e})"

            def run(s):
                if fc(s):
                    raise error(fe(s) if fe else None)

            return f"if({c}, {{ {e}; }});", run
        finally:
            self.depth -= 1

    def assignment(self):
        p = self.place(SCALARS)
        e, f = self.expr()
        return f"{text_of(p)} = (({e}) % i32(1000));", lambda s: write(s, p, remainder(f(s), 1000))

    def aggregate_copy(self):
        pool = AGGREGATES[self.rng.choice(["array", "struct"])]
        p, q = self.place(pool), self.place(pool)
        if p == q:
            return "", lambda s: None
        return f"{text_of(p)} = {text_of(q)};", lambda s: write(s, p, copy.deepcopy(read(s, q)))

    def write_by_reference(self):
        p, v = self.place(SCALARS), self.rng.randrange(-50, 50)
        name = self.rng.choice(["set", "add", "twice"])
        after = {"set": lambda old: v, "add": lambda old: remainder(old, 50) + v, "twice": lambda old: v + 1}[name]
        return f"@{name}(&mut {text_of(p)}, i32({v}));", lambda s: write(s, p, after(read(s, p)))

    def if_statement(self, in_loop):
        c, fc = self.cond()
        a, fa = self.block(self.rng.randrange(1, 3), in_loop)
        if self.rng.random() < 0.3:
            return f"if({c}, {{ {a} }});", lambda s: fa(s) if fc(s) else None
        b, fb = self.block(self.rng.randrange(1, 3), in_loop)
        return f"if({c}, {{ {a} }}, {{ {b} }});", lambda s: fa(s) if fc(s) else fb(s)

    def match_statement(self, in_loop):
        e, f = self.expr(1)
        keys = self.rng.sample(range(-3, 4), self.rng.randrange(2, 4))
        arms = [self.block(self.rng.randrange(1, 3), in_loop) for _ in range(len(keys) + 1)]

        def run(s):
            v = remainder(f(s), 4)
            arms[keys.index(v) if v in keys else -1][1](s)

        texts = " ".join(f"i32({key}) => {{ {arm[0]} }}," for key, arm in zip(keys, arms))
        return f"match(({e}) % i32(4), {texts} _ => {{ {arms[-1][0]} }});", run

    def new_variable(self, in_loop):
        self.values += 1
        name, outer = f"v{self.values}", self.scope
        e, f = self.expr()
        self.scope = outer + (name,)
        body, fb = self.block(self.rng.randrange(1, 4), in_loop)
        self.scope = outer

        def run(s):
            s[name] = f(s)
            fb(s)

        return f"{{ {name} ~= {e}; {body} }};", run

    def loop(self):
        self.counters += 1
        self.nested_loops += 1
        i, times = f"w{self.counters}", self.rng.randrange(1, 5)
        body, f = self.block(self.rng.randrange(1, 4), True)
        self.nested_loops -= 1

        def run(s):
            for _ in range(times):
                try:
                    f(s)
                except Continue:
                    pass
                except Break:
                    break

        return f"~{i}; while(~W({i} < i32({times})), {i} = ({i} + i32(1)), {{ {body} }});", run


def emit(mode, name, body):
    """The function `name` in one mode; it returns a weighted sum of every place."""
    if mode == "c":
        body = re.sub(r"~W\((w\d+ < i32\(\d+\))\)", r"comptime(\1)", body)
        body = re.sub(r"~(w\d+);", r"mut(\1) :: i32(0);", body)
        declared = " ".join(f"(comptime(mut({v})) : {t}) = {e};" for v, t, e in VARIABLES)
        signature = "(fn(comptime(n) : i32) -> comptime(i32))"
    else:
        body = re.sub(r"~W\((w\d+ < i32\(\d+\))\)", r"\1", body)
        body = re.sub(r"~(w\d+);", r"mut(\1) := i32(0);", body)
        declared = " ".join(f"(mut({v}) : {t}) = {e};" for v, t, e in VARIABLES)
        signature = "(fn(n : i32) -> i32)"
    total = " + ".join(f"({text_of(p)} * i32({i}))" for i, p in enumerate(all_scalars(), 1))
    return f"{name} :: {signature}({{ {declared} {body.replace('@', mode).replace('~=', '::' if mode == 'c' else ':=')} {total} }});"


def answer(run, n):
    state = initial_state(n)
    try:
        run(state)
    except Return as r:
        return r.args[0]
    return sum(i * read(state, p) for i, p in enumerate(all_scalars(), 1))


def program(seed, ids, modes):
    out, checks = [HEADER], []
    for i in ids:
        generator = Generator(random.Random(seed * 1000 + i))
        body, run = generator.block(generator.rng.randrange(4, 9), False)
        for mode in modes:
            out.append(emit(mode, f"{mode}{i}", body))
        for n in (0, 5):
            want = answer(run, n)
            for mode in modes:
                call = f"{mode}{i}(i32({n}))"
                if mode == "c":
                    out.append(f"k{i}_{n} :: {call};")
                    call = f"k{i}_{n}"
                checks.append(f"if({call} != i32({want}), {{ println(`BAD {mode}{i}({n}): ${{{call}}}, not {want}`); }});")
    groups = [checks[at : at + 40] for at in range(0, len(checks), 40)]
    out += [f"m{at} :: (fn() -> unit)({{ {' '.join(group)} }});" for at, group in enumerate(groups)]
    calls = " ".join(f"m{at}();" for at in range(len(groups)))
    out.append(f'main :: (fn() -> unit)({{ {calls} println("done"); }});\nexport(main);')
    return "\n".join(out) + "\n"


def run_seed(args, seed, directory):
    """Compile and run one seed's program; the number of faults."""
    ids = [int(i) for i in args.only.split(",")] if args.only else list(range(args.functions))
    source = os.path.join(directory, f"seed{seed}.yo")
    binary = os.path.join(directory, f"seed{seed}.bin")
    env = dict(os.environ, YO_STD=args.std_path, YO_MAIN_STACK_MB="4096")
    refused = 0
    while ids:
        text = program(seed, ids, args.modes)
        with open(source, "w") as f:
            f.write(text)
        command = [args.yo, "compile", source, "--std-path", args.std_path, "-o", binary]
        built = subprocess.run(command, capture_output=True, text=True, env=env, stdin=subprocess.DEVNULL)
        if built.returncode == 0:
            break
        output = built.stdout + built.stderr
        error = output[max(output.find("error"), 0) :]
        at = re.search(re.escape(os.path.basename(source)) + r":(\d+)", error)
        function = at and re.match(r"[crk](\d+)", text.split("\n")[int(at.group(1)) - 1])
        # An argument that writes a place which an earlier one lends is refused rightly.
        if function and "error[E0910]" in error:
            ids.remove(int(function.group(1)))
            continue
        print(f"seed {seed}: refused {function.group(0) if function else '?'}: {error.split(chr(10))[0][:240]}", flush=True)
        refused += 1
        if not function:
            print(output[-2000:])
            return refused
        ids.remove(int(function.group(1)))
    if not ids:
        return refused
    ran = subprocess.run([binary], capture_output=True, text=True)
    bad = [line for line in ran.stdout.split("\n") if line.startswith("BAD")]
    for line in bad:
        print(f"seed {seed}: {line}")
    if "done" not in ran.stdout:
        print(f"seed {seed}: the program ended with {ran.returncode}: {ran.stderr[-500:]}")
        return refused + len(bad) + 1
    print(f"seed {seed}: {len(ids)} functions, {len(bad)} wrong, {refused} refused", flush=True)
    return refused + len(bad)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--yo", required=True, help="the compiler to test")
    parser.add_argument("--std-path", default=os.path.join(REPO, "std"))
    parser.add_argument("--seed", type=int, default=1, help="the first seed")
    parser.add_argument("--seeds", type=int, default=1, help="how many seeds")
    parser.add_argument("--functions", type=int, default=16, help="functions of one seed")
    parser.add_argument("--only", help="the functions of a seed to keep, such as 3,7")
    parser.add_argument("--modes", choices=["cr", "c", "r"], default="cr")
    parser.add_argument("--keep", help="write the programs here and leave them")
    args = parser.parse_args()
    args.yo, args.std_path = os.path.abspath(args.yo), os.path.abspath(args.std_path)
    with tempfile.TemporaryDirectory() as scratch:
        directory = args.keep or scratch
        os.makedirs(directory, exist_ok=True)
        faults = sum(run_seed(args, seed, directory) for seed in range(args.seed, args.seed + args.seeds))
    print("no fault" if faults == 0 else f"{faults} faults")
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
