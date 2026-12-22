#!/usr/bin/env python3
"""The cost of colouring (plans/reference/GENERATORS.md §12), run on every release.

A colour twin is one higher-order operation that std exports in more than one colour.
The four counts come from `yo context`'s index of the binary's bundled std (signatures,
not name guesses), the line counts and B from the sources:

  T_sa  combinator names with a blanket method over `Iterator` and one over `Stream`
        (a method whose receiver is `self : X : (Iterator)` / `self : X : (Stream)`)
  T_f   a name whose callback returns a `Result`, beside a sibling whose callback does
        not: `try_<n>` or `<n>_result` / `<n>_exn` beside `<n>` in the same module, the
        twin's callback (an `Fn`/`FnMut`/`FnOnce` parameter) returning `Result(...)`
  T_m   a module under both std/sync and std/async exporting a type of the same name
  B     written-out stream loops: `io.await(<expr>.next(io), ...)` inside a `while(...)`,
        outside std (src/ and tests/ by default; --examples adds other trees)

The index must be complete: a degraded (token-only) module has no typed signatures, so
the script stops (`yo context --refresh` rebuilds it). It never passes `--path` to
`yo context`: see issues/fixed/2026-12-01-context-path-over-a-std-copy-degrades-and-poisons-the-bundled-index.md.

Usage (from the repository root, with the release's binary):
  python3 scripts/census-colour-twins.py [--yo yo] [--std std] [--examples DIR ...]
Prints the twins per class and one TSV line `census<TAB>T_sa<TAB>T_f<TAB>T_m<TAB>…`.
"""
import argparse
import json
import os
import re
import subprocess
import sys


def context(yo, *args):
    out = subprocess.run([yo, "context", *args, "--format", "json"], capture_output=True, text=True)
    if out.returncode != 0:
        sys.exit(f"`{yo} context {' '.join(args)}` failed (rc={out.returncode}): {out.stderr.strip()[:300]}")
    return json.loads(out.stdout)


def load_index(yo):
    mods = context(yo, "--list")["modules"]
    degraded = [m["module"] for m in mods if m.get("degraded")]
    if degraded:
        sys.exit(f"{len(degraded)} module(s) of the index are degraded (token-only), e.g. {degraded[:3]}; "
                 f"run `{yo} context --refresh --list` and retry")
    items, seen = [], set()
    for m in mods:
        for it in context(yo, m["module"])["items"]:
            key = (it["module"], it["name"], it["kind"], it["signature"])
            if key not in seen:
                seen.add(key)
                items.append(it)
    return mods, items


def matching(s, i):
    """Index just past the parenthesis that closes the one opening at s[i]."""
    depth = 0
    for j in range(i, len(s)):
        if s[j] == "(":
            depth += 1
        elif s[j] == ")":
            depth -= 1
            if depth == 0:
                return j + 1
    return len(s)


def callback_returns(sig):
    """The return types of the callback parameters (`Fn(...) -> R`, `FnMut`, `FnOnce`)."""
    out = []
    for m in re.finditer(r"\bFn(?:Mut|Once)?\(", sig):
        end = matching(sig, m.end() - 1)
        rest = sig[end:]
        r = re.match(r"\s*->\s*", rest)
        if not r:
            out.append("unit")
            continue
        k, depth, start = r.end(), 0, r.end()
        while k < len(rest) and not (depth == 0 and rest[k] in ",)"):
            depth += {"(": 1, ")": -1}.get(rest[k], 0)
            k += 1
        out.append(rest[start:k].strip())
    return out


def blanket(items, bound):
    pat = re.compile(r"\bself : \w+ : \(" + bound + r"\)")
    return {it["name"] for it in items if it["kind"] == "method" and pat.search(it["signature"])}


def t_sa(items):
    it, st = blanket(items, "Iterator"), blanket(items, "Stream")
    return sorted(it), sorted(st), sorted(it & st)


def t_f(items):
    by_mod = {}
    for it in items:
        if it["kind"] in ("method", "fn"):
            by_mod.setdefault(it["module"], {}).setdefault(it["name"], []).append(it["signature"])
    twins, pairs = [], []
    for mod, names in sorted(by_mod.items()):
        for n in sorted(names):
            base = (n[4:] if n.startswith("try_") else n[:-7] if n.endswith("_result")
                    else n[:-4] if n.endswith("_exn") else None)
            if not base or base not in names:
                continue
            pairs.append(f"{mod}:{n}")
            twin_r = any(r.startswith("Result(") for s in names[n] for r in callback_returns(s))
            sib_cb = [r for s in names[base] for r in callback_returns(s)]
            if twin_r and sib_cb and not any(r.startswith("Result(") for r in sib_cb):
                twins.append(f"{mod}:{n} (beside {base})")
    return twins, pairs


def t_m(mods, items):
    types = {}
    for it in items:
        if it["kind"] == "type" and not it["name"].startswith("_"):
            types.setdefault(it["module"], set()).add(it["name"])
    out = []
    for m in sorted(x["module"] for x in mods):
        if m.startswith("std/sync/"):
            other = "std/async/" + m[len("std/sync/"):]
            common = types.get(m, set()) & types.get(other, set())
            if common:
                out.append((m[len("std/sync/"):], sorted(common)))
    return out


