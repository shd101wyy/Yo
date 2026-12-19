#!/usr/bin/env python3
"""The 5b C-diff oracle (plans/backlog/SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md §5.3),
for both kinds of check a proof can remove (DEFAULT_ON_VERIFICATION D14, G1a).

It fails if a safe-mode runtime guard or a spliced `ensures` assert
disappears without a proof. For each fixture it emits C twice, with
`--proved-checks erase` and with `--proved-checks keep`, and checks:

1. Soundness: every guard present in the `keep` C but missing from the
   `erase` C has each proof it needs as a `proved` obligation site in
   `yo verify --elision --format json` for the same file (same file, row,
   column and class). A signed division needs two: `divisor-nonzero` and
   `div-no-overflow`. Every `ensures failed: ... (at F:R:C)` assert missing
   from the `erase` C lies in a function whose report is `ok`.
2. Nothing else changes: every differing line of the `keep` C carries one
   of those removed guards or belongs to a removed `ensures` assert (a hunk
   that only deletes lines and holds an `ensures failed:` message), and a
   guard's hunk keeps its line count.
3. Firing: a fixture whose header says `// expect-elided: N` has exactly N
   guards removed, `// expect-erased-ensures: N` exactly N `ensures`
   asserts, and `// expect-kept-ensures: N` reports N asserts kept although
   proved; the compiler reported the same guard count, and at least as many
   erased asserts as the C lost (a function nothing calls is not emitted).
4. Twins, for a fixture that removes something: with `--target
   wasm32-wasip1` (rule 4: no guard elision off 64-bit, so only `ensures`
   asserts may go) and with no solver on a cold cache (an empty
   `YO_CACHE_DIR`, no `YO_Z3_PATH`: nothing may go), the builds must agree
   on the exit status and emit the C the rule allows.
5. Running: a fixture whose header says `// expect-run-fails: TEXT` is built
   with `--proved-checks erase` and run; it must exit non-zero with TEXT on
   stderr (a check whose proof rests on something unchecked stays).

Usage: scripts/check-guard-elision.py [--bin yo] [FILE_OR_DIR ...]
Default inputs: tests/spec/fixtures/elision/ and tests/spec/fixtures/valid/.
Needs the pinned Z3: nothing is removed without a solver, so without one
every fixture that expects a removal fails. The FV CI job has the solver.
"""
import argparse
import difflib
import json
import os
import re
import subprocess
import sys
import tempfile

# A guard helper call. Its last three arguments are the site: "file", row, col.
# `__yo_cidx_chk(...)` is not a call but a C comment marker: a container
# subscript that still calls its checked `index` method. When the verifier
# proved the site, the marker becomes `__yo_cidx_elided(...)` and the call
# goes to the container's `IndexUnchecked` twin
# (plans/archive/SAFE_MODE_5B_CONTAINER_BOUNDS_ELISION.md).
HELPER = re.compile(r'\b(__yo_idx_chk|__yo_cidx_chk|__yo_div_guard_u|__yo_div_guard|__yo_sh_chk|__yo_(?:add|sub|mul)_chk_(?:s64|s|u64|u)|__yo_neg_chk_(?:s64|s))\(')
SITE_TAIL = re.compile(r'"([^"]*)", (\d+), (\d+)$')
# The proofs each guard needs (obligation classes at its site). A signed
# division's one guard covers two traps: divide by zero and MIN / -1.
def needs(helper):
    if helper in ("__yo_idx_chk", "__yo_cidx_chk"):
        return {"index-in-bounds"}
    if helper == "__yo_div_guard_u":
        return {"divisor-nonzero"}
    if helper == "__yo_div_guard":
        return {"divisor-nonzero", "div-no-overflow"}
    if helper == "__yo_sh_chk":
        return {"shift-in-width"}
    if helper.startswith("__yo_neg_chk"):
        return {"neg-no-overflow"}
    return {"no-overflow"}
