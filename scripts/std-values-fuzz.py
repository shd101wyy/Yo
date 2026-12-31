#!/usr/bin/env python3
"""std's numbers, strings and format specs against Python.

Each case is one expression on random values: the integer methods (wrapping,
checked, saturating, overflowing, Euclidean, shifts, rotations, bit counts, roots,
logarithms, conversions), `parse`, the string methods on text of several scripts,
the text of a float, and `${x:spec}` on all of them. Python computes the answer.

    scripts/std-values-fuzz.py --yo <yo> --seed 1 --seeds 2 --cases 100

`--cases` counts random values, each with up to 12 expressions. `--keep <dir>`
leaves the programs there. An expression that the compiler refuses is reported and
left out. Exit code 1 when an answer differs or an expression was refused.

Where Yo's rule is its own: `midpoint` rounds down, `0` does nothing under an
explicit alignment, a negative number in another radix is a sign and its magnitude,
and a float has the fewest digits that read back (docs/en-US/STRINGS.md).
"""

import argparse
import decimal
import math
import os
import random
import re
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# name: (signed, bits)
INTEGERS = {f"{s}{b}": (s == "i", b) for s in "iu" for b in (8, 16, 32, 64)}
INTEGERS.update(usize=(False, 64), isize=(True, 64))
LETTERS = ["a", "b", "ab", "ba", "é", "日", "😀", " ", "A", "ß", "x"]
FLOATS = [0.1, 1.5, 2.5, 0.5, 1e21, 1e-7, 123456789.125, 1 / 3, 1e15, 1e16, 1e17, 0.0, 100.0]

HEADER = """{ println, Display } :: import("std/fmt");
{ String } :: import("std/string");
_ :: import("std/math");
of_text :: (fn(x : &(str, static)) -> &(str, static))(x);
text_or_none :: (fn(x : Option(&str)) -> String)(match(x, .Some(s) => String.from(s), .None => String.from("none")));
joined :: (fn(generic(I : Type), it : I, where(I <: Iterator), where(I.Item <: Display)) -> String)({
  mut(rest) := it; mut(out) := String.new(); mut(first) := true;
  while(true, match(rest.next(), .Some(x) => { if(!first, out.push_str("|")); first = false; t := `${x}`; out.push_str(t.as_str()); }, .None => { break; }));
  out
});
"""

# How the value of an expression is printed: `value`, `option`, `result`, `pair`
# (a tuple of two), `text` (in brackets), `template` (one with backticks, which
# another template cannot hold).
PRINT = {
    "value": "println(`{i} ${{{e}}}`);",
    "option": 'match({e}, .Some(z) => println(`{i} ${{z}}`), .None => println("{i} none"));',
    "result": 'match({e}, .Ok(z) => println(`{i} ${{z}}`), .Err(_) => println("{i} none"));',
    "pair": "{{ q := {e}; println(`{i} ${{q.0}} ${{q.1}}`); }};",
    "text": "println(`{i} [${{{e}}}]`);",
    "template": "{{ q := {e}; println(`{i} [${{q}}]`); }};",
}


def truth(b):
    return "true" if b else "false"


def limits(t):
    signed, bits = INTEGERS[t]
    return (-(1 << (bits - 1)), (1 << (bits - 1)) - 1) if signed else (0, (1 << bits) - 1)


def fits(t, v):
    low, high = limits(t)
    return low <= v <= high


def wrapped(t, v):
    signed, bits = INTEGERS[t]
    v &= (1 << bits) - 1
    return v - (1 << bits) if signed and v >> (bits - 1) else v


def saturated(t, v):
    low, high = limits(t)
    return max(low, min(high, v))


def or_none(t, v):
    return v if fits(t, v) else "none"


def quotient(a, b):
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q


