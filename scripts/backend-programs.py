#!/usr/bin/env python3
"""Generated programs, through C and through LLVM IR (plans/backlog/LLVM_BACKEND.md §7.1, OL7).

  python3 -I scripts/backend-programs.py <yo> [--count N] [--seed S] [--jobs J] [--cc clang] [--no-sanitize] [--keep DIR]

Each program has functions with random signatures and bodies: every integer and float type, structs, enums and arrays
passed by value, by `&` and by `&mut`, closures, loops, matches, generators. `main` calls each one with values at the
edges and prints what it gives. The program is compiled by the three printers: C from the tree, C from YIR (both `-O0`)
and LLVM (at `-O0` with AddressSanitizer and at `-O2`). All print the same and end the same. A check that fails ends a program,
so an operator that has one stands behind a test of its operands, and one function in twenty has none of these tests.

A program is a function of its seed. EXIT: 0 when all agree, 1 when one does not (it is kept), 2 when one is refused.
"""

import argparse
import concurrent.futures
import os
import random
import shutil
import subprocess
import sys
import tempfile

INTS = {f"{s}{b}": (s == "i", b) for s in "iu" for b in (8, 16, 32, 64)} | {"usize": (False, 64), "isize": (True, 64)}
FLOATS = ("f32", "f64")


class Struct:
    def __init__(self, name, fields):
        self.name, self.fields = name, fields


class Enum:
    def __init__(self, name, variants):
        self.name, self.variants = name, variants


class Array:
    def __init__(self, of, count):
        self.of, self.count, self.name = of, count, f"Array({name(of)}, usize({count}))"


def name(ty):
    return ty if isinstance(ty, str) else ty.name


