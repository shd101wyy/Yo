#!/usr/bin/env python3
"""The second implementation for `std/big-nat` (PROOF_KERNEL K1): CPython's `int`.

Writes `tests/fixtures/big-nat-oracle-cases.yo`, a Yo module of cases whose
expected values come from Python's integers, and `tests/big-nat-oracle.test.yo`
checks that BigNat computes the same. The generator does no arithmetic of its
own: every expected value is `+`, `-`, `*`, `divmod`, `math.gcd`, `pow`, `&`,
`|`, `^`, `<<`, `>>`, a comparison, or `str`, `hex`, `oct`, `bin` of a Python
`int`. The inputs are deterministic: fixed edge values, and seeded values drawn
with `random.Random(20261220).getrandbits` (no `randrange`, whose algorithm
may change between Python versions).

    python3 -I scripts/big-nat-oracle.py --write   # regenerate the fixture
    python3 -I scripts/big-nat-oracle.py --check   # rc 1 when the fixture differs
    python3 -I scripts/big-nat-oracle.py --list    # the row count per operation

CI runs `--check` in the `tree-hygiene` job, so every battery recomputes each
expected value with Python before Yo is asked to match it.
"""
import math
import os
import random
import sys

FIXTURE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tests", "fixtures", "big-nat-oracle-cases.yo")
SEED = 20261220
LIMB = 1 << 32


def limbs_value(*digits):
    """The value whose base-2^32 digits, least significant first, are `digits`."""
    v = 0
    for i, d in enumerate(digits):
        v |= d << (32 * i)
    return v


def fib(n):
    a, b = 0, 1
    for _ in range(n):
        a, b = b, a + b
    return a


def fixed_values():
    vals = [0, 1, LIMB - 1, LIMB, (1 << 64) - 1, 1 << 64]
    for k in (8, 16, 31, 32, 33, 63, 64, 65, 127, 128, 255, 256, 511, 512, 1023, 1024, 2047, 2048):
        vals += [(1 << k) - 1, 1 << k, (1 << k) + 1]
    for k in list(range(1, 41)) + [100]:
        vals += [10**k - 1, 10**k, 10**k + 1]
    for n in range(1, 9):
        vals.append((1 << (32 * n)) - 1)  # all-ones limbs
    for n in (50, 93, 94, 100, 200, 300, 500, 1000):
        vals.append(fib(n))
    out = []
    for v in vals:
        if v not in out:
            out.append(v)
    return out


def special_pairs():
    """Pairs chosen for an edge: carries, borrows, equal operands, Knuth D's
    corrections, the worst cases of Euclid."""
    pairs = []
    for n in (1, 2, 3, 4, 8):
        top = 1 << (32 * n)
        pairs += [(top - 1, 1), (top, 1), (top - 1, top - 1), (top, top - 1), (top - 1, top)]
    for v in (0, 1, LIMB - 1, 1 << 64, (1 << 256) - 1):
        pairs.append((v, v))
    for k in (9, 19, 20, 38, 100):
        pairs += [(10**k + 1, 10**k - 1), (10**k - 1, 10**k + 1), (10**k, 10**k)]
    # Knuth D: the estimate corrected (add back, and lowered twice), and a
    # divisor whose top limb is 0xFFFFFFFF (no normalization shift).
    pairs += [
        (limbs_value(0, 0, 0x80000000, 0x7FFFFFFF), limbs_value(1, 0, 0x80000000)),
        (limbs_value(0, 0xFFFE, 0, 0x8000), limbs_value(0xFFFF, 0, 0x8000)),
        (limbs_value(0, 0xFFFFFFFE, 0, 0x80000000), limbs_value(0xFFFF, 0, 0x80000000)),
        (limbs_value(0, 0xFFFFFFFE, 0, 0x80000000), limbs_value(0xFFFFFFFF, 0, 0x80000000)),
        (limbs_value(0, 0, 0, 0x7FFFFFFF), limbs_value(0xFFFFFFFF, 0xFFFFFFFF, 0x80000000)),
        (limbs_value(0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFE), limbs_value(1, 0xFFFFFFFF)),
        ((1 << 256) - 1, limbs_value(0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF)),
        ((1 << 512) - 1, (1 << 64) - 1),
    ]
    for n in (93, 300, 1000):
        pairs.append((fib(n), fib(n - 1)))
    pairs += [(1 << 2048, 3), (3, 1 << 2048), (0, (1 << 100) + 7), ((1 << 100) + 7, 0)]
    return pairs