def aligned(body, width, align, fill):
    left = {"<": 0, ">": width - len(body), "^": (width - len(body)) // 2}[align]
    return body if width <= len(body) else fill * left + body + fill * (width - len(body) - left)


def float_text(x):
    """The fewest digits that read back: std/fmt/float.yo."""
    digits = next(p for p in range(1, 18) if float("%.*g" % (p, x)) == x)
    return "%.*g" % (max(digits, 15), x) if abs(x) >= sys.float_info.min or x == 0 else "%.*g" % (digits, x)


class Cases:
    def __init__(self, seed):
        self.random = random.Random(seed)
        self.cases = []  # (expression, what is printed, how)

    def take(self, cases, most):
        self.cases += self.random.sample(cases, min(most, len(cases)))

    def integer(self, t):
        low, high = limits(t)
        kind = self.random.random()
        if kind < 0.35:
            return self.random.choice([low, low + 1, high, high - 1, 0, 1, 2, high // 2, high // 2 + 1] + ([-1, -2] if low < 0 else []))
        return saturated(t, self.random.randrange(-20, 21)) if kind < 0.6 else self.random.randint(low, high)

    def integers(self):
        r = self.random
        t = r.choice(list(INTEGERS))
        signed, bits = INTEGERS[t]
        a, b = self.integer(t), self.integer(t)
        n = r.choice([0, 1, bits - 1, bits, bits + 1, r.randrange(0, 2 * bits + 3)])
        e = r.randrange(0, 9)

        def literal(v):
            return f"of_{t}({t}.MIN)" if v == limits(t)[0] and v < 0 else f"of_{t}({t}({v}))"

        x, y, by, to = literal(a), literal(b), f"of_u32(u32({n}))", f"of_u32(u32({e}))"
        raw = a & ((1 << bits) - 1)
        digits = format(raw, f"0{bits}b")
        turn = n % bits
        out = []
        for name, v in (("add", a + b), ("sub", a - b), ("mul", a * b)):
            out += [
                (f"{x}.wrapping_{name}({y})", wrapped(t, v), "value"),
                (f"{x}.checked_{name}({y})", or_none(t, v), "option"),
                (f"{x}.saturating_{name}({y})", saturated(t, v), "value"),
                (f"{x}.overflowing_{name}({y})", f"{wrapped(t, v)} {truth(not fits(t, v))}", "pair"),
            ]
        if b != 0:
            q = quotient(a, b)
            rest = a - b * q
            euclid_rest = a % abs(b)
            euclid = (a - euclid_rest) // b
            out += [
                (f"{x}.wrapping_div({y})", wrapped(t, q), "value"),
                (f"{x}.saturating_div(&{y})", saturated(t, q), "value"),
                (f"{x}.wrapping_rem(&{y})", rest, "value"),
                (f"{x}.checked_div_euclid({y})", or_none(t, euclid), "option"),
                (f"{x}.checked_div({y})", or_none(t, q), "option"),
                (f"{x}.checked_rem({y})", rest if fits(t, q) else "none", "option"),
            ]
            if fits(t, q):
                out += [
                    (f"({x} / {y})", q, "value"),
                    (f"({x} % {y})", rest, "value"),
                    (f"{x}.rem_euclid({y})", euclid_rest, "value"),
                    (f"{x}.div_euclid({y})", euclid, "value"),
                ]
        else:
            out += [(f"{x}.checked_div({y})", "none", "option"), (f"{x}.checked_rem({y})", "none", "option")]
        out += [
            (f"{x}.wrapping_shl({by})", wrapped(t, a << turn), "value"),
            (f"{x}.wrapping_shr({by})", a >> turn, "value"),
            (f"{x}.checked_shl({by})", "none" if n >= bits else wrapped(t, a << n), "option"),
            (f"{x}.checked_shr({by})", "none" if n >= bits else a >> n, "option"),
            (f"{x}.rotate_left({by})", wrapped(t, (raw << turn) | (raw >> (bits - turn))), "value"),
            (f"{x}.rotate_right({by})", wrapped(t, (raw >> turn) | (raw << (bits - turn))), "value"),
            (f"{x}.reverse_bits()", wrapped(t, int(digits[::-1], 2)), "value"),
            (f"{x}.swap_bytes()", wrapped(t, int.from_bytes(raw.to_bytes(bits // 8, "big"), "little")), "value"),
            (f"{x}.count_ones()", digits.count("1"), "value"),
            (f"{x}.leading_zeros()", bits - len(digits.lstrip("0")), "value"),
            (f"{x}.leading_ones()", bits - len(digits.lstrip("1")), "value"),
            (f"{x}.trailing_zeros()", bits - len(digits.rstrip("0")), "value"),
            (f"{x}.trailing_ones()", bits - len(digits.rstrip("1")), "value"),
            (f"{x}.wrapping_pow({to})", wrapped(t, a**e), "value"),
            (f"{x}.checked_pow({to})", or_none(t, a**e), "option"),
            (f"{x}.saturating_pow({to})", saturated(t, a**e), "value"),
            (f"{x}.midpoint({y})", (a + b) // 2, "value"),
            (f"({x} & {y})", a & b, "value"),
            (f"({x} | {y})", a | b, "value"),
            (f"({x} ^ {y})", a ^ b, "value"),
            (f"(~{x})", wrapped(t, ~a), "value"),
            (f"({x} < {y})", truth(a < b), "value"),
            (f"({x} >= {y})", truth(a >= b), "value"),
            (f"`{a}`.as_str().parse({t})", a, "result"),
            (f"`{a * 3}`.as_str().parse({t})", or_none(t, a * 3), "result"),
        ]
        if a >= 0:
            out.append((f"{x}.isqrt()", math.isqrt(a), "value"))
        if a > 0:
            out += [(f"{x}.ilog2()", a.bit_length() - 1, "value"), (f"{x}.ilog10()", len(str(a)) - 1, "value")]
        if signed:
            out += [
                (f"{x}.wrapping_neg()", wrapped(t, -a), "value"),
                (f"{x}.wrapping_abs()", wrapped(t, abs(a)), "value"),
                (f"{x}.signum()", (a > 0) - (a < 0), "value"),
                (f"{x}.unsigned_abs()", abs(a), "value"),
                (f"{x}.checked_abs()", or_none(t, abs(a)), "option"),
                (f"{x}.saturating_abs()", saturated(t, abs(a)), "value"),
            ]
        else:
            out.append((f"{x}.abs_diff({y})", abs(a - b), "value"))
        other = r.choice(list(INTEGERS))
        if fits(other, a):
            out.append((f"{other}({x})", a, "value"))
        out += self.integer_spec(x, a)
        self.take(out, 12)

    def integer_spec(self, x, a):
        r = self.random
        width = r.randrange(0, 24)
        align = r.choice(["", "<", ">", "^"])
        fill = r.choice(["", "*", "-", "_"]) if align else ""
        zero = r.choice(["", "0"]) if width else ""
        plus, alternate, kind = r.choice(["", "+"]), r.choice(["", "#"]), r.choice(["", "x", "X", "b", "o"])
        spec = fill + align + plus + alternate + zero + (str(width) if width else "") + kind
        if not spec:
            return []
        sign = "-" if a < 0 else plus
        prefix = {"x": "0x", "X": "0x", "b": "0b", "o": "0o", "": ""}[kind] if alternate else ""
        digits = format(abs(a), kind or "d")
        if zero and not align:
            digits = digits.rjust(width - len(sign + prefix), "0")
        return [(f"`${{{x}:{spec}}}`", f"[{aligned(sign + prefix + digits, width, align or '>', fill or ' ')}]", "template")]

    def word(self, most):
        return "".join(self.random.choice(LETTERS) for _ in range(self.random.randrange(0, most)))

    def strings(self):
        r = self.random
        text, part, new = self.word(12), self.word(3), self.word(3)
        s, p = f'of_text("{text}")', f'"{part}"'
        out = []
        if part:
            data, wanted = text.encode(), part.encode()
            out += [
                (f"{s}.find({p})", data.find(wanted) if wanted in data else "none", "option"),
                (f"{s}.rfind({p})", data.rfind(wanted) if wanted in data else "none", "option"),
                (f'{s}.replace({p}, "{new}")', f"[{text.replace(part, new)}]", "text"),
                (f"joined({s}.split({p}))", f"[{'|'.join(text.split(part))}]", "text"),
                (f"{s}.contains({p})", truth(part in text), "value"),
                (f"text_or_none({s}.strip_prefix({p}))", f"[{text[len(part):]}]" if text.startswith(part) else "[none]", "text"),
                (f"text_or_none({s}.strip_suffix({p}))", f"[{text[:-len(part)]}]" if text.endswith(part) else "[none]", "text"),
            ]
            # Two places that overlap split otherwise from the right.
            if len(re.findall(f"(?={re.escape(part)})", text)) == text.count(part):
                out.append((f"joined({s}.rsplit({p}))", f"[{'|'.join(text.split(part)[::-1])}]", "text"))
        ascii_upper = "".join(c.upper() if c < "\x80" else c for c in text)
        width, align = r.randrange(1, 16), r.choice("<>^")
        precision = r.choice([None, r.randrange(0, 6)])
        cut = text if precision is None else text[:precision]
        out += [
            (f"{s}.starts_with({p})", truth(text.startswith(part)), "value"),
            (f"{s}.ends_with({p})", truth(text.endswith(part)), "value"),
            (f"{s}.trim()", f"[{text.strip(' ')}]", "text"),
            (f"{s}.trim_start()", f"[{text.lstrip(' ')}]", "text"),
            (f"{s}.trim_end()", f"[{text.rstrip(' ')}]", "text"),
            (f"joined({s}.split_whitespace())", f"[{'|'.join(text.split())}]", "text"),
            (f"{s}.to_uppercase()", f"[{text.upper()}]", "text"),
            (f"{s}.to_lowercase()", f"[{text.lower()}]", "text"),
            (f"{s}.to_ascii_uppercase()", f"[{ascii_upper}]", "text"),
            (f"{s}.chars().count()", len(text), "value"),
            (f"{s}.len()", len(text.encode()), "value"),
            (f"({s} < {p})", truth(text.encode() < part.encode()), "value"),
            (f"{s}.repeat(usize(2))", f"[{text * 2}]", "text"),
            (f"`${{{s}:*{align}{width}{'' if precision is None else f'.{precision}'}}}`", f"[{aligned(cut, width, align, '*')}]", "template"),
        ]
        self.take(out, 7)

    def floats(self):
        r = self.random
        kind = r.random()
        v = r.choice(FLOATS) if kind < 0.4 else r.uniform(-1000, 1000) if kind < 0.7 else math.ldexp(r.random(), r.randrange(-80, 80))
        v = -v if r.random() < 0.3 else v
        x = f"of_f64(f64({format(decimal.Decimal(repr(v)), 'f')}))"
        places, width = r.randrange(0, 8), r.randrange(1, 20)
        fixed = "%.*f" % (places, v)
        sign = "-" if fixed.startswith("-") else ""
        out = [
            (f"`${{{x}:.{places}}}`", f"[{fixed}]", "template"),
            (f"`${{{x}:0{width}.{places}}}`", f"[{sign}{fixed[len(sign):].rjust(width - len(sign), '0')}]", "template"),
            (f"`${{{x}}}`", f"[{float_text(v)}]", "template"),
            (f"`${{{x}:>{width}}}`", f"[{float_text(v).rjust(width)}]", "template"),
            (f"{x}.floor()", f"[{float_text(math.copysign(math.floor(v), v))}]", "text"),
            (f"{x}.trunc()", f"[{float_text(math.copysign(math.trunc(v), v))}]", "text"),
            (f"`{v!r}`.as_str().parse(f64)", float_text(v), "result"),
        ]
        self.take(out, 4)


def program(cases, ids):
    """The Yo program, one function a line, and the line of each case."""
    text = HEADER + "".join(f"of_{t} :: (fn(x : {t}) -> {t})(x);\n" for t in [*INTEGERS, "f64"])
    line = {}
    for i in ids:
        line[text.count("\n") + 1] = i
        expression, _, how = cases[i]
        text += f"c{i} :: (fn() -> unit)({{ {PRINT[how].format(i=i, e=expression)} }});\n"
    groups = [ids[at : at + 60] for at in range(0, len(ids), 60)]
    for g, group in enumerate(groups):
        text += f"group{g} :: (fn() -> unit)({{ {' '.join(f'c{i}();' for i in group)} }});\n"
    return text + f"main :: (fn() -> unit)({{ {' '.join(f'group{g}();' for g in range(len(groups)))} }});\nexport(main);\n", line


def run_seed(args, seed, directory):
    """Compile and run one seed's program; the number of faults."""
    made = Cases(seed)
    for _ in range(args.cases):
        made.random.choice([made.integers, made.integers, made.strings, made.strings, made.floats])()
    source, binary = os.path.join(directory, f"values{seed}.yo"), os.path.join(directory, f"values{seed}.bin")
    ids, faults = list(range(len(made.cases))), 0
    while True:
        text, lines = program(made.cases, ids)
        with open(source, "w") as f:
            f.write(text)
        command = [args.yo, "compile", source, "--std-path", args.std_path, "-o", binary]
        built = subprocess.run(command, capture_output=True, text=True, env=dict(os.environ, YO_STD=args.std_path))
        if built.returncode == 0:
            break
        output = built.stdout + built.stderr
        error = output[max(output.find("error"), 0) :]
        at = re.search(re.escape(os.path.basename(source)) + r":(\d+)", error)
        refused = at and lines.get(int(at.group(1)))
        if refused is None:
            sys.exit(f"seed {seed}: the program does not build:\n{error[:2000]}")
        faults += 1
        print(f"seed {seed}: refused {made.cases[refused][0]}: {error.split(chr(10))[0][:240]}")
        ids.remove(refused)
    ran = subprocess.run([binary], capture_output=True, text=True)
    got = dict(line.split(" ", 1) for line in ran.stdout.splitlines() if " " in line)
    for i in ids:
        expression, want, _ = made.cases[i]
        if got.get(str(i)) != str(want):
            faults += 1
            print(f"seed {seed}: {expression}\n  want {want}\n  got  {got.get(str(i))}")
    if ran.returncode != 0:
        faults += 1
        print(f"seed {seed}: the program ended with {ran.returncode}: {ran.stderr[-500:]}")
    print(f"seed {seed}: {len(ids)} expressions, {faults} faults", flush=True)
    return faults


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--yo", required=True, help="the compiler to test")
    parser.add_argument("--std-path", default=os.path.join(REPO, "std"))
    parser.add_argument("--seed", type=int, default=1, help="the first seed")
    parser.add_argument("--seeds", type=int, default=1, help="how many seeds")
    parser.add_argument("--cases", type=int, default=60, help="random values of one seed")
    parser.add_argument("--keep", help="write the programs here and leave them")
    args = parser.parse_args()
    args.yo, args.std_path = os.path.abspath(args.yo), os.path.abspath(args.std_path)
    with tempfile.TemporaryDirectory() as scratch:
        directory = args.keep or scratch
        os.makedirs(directory, exist_ok=True)
        faults = sum(run_seed(args, seed, directory) for seed in range(args.seed, args.seed + args.seeds))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