ELIDED_LINE = re.compile(r"verify: (\d+) guard\(s\) elided")
ERASED_LINE = re.compile(r"verify: (\d+) ensures assert\(s\) erased \(proved\)(?:; (\d+) proved but kept)?")
EXPECT = re.compile(r"^//\s*expect-elided:\s*(\d+)\s*$", re.M)
EXPECT_ERASED = re.compile(r"^//\s*expect-erased-ensures:\s*(\d+)\s*$", re.M)
EXPECT_KEPT = re.compile(r"^//\s*expect-kept-ensures:\s*(\d+)\s*$", re.M)
EXPECT_RUN_FAILS = re.compile(r"^//\s*expect-run-fails:\s*(.+?)\s*$", re.M)
# A spliced `ensures` assert's message; the site is the clause's, 1-based.
ENSURES_MSG = re.compile(r'"ensures failed: .* \(at ([^"]*):(\d+):(\d+)\)"')


def _call_args(text, open_at):
    """The text between the parenthesis at `open_at` and its match, or None."""
    depth = 0
    i = open_at
    in_str = False
    while i < len(text):
        ch = text[i]
        if in_str:
            if ch == "\\":
                i += 1
            elif ch == '"':
                in_str = False
        elif ch == '"':
            in_str = True
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return text[open_at + 1:i]
        elif ch == "\n":
            return None
        i += 1
    return None


def guards(c_text):
    """(helper, file, row, col) of every guard helper call, 1-based. Nested
    calls are each found: the scan restarts after every helper NAME, not
    after its whole call."""
    out = set()
    for m in HELPER.finditer(c_text):
        args = _call_args(c_text, m.end() - 1)
        if args is None:
            continue
        t = SITE_TAIL.search(args)
        if t:
            out.add((m.group(1), t.group(1), int(t.group(2)), int(t.group(3))))
    return out


def ensures_asserts(lines):
    """(file basename, row, col) of every `ensures failed` message, with
    multiplicity (a clause asserted at several exits repeats its site)."""
    out = []
    for line in lines:
        m = ENSURES_MSG.search(line)
        if m:
            out.append((os.path.basename(m.group(1)), int(m.group(2)), int(m.group(3))))
    return out


def erased_counts(log):
    m = ERASED_LINE.search(log)
    if not m:
        return 0, 0
    return int(m.group(1)), int(m.group(2) or 0)


def compile_c(binary, src, out_base, extra, env=None):
    cmd = [binary, "compile", src, "--emit-c", "--skip-c-compiler", "-o", out_base] + extra
    p = subprocess.run(cmd, capture_output=True, text=True, env=env)
    c_path = out_base + ".c"
    c_text = open(c_path).read() if (p.returncode == 0 and os.path.exists(c_path)) else None
    return p.returncode, c_text, p.stdout + p.stderr


def verify_report(binary, src):
    p = subprocess.run([binary, "verify", src, "--elision", "--format", "json"], capture_output=True, text=True)
    lines = p.stdout.split("\n")
    start = next((i for i, l in enumerate(lines) if l.startswith("{")), None)
    if start is None:
        return None
    return json.loads("\n".join(lines[start:]))


def proved_sites(report):
    sites = set()
    for fn in report.get("functions", []):
        for obl in fn.get("obligations", []):
            s = obl.get("site")
            if s and obl.get("verdict") == "proved":
                sites.add((s["class"], os.path.basename(s["module"]), int(s["row"]), int(s["column"])))
    return sites


FN_ID = re.compile(r"^fn@(.*):(\d+)(?::\d+)?$")


def ok_function_of(report, f, row):
    """The outcome of the function an `ensures` clause at 1-based `row` of
    file `f` belongs to. A report id `fn@<file>:<row>` carries the 0-based
    row of the signature's `->`, which follows every clause, so the clause's
    function is the first of that file whose id row is on or after it."""
    best = None
    for fn in report.get("functions", []):
        m = FN_ID.match(fn.get("fn_id", ""))
        if not m or os.path.basename(m.group(1)) != f:
            continue
        at = int(m.group(2)) + 1
        if at >= row and (best is None or at < best[0]):
            best = (at, fn.get("outcome"))
    return best[1] if best else None