class Draw:
    """Seeded values in four sizes: one limb, 2 to 4, 7 to 35, and one time in
    ten 36 to 64 limbs (at most 2,048 bits). A quarter of the limbs are all
    ones and an eighth are zero, so carries and borrows run."""

    def __init__(self, seed):
        self.rng = random.Random(seed)

    def bits(self, k):
        return self.rng.getrandbits(k)

    def below(self, n):
        return self.bits(32) % n

    def limbs(self, n):
        v = 0
        for i in range(n):
            pick = self.below(8)
            d = 0xFFFFFFFF if pick < 2 else (0 if pick == 2 else self.bits(32))
            if i == n - 1 and d == 0:
                d = 1
            v |= d << (32 * i)
        return v

    def nat(self):
        k = self.below(10)
        if k < 3:
            n = 1
        elif k < 6:
            n = 2 + self.below(3)
        elif k < 9:
            n = 7 + self.below(29)
        else:
            n = 36 + self.below(29)
        return self.limbs(n)


def seeded_pairs(draw, count):
    out = []
    for i in range(count):
        a = draw.nat()
        b = draw.nat()
        r = i % 3
        if r == 1:
            a, b = (a, b) if a >= b else (b, a)  # a above b
        elif r == 2:
            a, b = (a, b) if a <= b else (b, a)  # a below b
        out.append((a, b))
    return out


def order(c):
    return "less" if c < 0 else ("equal" if c == 0 else "greater")