def module_lines(std, module):
    rel = module[len("std/"):]
    for p in (os.path.join(std, rel + ".yo"), os.path.join(std, rel, "index.yo")):
        if os.path.exists(p):
            return sum(1 for _ in open(p))
    return 0


def blanket_lines(path, bound):
    """Lines of each member of the blanket impls over `bound` in one source file."""
    if not os.path.exists(path):
        return {}
    src, names = open(path).read(), {}
    for m in re.finditer(r"^impl\(\n  generic\([^\n]*\),\n  where\((\w+) <: " + bound + r"\b[^\n]*\),\n  \1,\n", src, re.M):
        body = src[m.end():matching(src, m.start() + len("impl"))]
        for mm in re.finditer(r"^  ([a-z_][a-z0-9_]*) :", body, re.M):
            nxt = re.search(r"^  (///|[a-z_][a-z0-9_]* :)", body[mm.end():], re.M)
            end = mm.end() + nxt.start() if nxt else len(body)
            names[mm.group(1)] = names.get(mm.group(1), 0) + body[mm.start():end].count("\n")
    return names


STRIP = re.compile(r'//[^\n]*|"(?:\\.|[^"\\\n])*"|`(?:\\.|[^`\\])*`')
LOOP = re.compile(r"\bio\.await\(\s*[A-Za-z_][\w.*]*(?:\([^()]*\))?\.next\(io\)")


def stream_loops(path):
    """Positions of `io.await(<expr>.next(io)...` whose enclosing calls include `while(`."""
    src = STRIP.sub(lambda m: " " * len(m.group(0)), open(path, errors="replace").read())
    hits = {m.start() for m in LOOP.finditer(src)}
    if not hits:
        return 0
    count, stack = 0, []
    for i, c in enumerate(src):
        if i in hits and "while" in stack:
            count += 1
        if c == "(":
            h = re.search(r"([A-Za-z_]\w*)\s*$", src[max(0, i - 40):i])
            stack.append(h.group(1) if h else "")
        elif c == ")" and stack:
            stack.pop()
    return count


def b_count(root):
    total, files = 0, {}
    for d, _, fs in os.walk(root):
        if "/." in d or "/yo-out" in d or "/node_modules" in d:
            continue
        for f in fs:
            if f.endswith(".yo"):
                n = stream_loops(os.path.join(d, f))
                if n:
                    files[os.path.relpath(os.path.join(d, f), root)] = n
                    total += n
    return total, files


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--yo", default="yo", help="the release's yo binary (its bundled std is censused)")
    ap.add_argument("--std", default="std", help="the same std's sources, for line counts")
    ap.add_argument("--outside", nargs="*", default=["src", "tests"], help="trees B counts in this repository")
    ap.add_argument("--examples", nargs="*", default=[], help="example repositories B counts apart")
    a = ap.parse_args()

    mods, items = load_index(a.yo)
    it, st, sa = t_sa(items)
    itl = blanket_lines(os.path.join(a.std, "prelude.yo"), "Iterator")
    stl = blanket_lines(os.path.join(a.std, "async", "stream.yo"), "Stream")
    sa_lines = sum(itl.get(n, 0) + stl.get(n, 0) for n in sa)
    print(f"index: {len(mods)} modules, {len(items)} items ({a.yo})")
    print(f"T_sa = {len(sa)} of {len(it)} Iterator combinators ({len(st)} over Stream): {' '.join(sa)}; "
          f"{sa_lines} lines on the two sides")
    twins, pairs = t_f(items)
    print(f"T_f = {len(twins)}" + "".join(f"\n  {t}" for t in twins))
    print(f"  name pairs with no Result-callback twin ({len(pairs) - len(twins)}): "
          + " ".join(p for p in pairs if not any(t.startswith(p + " ") for t in twins)))
    tm = t_m(mods, items)
    tm_lines = sum(module_lines(a.std, "std/sync/" + n) + module_lines(a.std, "std/async/" + n) for n, _ in tm)
    print(f"T_m = {len(tm)}: " + ", ".join(f"{n} ({' '.join(ts)})" for n, ts in tm) + f"; {tm_lines} lines")
    b = {}
    for root in a.outside + a.examples:
        if not os.path.isdir(root):
            sys.exit(f"no directory {root}")
        b[root] = b_count(root)
        print(f"B {root} = {b[root][0]}" + "".join(f"\n  {f} {n}" for f, n in sorted(b[root][1].items())))
    cols = [len(sa), sa_lines, len(twins), len(tm), tm_lines] + [b[r][0] for r in a.outside + a.examples]
    head = ["T_sa", "T_sa_lines", "T_f", "T_m", "T_m_lines"] + [f"B:{r}" for r in a.outside + a.examples]
    print("census\t" + "\t".join(head))
    print("census\t" + "\t".join(str(c) for c in cols))


if __name__ == "__main__":
    main()