def split_diff(c_keep, c_erase):
    """Diff the `keep` C against the `erase` C. Returns the removed `ensures`
    asserts (pure deletions holding an `ensures failed` message), the guards
    that were inside them (they leave with their assert, not by elision), and
    every other changed hunk as (keep lines, erase line count)."""
    lines_b = c_keep.split("\n")
    lines_a = c_erase.split("\n")
    erased = []
    inside = set()
    other = []
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, lines_b, lines_a, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        gone = lines_b[i1:i2]
        msgs = ensures_asserts(gone)
        if msgs:
            erased += msgs
            # A `replace` hunk pairs a guard-elided line (the same line
            # without its guard on the erase side) with the removed ensures
            # block, so the hunk is neither pure deletion nor one guard
            # line: the guarded lines are guard elisions, the rest belongs
            # to removed asserts.
            guard_lines = [l for l in gone if guards(l)]
            new_count = j2 - j1
            for line in guard_lines:
                if new_count > 0:
                    other.append(([line], 1))
                    new_count -= 1
                else:
                    inside |= guards(line)
            for line in gone:
                if not guards(line):
                    inside |= guards(line)
            if new_count > 0:
                other.append(([], new_count))
            continue
        other.append((gone, j2 - j1))
    return erased, inside, other


def check(binary, src, work):
    """Returns a list of failure strings (empty = pass) and a status note."""
    base_a = os.path.join(work, "erase")
    base_b = os.path.join(work, "keep")
    rc_a, c_a, log_a = compile_c(binary, src, base_a, ["--proved-checks", "erase"])
    rc_b, c_b, log_b = compile_c(binary, src, base_b, ["--proved-checks", "keep"])
    if (rc_a == 0) != (rc_b == 0):
        return [f"only one variant compiled (erase rc {rc_a}, keep rc {rc_b})"], ""
    text = open(src).read()
    header = EXPECT.search(text)
    header_erased = EXPECT_ERASED.search(text)
    header_kept = EXPECT_KEPT.search(text)
    run_fails = EXPECT_RUN_FAILS.search(text)
    expects = header or header_erased or header_kept or run_fails
    if rc_a != 0:
        if expects is not None:
            return [f"an elision fixture must compile (rc {rc_a}): {log_a.strip()[-300:]}"], ""
        return [], "skipped (does not compile standalone)"
    fails = []
    reported = ELIDED_LINE.search(log_a)
    n_reported = int(reported.group(1)) if reported else 0
    n_erased_reported, n_kept_reported = erased_counts(log_a)
    if ELIDED_LINE.search(log_b) or ERASED_LINE.search(log_b):
        fails.append("--proved-checks keep reported a removal")
    erased, inside, other = split_diff(c_b, c_a)
    removed = guards(c_b) - guards(c_a) - inside
    added = guards(c_a) - guards(c_b)
    if added:
        fails.append(f"erase ADDED guards: {sorted(added)}")
    # Every changed hunk that removes no `ensures` assert must only swap
    # guarded lines for bare ones, line for line.
    for gone, n_new in other:
        if len(gone) != n_new:
            fails.append(f"a hunk that removes no ensures assert changed the line count ({len(gone)} -> {n_new})")
        for line in gone:
            if not (guards(line) & removed):
                fails.append(f"a line without a removed guard changed: {line.strip()[:160]}")
    if removed or erased:
        report = verify_report(binary, src)
        if report is None:
            fails.append("no JSON report from yo verify")
            report = {}
        proved = proved_sites(report)
        for helper, f, r, col in sorted(removed):
            missing = [c for c in sorted(needs(helper)) if (c, os.path.basename(f), r, col) not in proved]
            if missing:
                fails.append(f"guard removed WITHOUT a proof: {helper} at {f}:{r}:{col} (unproved: {', '.join(missing)})")
        for f, r, col in sorted(set(erased)):
            outcome = ok_function_of(report, f, r)
            if outcome != "ok":
                fails.append(f"ensures assert removed from a function that is not ok ({outcome}): clause at {f}:{r}:{col}")
    if n_reported != len(removed):
        fails.append(f"compiler reported {n_reported} elided, C lost {len(removed)} guard(s)")
    # The compiler counts the asserts it left out of every verified body; a
    # function nothing calls is not emitted, so the C can lose fewer.
    if len(erased) > n_erased_reported:
        fails.append(f"compiler reported {n_erased_reported} ensures assert(s) erased, C lost {len(erased)}")
    if header is not None and int(header.group(1)) != len(removed):
        fails.append(f"expected {header.group(1)} elided, got {len(removed)}")
    if header_erased is not None and int(header_erased.group(1)) != len(erased):
        fails.append(f"expected {header_erased.group(1)} ensures assert(s) erased, got {len(erased)}")
    if header_kept is not None and int(header_kept.group(1)) != n_kept_reported:
        fails.append(f"expected {header_kept.group(1)} ensures assert(s) kept although proved, the compiler reported {n_kept_reported}")
    if removed or erased:
        fails += twins(binary, src, work, len(erased))
    if run_fails is not None:
        fails += run_erased(binary, src, work, run_fails.group(1))
    return fails, f"{len(removed)} elided, {len(erased)} ensures erased, {n_kept_reported} kept"