def cases():
    """Every operation's rows: (op, [(a, b, out0, out1), ...]), strings only."""
    draw = Draw(SEED)
    sp = special_pairs()
    binary = {}

    def rows(pairs, f):
        return [f(a, b) for a, b in pairs]

    for op in ("add", "checked_sub", "saturating_sub", "mul", "div_rem", "gcd", "and", "or", "xor", "cmp"):
        pairs = sp + seeded_pairs(draw, 30)
        if op == "div_rem":
            pairs = [(a, b) for a, b in pairs if b != 0]
        if op == "gcd":
            # Euclid costs a division a step: keep its operands to 1,024 bits.
            pairs = [(a, b) for a, b in pairs if a.bit_length() <= 1024 and b.bit_length() <= 1024]
        binary[op] = pairs

    out = []
    out.append(("add", rows(binary["add"], lambda a, b: (str(a), str(b), str(a + b), ""))))
    out.append(("checked_sub", rows(binary["checked_sub"], lambda a, b: (str(a), str(b), str(a - b) if a >= b else "none", ""))))
    out.append(("saturating_sub", rows(binary["saturating_sub"], lambda a, b: (str(a), str(b), str(max(a - b, 0)), ""))))
    out.append(("mul", rows(binary["mul"], lambda a, b: (str(a), str(b), str(a * b), ""))))
    out.append(("div_rem", rows(binary["div_rem"], lambda a, b: (str(a), str(b), str(divmod(a, b)[0]), str(divmod(a, b)[1])))))
    out.append(("gcd", rows(binary["gcd"], lambda a, b: (str(a), str(b), str(math.gcd(a, b)), ""))))
    out.append(("and", rows(binary["and"], lambda a, b: (str(a), str(b), str(a & b), ""))))
    out.append(("or", rows(binary["or"], lambda a, b: (str(a), str(b), str(a | b), ""))))
    out.append(("xor", rows(binary["xor"], lambda a, b: (str(a), str(b), str(a ^ b), ""))))
    out.append(("cmp", rows(binary["cmp"], lambda a, b: (str(a), str(b), order((a > b) - (a < b)), ""))))

    # Shifts: counts 0, 1, 31, 32, 33, the value's bit length, a seeded count;
    # right shifts also by 4294967295 (a left shift that far is 512 MiB).
    shift_vals = [v for v in fixed_values() if v.bit_length() <= 2048][::9] + [draw.nat() for _ in range(6)]
    shl, shr = [], []
    for v in shift_vals:
        counts = [0, 1, 31, 32, 33, v.bit_length(), draw.below(300)]
        for n in counts[: 3 + (len(shl) % 5)]:
            shl.append((str(v), str(n), str(v << n), ""))
        for n in counts[: 3 + (len(shr) % 5)] + [4294967295]:
            shr.append((str(v), str(n), str(v >> n), ""))
    out.append(("shl", shl))
    out.append(("shr", shr))

    # pow: exponents 0, 1, 2, 17 and 65536 on 0, 1, 2; seeded bases of one or
    # two limbs with exponents below 40.
    pw = []
    for base in (0, 1, 2):
        for e in (0, 1, 2, 17, 65536):
            pw.append((str(base), str(e), str(pow(base, e)), ""))
    for i in range(20):
        base = draw.limbs(1 + draw.below(2))
        e = draw.below(40)
        pw.append((str(base), str(e), str(pow(base, e)), ""))
    out.append(("pow", pw))

    # Text out, in the radixes Python writes: 2, 8, 10 and 16.
    text_vals = [v for v in fixed_values() if v.bit_length() <= 1024][::7]
    to_text = []
    for v in text_vals:
        to_text.append((str(v), "2", bin(v)[2:], ""))
        to_text.append((str(v), "8", oct(v)[2:], ""))
        to_text.append((str(v), "10", str(v), ""))
        to_text.append((str(v), "16", hex(v)[2:], ""))
    out.append(("to_str_radix", to_text))

    # Text in: the same strings, with leading zeros, a `+`, upper-case hex;
    # then the invalid forms, each with the variant the grammar gives it.
    from_text = []
    for i, v in enumerate(text_vals):
        for radix, digits in ((2, bin(v)[2:]), (8, oct(v)[2:]), (10, str(v)), (16, hex(v)[2:])):
            forms = [digits, "000" + digits, "+" + digits]
            if radix == 16:
                forms.append(digits.upper())
            pick = forms[i % len(forms)]
            from_text.append((pick, str(radix), str(v), ""))
    invalid = [
        ("", 10, "err:Empty"), ("+", 10, "err:Empty"), ("+", 16, "err:Empty"),
        ("-1", 10, "err:InvalidDigit"), ("-0", 10, "err:InvalidDigit"), (" 1", 10, "err:InvalidDigit"),
        ("1 ", 10, "err:InvalidDigit"), ("1_000", 10, "err:InvalidDigit"), ("0x10", 16, "err:InvalidDigit"),
        ("12a", 10, "err:InvalidDigit"), ("102", 2, "err:InvalidDigit"), ("8", 8, "err:InvalidDigit"),
        ("g", 16, "err:InvalidDigit"), ("G", 16, "err:InvalidDigit"), ("++1", 10, "err:InvalidDigit"),
        ("1.5", 10, "err:InvalidDigit"), ("1", 1, "err:InvalidRadix"), ("1", 0, "err:InvalidRadix"),
        ("1", 37, "err:InvalidRadix"), ("", 37, "err:InvalidRadix"),
    ]
    for s, radix, want in invalid:
        from_text.append((s, str(radix), want, ""))
    out.append(("from_str_radix", from_text))

    # The ten integers: into BigNat (the bounds and -1), and out of it (0,
    # MAX and MAX + 1), each answer `err` or the value. `usize` and `isize`
    # have a row set for each word size; the test runs the target's.
    widths = [("u8", 8, False), ("u16", 16, False), ("u32", 32, False), ("u64", 64, False), ("usize32", 32, False),
              ("usize64", 64, False),
              ("i8", 8, True), ("i16", 16, True), ("i32", 32, True), ("i64", 64, True), ("isize32", 32, True),
              ("isize64", 64, True)]
    ints_in, ints_out = [], []
    for name, w, signed in widths:
        lo = -(1 << (w - 1)) if signed else 0
        hi = (1 << (w - 1)) - 1 if signed else (1 << w) - 1
        for v in sorted({lo, -1 if signed else 0, 0, 1, hi}):
            ints_in.append((str(v), name, "err" if v < 0 else str(v), ""))
        for v in (0, 1, hi, hi + 1, 1 << 100):
            ints_out.append((str(v), name, str(v) if v <= hi else "err", ""))
    out.append(("int_in", ints_in))
    out.append(("int_out", ints_out))
    return out