class Program:
    def __init__(self, seed, functions):
        self.r = random.Random(seed)
        self.types, self.fns, self.out = [], [], []
        self.checked = False
        # The functions that may end the program: called last, and by no other.
        self.may_end = set()
        r = self.r
        for i in range(8):
            fields = [(f"m{k}", self.any_type(2)) for k in range(r.choice((1, 1, 2, 2, 3, 4, 7)))]
            self.types.append(Struct(f"S{i}", fields))
            if r.random() < 0.6:
                variants = [(f"V{k}", [self.any_type(2) for _ in range(r.choice((0, 1, 1, 2, 3)))]) for k in range(r.choice((2, 3, 5)))]
                self.types.append(Enum(f"E{i}", variants))
        for i in range(functions):
            self.function(i)

    # ---- types
    def scalar(self):
        return self.r.choice([*INTS, *INTS, *FLOATS, "bool"])

    def any_type(self, nested=1):
        if self.types and self.r.random() < 0.4 / nested:
            return self.r.choice(self.types)
        if self.r.random() < 0.12:
            return Array(self.scalar() if self.r.random() < 0.7 or not self.types else self.r.choice(self.types), self.r.choice((1, 2, 3, 5)))
        return self.scalar()

    # ---- expressions: `env` is a list of (text of a place, its type)
    def literal(self, ty):
        r = self.r
        if ty == "bool":
            return r.choice(("true", "false"))
        if ty in INTS:
            signed, bits = INTS[ty]
            low, high = (-(1 << (bits - 1)), (1 << (bits - 1)) - 1) if signed else (0, (1 << bits) - 1)
            v = r.choice((0, 1, 2, 7, low, high, high - 1, r.randint(low, high), r.randint(0, 100)))
            return f"{ty}({v})"
        if ty in FLOATS:
            return f"{ty}({r.choice(('0.0', '1.0', '-1.5', '0.1', '3.25e10', '-7.0e-12', '123456.789', '2.0'))})"
        if isinstance(ty, Array):
            return f"{ty.name}({', '.join(self.literal(ty.of) for _ in range(ty.count))})"
        if isinstance(ty, Struct):
            return f"{ty.name}({', '.join(f'{n} : {self.literal(t)}' for n, t in ty.fields)})"
        return self.variant(ty, lambda t: self.literal(t))

    def leaf(self, ty):
        """A literal in a body. Most are known at run time alone, or the evaluator computes what is made of them."""
        if ty in INTS and not self.checked and self.r.random() < 0.3:
            return self.literal(ty)
        return f"_r_{ty}({self.literal(ty)})" if isinstance(ty, str) else self.literal(ty)

    def variant(self, ty, value):
        n, parts = self.r.choice(ty.variants)
        inner = ", ".join(f"p{k} : {value(t)}" for k, t in enumerate(parts))
        return f"{ty.name}.{n}({inner})" if parts else f"{ty.name}.{n}"

    def places(self, env, ty):
        """The places of type `ty` in reach: a local, a field, an element."""
        found, todo = [], [(text, t, 0) for text, t in env]
        while todo:
            text, t, depth = todo.pop()
            if name(t) == name(ty):
                found.append(text)
            if depth < 3 and isinstance(t, Struct):
                todo += [(f"{text}.{n}", ft, depth + 1) for n, ft in t.fields]
            if depth < 3 and isinstance(t, Array):
                todo.append((f"{text}(usize({self.r.randrange(t.count)}))", t.of, depth + 1))
        return found

    def expr(self, env, ty, depth):
        r = self.r
        here = self.places(env, ty)
        if depth <= 0 or r.random() < 0.15:
            return r.choice(here) if here and r.random() < 0.85 else self.leaf(ty)
        sub = lambda t: self.expr(env, t, depth - 1)
        kind = r.random()
        if kind < 0.1:
            return f"cond({sub('bool')} => {sub(ty)}, true => {sub(ty)})"
        if kind < 0.2:
            able = [f for f in self.fns if name(f[2]) == name(ty) and f[0] not in self.may_end]
            if able:
                return self.call(r.choice(able), lambda t: sub(t), env)
        if kind < 0.28:
            enums = [(p, t) for t in self.types if isinstance(t, Enum) for p in self.places(env, t)]
            if enums:
                return self.match(env, *r.choice(enums), ty, depth - 1)
        if ty == "bool":
            t = self.scalar()
            if t == "bool":
                return r.choice((f"({sub('bool')} && {sub('bool')})", f"({sub('bool')} || {sub('bool')})", f"(!{sub('bool')})"))
            return f"({sub(t)} {r.choice(('<', '<=', '>', '>=', '==', '!='))} {sub(t)})"
        if ty in INTS:
            return self.integer(ty, sub)
        if ty in FLOATS:
            if r.random() < 0.3:
                return f"{ty}({sub(r.choice([*INTS, *(f for f in FLOATS if f != ty)]))})"
            return f"({sub(ty)} {r.choice('+-*/')} {sub(ty)})"
        if isinstance(ty, Array):
            return f"{ty.name}({', '.join(sub(ty.of) for _ in range(ty.count))})"
        if isinstance(ty, Struct):
            return f"{ty.name}({', '.join(f'{n} : {sub(t)}' for n, t in ty.fields)})"
        return self.variant(ty, sub)

    def integer(self, ty, sub):
        r = self.r
        signed, bits = INTS[ty]
        kind = r.randrange(9)
        a = sub(ty)
        if self.checked and kind < 3:
            return f"({a} {r.choice('+-*')} {sub(ty)})"
        if kind < 3:
            return f"{a}.{r.choice(('wrapping_add', 'wrapping_sub', 'wrapping_mul', 'saturating_add', 'saturating_sub'))}({sub(ty)})"
        if kind == 3:
            return f"({a} {r.choice('&|^')} {sub(ty)})"
        if kind == 4:
            return f"({a} {r.choice(('<<', '>>'))} ({sub('u32')} & u32({bits - 1})))"
        if kind == 5:
            return f"{a}.{r.choice(('checked_div', 'checked_rem', 'checked_add', 'checked_mul'))}({sub(ty)}).unwrap_or({sub(ty)})"
        if kind == 6:
            return f"{ty}({sub(r.choice([t for t in INTS if t != ty]))})"
        if kind == 7:
            return r.choice((f"{a}.rotate_left({sub('u32')} & u32({bits - 1}))", f"{a}.wrapping_{'neg' if signed else 'add'}({'' if signed else a})", f"{ty}({a}.count_ones())"))
        return f"cond({sub('bool')} => {a}, true => {sub(ty)})"

    def match(self, env, place, enum, ty, depth):
        arms = []
        for n, parts in enum.variants:
            names = [f"q{depth}{k}" for k in range(len(parts))]
            inner = env + [(f"{q}.*", t) for q, t in zip(names, parts)]
            arms.append(f".{n}{'(' + ', '.join(names) + ')' if parts else ''} => {self.expr(inner, ty, depth)}")
        return f"match(&{place}, {', '.join(arms)})"

    def call(self, fn, value, env):
        index, params, _ = fn
        args = []
        for way, t in params:
            if way == "&":
                here = [p for p in self.places(env, t) if "(" not in p]
                args.append(f"&{self.r.choice(here)}" if here else f"&{self.literal(t)}")
            else:
                args.append(value(t))
        return f"g{index}({', '.join(args)})"

    # ---- a function
    def function(self, i):
        r = self.r
        self.checked = r.random() < 0.05
        if self.checked:
            self.may_end.add(i)
        params = [(r.choice(("", "", "", "&")), self.any_type()) for _ in range(r.choice((0, 1, 2, 3, 4, 7, 10)))]
        params = [("" if way == "&" and t == "bool" else way, t) for way, t in params]
        result = self.any_type()
        env = [(f"a{k}.*" if way else f"a{k}", t) for k, (way, t) in enumerate(params)]
        lines, writable = [], []
        for k in range(r.choice((1, 2, 3))):
            t = self.any_type()
            lines.append(f"(mut(v{k}) : {name(t)}) = {self.expr(env, t, 2)};")
            env.append((f"v{k}", t))
            writable.append((f"v{k}", t))
        for k in range(r.choice((1, 2, 4))):
            lines += self.statement(env, writable, k)
        text = "\n  ".join(lines)
        heads = ", ".join(f"a{k} : {way}{name(t)}" for k, (way, t) in enumerate(params))
        self.out.append(f"g{i} :: (fn({heads}) -> {name(result)})({{\n  {text}\n  {self.expr(env, result, 3)}\n}});")
        self.fns.append((i, params, result))

    def statement(self, env, writable, k):
        r = self.r
        root, t = r.choice(writable)
        targets = [(root, t)]
        while isinstance(targets[-1][1], (Struct, Array)) and r.random() < 0.8:
            text, t = targets[-1]
            if isinstance(t, Struct):
                n, ft = r.choice(t.fields)
                targets.append((f"{text}.{n}", ft))
            else:
                targets.append((f"{text}(usize({r.randrange(t.count)}))", t.of))
        place, t = targets[-1]
        # The value stands in a local of its own: it may read what is written.
        store = lambda inner, d: f"n{k} := {self.expr(inner, t, d)};\n    {place} = n{k};"
        kind = r.randrange(5)
        if kind == 0:
            return [f"for(i32(0) .. i32({r.randint(1, 6)}), i{k} => {{\n    {store(env + [(f'i{k}', 'i32')], 2)}\n  }});"]
        if kind == 1:
            return [f"if({self.expr(env, 'bool', 2)}, {{\n    {store(env, 2)}\n  }});"]
        if kind == 2:
            shared = [(p, u) for p, u in env if "." not in p][:3]
            u = self.scalar()
            caught = ", ".join(p for p, _ in shared)
            return [
                f"(c{k} : Impl(Fn(x : {u}) -> {name(t)})) = ({{ {caught} }}(x) => {self.expr(shared + [('x', u)], t, 2)});",
                f"n{k} := c{k}({self.literal(u)});",
                f"{place} = n{k};",
            ]
        if kind == 3 and t in INTS:
            return [f"for(_steps(i32({r.randint(1, 5)})), s{k} => {{\n    {place} = {place}.wrapping_add({t}(s{k}));\n  }});"]
        return [f"_touch(&mut {place});" if kind == 4 and t == "i32" else f"{{\n    {store(env, 3)}\n  }};"]

    # ---- what is printed
    def shown(self, text, ty, depth=0):
        if isinstance(ty, str):
            return f"${{{text}}}"
        if isinstance(ty, Struct):
            return "(" + " ".join(self.shown(f"{text}.{n}", t, depth) for n, t in ty.fields) + ")"
        if isinstance(ty, Array):
            return "[" + " ".join(self.shown(f"{text}(usize({k}))", ty.of, depth) for k in range(ty.count)) + "]"
        return f"${{show_{ty.name}(&{text})}}"

    def text(self):
        lines = ['{ println } :: import("std/fmt");', '{ String } :: import("std/string");', 'import("std/math");']
        for t in self.types:
            if isinstance(t, Struct):
                lines.append(f"{t.name} :: struct({', '.join(f'{n} : {name(u)}' for n, u in t.fields)});")
            else:
                lines.append(f"{t.name} :: enum({', '.join(n + ('(' + ', '.join(f'p{k} : {name(u)}' for k, u in enumerate(ps)) + ')' if ps else '') for n, ps in t.variants)});")
            lines.append(f"derive({t.name}, Copy, Clone);")
            if isinstance(t, Enum):
                arms = ", ".join(
                    f".{n}{'(' + ', '.join(f'p{k}' for k in range(len(ps))) + ')' if ps else ''} => `{n}{''.join(' ' + self.shown(f'p{k}.*', u) for k, u in enumerate(ps))}`" for n, ps in t.variants
                )
                lines.append(f"show_{t.name} :: (fn(e : &{t.name}) -> String)(match(e, {arms}));")
        lines.append("_steps :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(gen({ n }() => { mut(i) := i32(0); while(i < n, { yield(i.wrapping_mul(i)); i = (i + i32(1)); }); }));")
        lines += [f"_r_{t} :: (fn(x : {t}) -> {t})(x);" for t in (*INTS, *FLOATS, "bool")]
        lines.append("_touch :: (fn(x : &mut i32) -> unit)({ x.* = x.*.wrapping_mul(i32(-1640531527)); });")
        lines += self.out
        for i, params, result in self.fns:
            calls = []
            for _ in range(4):
                args = ", ".join(f"{way}{self.literal(t)}" for way, t in params)
                calls.append(f"  {{ r := g{i}({args}); println(`g{i} {self.shown('r', result)}`); }};")
            lines.append(f"run{i} :: (fn() -> unit)({{\n" + "\n".join(calls) + "\n});")
        lines.append("main :: (fn() -> unit)({\n" + "\n".join(f"  run{i}();" for i in sorted(range(len(self.fns)), key=lambda i: i in self.may_end)) + "\n});\nexport(main);")
        return "\n".join(lines) + "\n"


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("yo")
    p.add_argument("--count", type=int, default=8)
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--functions", type=int, default=40)
    p.add_argument("--jobs", type=int, default=2)
    p.add_argument("--cc", default="clang")
    p.add_argument("--std-path", default=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "std"))
    p.add_argument("--no-sanitize", action="store_true")
    p.add_argument("--keep", help="write the programs that differ, or are refused, here")
    a = p.parse_args()
    a.yo = os.path.abspath(a.yo)
    asan = [] if a.no_sanitize else ["--sanitize", "address"]
    c, yir, llvm = {"YO_BACKEND": "c", "YO_EMIT_VIA": "tree"}, {"YO_BACKEND": "c", "YO_EMIT_VIA": "yir"}, {"YO_BACKEND": "llvm"}
    forms = [("C", c, ["--optimize", "0"]), ("C from YIR", yir, ["--optimize", "0"]), ("LLVM", llvm, ["--optimize", "0", *asan]), ("LLVM", llvm, ["--optimize", "2"])]

    def one(seed):
        d = tempfile.mkdtemp(prefix="backend-programs.")
        source = os.path.join(d, "a.yo")
        with open(source, "w") as f:
            f.write(Program(seed, a.functions).text())
        said, verdict = [], "same"
        for k, (printer, knobs, options) in enumerate(forms):
            exe = os.path.join(d, f"a{k}")
            env = dict(os.environ, **knobs, ASAN_OPTIONS="detect_leaks=0")
            c = subprocess.run([a.yo, "compile", source, "--std-path", a.std_path, "--cc", a.cc, *options, "-o", exe], env=env, cwd=d, capture_output=True, text=True, errors="replace")
            if not (os.path.exists(exe) or os.path.exists(exe + ".exe")):
                lines = [x for x in (c.stdout + c.stderr).splitlines() if x.strip()]
                first = next((i for i, x in enumerate(lines) if "error" in x), max(0, len(lines) - 14))
                verdict = f"REFUSED, {printer}: rc {c.returncode}\n" + "\n".join(lines[first : first + 14])
                break
            r = subprocess.run([exe], env=env, cwd=d, capture_output=True, text=True, errors="replace", timeout=600)
            said.append((r.returncode, r.stdout, r.stderr if r.returncode else ""))
            if said[k] != said[0]:
                here, there = said[k][1].splitlines(), said[0][1].splitlines()
                at = next((i for i, (x, y) in enumerate(zip(here, there)) if x != y), min(len(here), len(there)))
                verdict = f"DIFFERENT, {printer} {' '.join(options)}: rc {said[k][0]} and {said[0][0]} through C, line {at + 1}\n  C          {there[at:at + 1]}\n  {printer:10} {here[at:at + 1]}\n  {said[k][2][:600]}"
                break
        if verdict != "same" and a.keep:
            os.makedirs(a.keep, exist_ok=True)
            shutil.copy(source, os.path.join(a.keep, f"seed{seed}.yo"))
        lines = said[0][1].count("\n") if said else 0
        shutil.rmtree(d, ignore_errors=True)
        return seed, verdict, lines, said[0][0] if said else None

    worst = 0
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        for seed, verdict, lines, rc in pool.map(one, range(a.seed, a.seed + a.count)):
            print(f"seed {seed}: {verdict} ({lines} lines, rc {rc})", flush=True)
            worst = max(worst, 0 if verdict == "same" else 2 if verdict.startswith("REFUSED") else 1)
    return worst


sys.exit(main())