def twins(binary, src, work, n_erased):
    """Rule 4 and the no-solver rule. Off 64-bit no guard goes, and the
    `ensures` asserts go as on the host; with no solver nothing goes."""
    fails = []
    cold = os.path.join(work, "cold-cache")
    os.mkdir(cold)
    no_solver = {k: v for k, v in os.environ.items() if k != "YO_Z3_PATH"}
    no_solver["YO_CACHE_DIR"] = cold
    for name, extra, env in [
        ("wasm32", ["--target", "wasm32-wasip1"], None),
        ("no-solver", [], no_solver),
    ]:
        rc_a, c_a, log_a = compile_c(binary, src, os.path.join(work, name + "-erase"), extra + ["--proved-checks", "erase"], env)
        rc_b, c_b, _ = compile_c(binary, src, os.path.join(work, name + "-keep"), extra + ["--proved-checks", "keep"], env)
        if (rc_a == 0) != (rc_b == 0):
            fails.append(f"{name}: only one variant compiled (erase rc {rc_a}, keep rc {rc_b})")
            continue
        if rc_a != 0:
            continue
        if ELIDED_LINE.search(log_a):
            fails.append(f"{name}: the compiler reported a guard elision")
        if name == "no-solver":
            if c_a != c_b:
                fails.append(f"{name}: the C differs from --proved-checks keep")
            continue
        twin_erased, _inside, twin_other = split_diff(c_b, c_a)
        if twin_other:
            fails.append(f"{name}: erase changed more than the removed ensures asserts")
        lost = len(twin_erased)
        if lost != n_erased:
            fails.append(f"{name}: erase removed {lost} ensures assert(s), the host build {n_erased}")
    return fails


def run_erased(binary, src, work, text):
    """Build with `--proved-checks erase`, run, and expect a failing exit with
    `text` on stderr."""
    exe = os.path.join(work, "run-erase")
    p = subprocess.run([binary, "compile", src, "--proved-checks", "erase", "-o", exe], capture_output=True, text=True)
    if p.returncode != 0:
        return [f"run: the erase build failed (rc {p.returncode}): {(p.stdout + p.stderr).strip()[-300:]}"]
    r = subprocess.run([exe], capture_output=True, text=True)
    if r.returncode == 0 or text not in r.stderr:
        return [f"run: expected a failing exit with '{text}', got rc {r.returncode}, stdout {r.stdout.strip()[:120]!r}, stderr {r.stderr.strip()[:200]!r}"]
    return []


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", default=os.environ.get("YO", "yo"))
    ap.add_argument("inputs", nargs="*", default=["tests/spec/fixtures/elision", "tests/spec/fixtures/valid"])
    args = ap.parse_args()
    files = []
    for inp in args.inputs:
        if os.path.isdir(inp):
            files += sorted(os.path.join(inp, n) for n in os.listdir(inp) if n.endswith(".yo"))
        else:
            files.append(inp)
    bad = 0
    for src in files:
        with tempfile.TemporaryDirectory() as work:
            fails, note = check(args.bin, src, work)
        if fails:
            bad += 1
            print(f"FAIL {src}")
            for f in fails:
                print(f"     {f}")
        else:
            print(f"ok   {src} ({note})")
    print(f"guard-elision oracle: {len(files) - bad}/{len(files)} passed")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