HEADER = """// GENERATED by scripts/big-nat-oracle.py --write; do not edit. CI's
// `python3 -I scripts/big-nat-oracle.py --check` fails when this file is not
// the generator's output. Every expected value is CPython's `int`
// (`tests/big-nat-oracle.test.yo` runs the rows).
{ ArrayList } :: import("std/collections/array-list");
/// One row: the operands and the expected answers, all as text.
BigNatCase :: struct(a : &(str, static), b : &(str, static), out0 : &(str, static), out1 : &(str, static));
"""


def render():
    parts = [HEADER]
    names = []
    for op, rows in cases():
        fn = f"{op}_cases"
        names.append(fn)
        parts.append(f"{fn} :: (fn() -> ArrayList(BigNatCase))(\n  ArrayList(BigNatCase).from(\n    [\n")
        lines = []
        for a, b, o0, o1 in rows:
            lines.append(f'      BigNatCase(a : "{a}", b : "{b}", out0 : "{o0}", out1 : "{o1}")')
        parts.append(",\n".join(lines) + "\n")
        parts.append("    ]\n  )\n);\n")
    parts.append(f"export(BigNatCase, {', '.join(names)});\n")
    return "".join(parts)


def main(argv):
    # 2^65536 has 19,729 decimal digits; Python 3.11+ caps str(int) at 4,300.
    if hasattr(sys, "set_int_max_str_digits"):
        sys.set_int_max_str_digits(0)
    if len(argv) != 2 or argv[1] not in ("--write", "--check", "--list"):
        print(__doc__)
        return 2
    mode = argv[1]
    if mode == "--list":
        total = 0
        for op, rows in cases():
            print(f"{op}\t{len(rows)}")
            total += len(rows)
        print(f"total\t{total}")
        return 0
    text = render()
    if mode == "--write":
        with open(FIXTURE, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print(f"big-nat-oracle: wrote {os.path.relpath(FIXTURE)} ({len(text.encode('utf-8'))} bytes)")
        return 0
    try:
        with open(FIXTURE, encoding="utf-8", newline="") as f:
            have = f.read()
    except OSError as e:
        print(f"big-nat-oracle: cannot read {FIXTURE}: {e}")
        return 1
    if have == text:
        print("big-nat-oracle: the fixture is the generator's output")
        return 0
    want_lines, have_lines = text.split("\n"), have.split("\n")
    for i in range(max(len(want_lines), len(have_lines))):
        w = want_lines[i] if i < len(want_lines) else "<end of file>"
        h = have_lines[i] if i < len(have_lines) else "<end of file>"
        if w != h:
            print(f"big-nat-oracle: tests/fixtures/big-nat-oracle-cases.yo differs from the generator at line {i + 1}")
            print(f"  generator: {w[:200]}")
            print(f"  fixture:   {h[:200]}")
            break
    print("big-nat-oracle: run `python3 -I scripts/big-nat-oracle.py --write` and commit the result")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
