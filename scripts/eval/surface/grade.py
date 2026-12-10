#!/usr/bin/env python3
"""Grade one solution file of the surface audit (plans/backlog/AGENT_ONLY_POSITION.md TD-1).

Usage: grade.py <solution.yo> <workdir> [--check-only]
       (YO: the yo binary, default `yo`; YO_STD: a std directory passed as --std-path;
        GRADE_RECORD=1 with ref.yo records expected/<task>.expected)

The solution is the head (head.yo) plus the twenty-nine items of task.md. Each item is graded on its
own, so a slip in one does not fail the others: the item's dependency closure (the forms that define
every name it mentions, transitively, and the `impl` / `derive` forms attached to them), plus every
`import` form of the solution, goes after the head and before the item's harness function. Three steps:

  1. one `yo check --error-format json` over the whole file and every item's program (the prelude is
     evaluated once for all of them); an item passes `check` when its own file reports no error;
  2. one `yo compile` of a program holding the union of the items that passed `check` and a `main`
     that runs the harness function named by its first argument (an item that fails to build alone is
     found by compiling the passing items one by one);
  3. one run per item, compared with expected/<item>.expected.

Output: one JSON line per item: found, check, compile, output, pass, lines (non-blank, non-comment
lines of the closure), codes (the error codes `yo check` reported for the item's program; for an item
whose definition is missing, the codes of the whole file), diag (the text a repair round is given),
and a first line {"file", "parse" (yo fmt accepts the whole file; informational), "check_ok", "codes"}.
"""
import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
TASKS = ["add3", "announce", "poly", "is_leap", "classify", "first_over", "digit_sum", "fib",
         "widen_sum", "total_area", "largest", "swap_pair", "swap_vals", "incr_all", "min_max",
         "shape_area", "safe_div_sum", "word_count", "primes_below", "mean", "bit_mix", "Stack", "apply_n",
         "find_even", "div_chain", "repeat_join", "count_pairs", "show_twice", "swap_at"]
MARK = "// ---- your code ----"
YO = os.environ.get("YO", "yo")
STD = ["--std-path", os.environ["YO_STD"]] if os.environ.get("YO_STD") else []
RUN_TIMEOUT = int(os.environ.get("RUN_TIMEOUT", "10"))
DIAG_LINES = 40
IMPORT = re.compile(r"\A\s*(\{[^}]*\}|[A-Za-z_]\w*)\s*::\s*import\(", re.S)


def forms(code):
    """Top-level forms: a form starts at a column-0 line that is not a comment, a blank line or a
    closing bracket."""
    out, cur = [], []
    for line in code.split("\n"):
        starts = line and not line[0].isspace() and not line.startswith("//") and line[0] not in ")}]"
        if starts and cur and any(l.strip() and not l.strip().startswith("//") for l in cur):
            out.append("\n".join(cur))
            cur = []
        cur.append(line)
    if cur:
        out.append("\n".join(cur))
    return [f for f in out if f.strip()]


def strip_comments(form):
    return re.sub(r"//[^\n]*", "", form)


def defined(form):
    body = re.sub(r"\A(?:[ \t]*(?://[^\n]*)?\n)*", "", form)
    m = re.match(r"\s*([A-Za-z_][A-Za-z0-9_]*)\s*::", body)
    return m.group(1) if m else None


def closure(fs, root):
    names = {defined(f): i for i, f in enumerate(fs) if defined(f)}
    want, take = {root}, set()
    changed = True
    while changed:
        changed = False
        for i, f in enumerate(fs):
            if i in take or IMPORT.match(strip_comments(f)):
                continue
            d = defined(f)
            ids = set(re.findall(r"[A-Za-z_][A-Za-z0-9_]*", strip_comments(f)))
            attached = d is None and bool(ids & want)  # impl(...), derive(...)
            if d in want or attached:
                take.add(i)
                for x in ids:
                    if x in names and x not in want:
                        want.add(x)
                changed = True
    return sorted(take)


def run(cmd, log, timeout=900, cwd=None):
    with open(log, "w") as fh:
        try:
            return subprocess.run(cmd, stdout=fh, stderr=subprocess.STDOUT, timeout=timeout, cwd=cwd).returncode
        except subprocess.TimeoutExpired:
            fh.write("TIMEOUT after %ds\n" % timeout)
            return 124


def clip(text, n=DIAG_LINES):
    lines = [l for l in text.rstrip("\n").split("\n") if not l.startswith("check:") and "_FORTIFY_SOURCE" not in l]
    if len(lines) > n:
        lines = lines[:n] + ["... (%d more lines)" % (len(lines) - n)]
    return "\n".join(lines)


def check_files(files, work, tag):
    """`yo check` over files (names relative to work): {file: (ok, [diagnostic json], raw text)}."""
    log = os.path.join(work, "check-%s.log" % tag)
    run([YO, "check", "--error-format", "json"] + STD + files, log, cwd=work)
    text = open(log).read()
    diags = {}
    dec, pos = json.JSONDecoder(), 0
    while True:
        pos = text.find('{"code"', pos)  # a diagnostic may be followed by `check:` text on its line
        if pos < 0:
            break
        try:
            j, end = dec.raw_decode(text, pos)
        except ValueError:
            pos += 1
            continue
        diags.setdefault(j["span"]["file"], []).append(j)
        pos = end
    res = {}
    for f in files:
        ok = ("check: %s — evaluator OK" % f) in text
        res[f] = (ok, diags.get(f, []), text)
    return res


def diag_text(diags, f, raw):
    errs = [d for d in diags if d.get("severity") == "error"] or diags
    if errs:
        return clip("\n".join(d["rendered"] for d in errs))
    lines = [l for l in raw.split("\n") if f in l or l.startswith("error")]
    return clip("\n".join(lines)) or "(the checker failed without a diagnostic)"


def codes_of(diags):
    return sorted({d["code"] for d in diags if d.get("severity") == "error"})


def build_program(head, fs, idx, imports, tasks):
    body = [fs[i] for i in sorted(idx)]
    harness = [open(os.path.join(HERE, "harness", t + ".yo")).read() for t in tasks]
    return head + "\n" + "\n".join(imports) + "\n\n" + "\n\n".join(body) + "\n\n" + "\n".join(harness)


MAIN = """
{ args } :: import("std/env");
main :: (fn() -> unit)({
  a := args();
%s
});
export(main);
"""


def main_fn(tasks):
    return MAIN % "\n".join('  if(a(usize(1)) == `%s`, h_%s());' % (t, t) for t in tasks)


def grade(sol, work, check_only=False):
    os.makedirs(work, exist_ok=True)
    text = open(sol).read()
    head = open(os.path.join(HERE, "head.yo")).read()
    code = text.split(MARK, 1)[1] if MARK in text else text
    fs = forms(code)
    imports = [f for f in fs if IMPORT.match(strip_comments(f)) and f.strip() not in head]
    results = {}
    parts = {}
    for t in TASKS:
        idx = closure(fs, t)
        found = any(defined(fs[i]) == t for i in idx)
        parts[t] = idx if found else []
        results[t] = {"task": t, "found": found, "lines": 0, "check": False, "compile": False,
                      "output": False, "pass": False, "codes": [], "diag": ""}
    # whole file: parse and the file-level diagnostics
    whole = os.path.join(work, "whole.yo")
    with open(whole, "w") as fh:
        fh.write(head + "\n" + code + "\n")
    shutil.copy(whole, os.path.join(work, "parse.yo"))
    parse_ok = run([YO, "fmt", "parse.yo"], os.path.join(work, "fmt.log"), cwd=work) == 0
    files = ["whole.yo"]
    for t in TASKS:
        if not parts[t]:
            continue
        with open(os.path.join(work, "t_%s.yo" % t), "w") as fh:
            fh.write(build_program(head, fs, parts[t], imports, [t]))
        files.append("t_%s.yo" % t)
    chk = check_files(files, work, "all")
    wok, wdiags, wraw = chk["whole.yo"]
    file_codes = codes_of(wdiags)
    file_diag = "" if wok else diag_text(wdiags, "whole.yo", wraw)
    for t in TASKS:
        r = results[t]
        if not r["found"]:
            r["codes"] = file_codes or ["NOTFOUND"]
            r["diag"] = ("no top-level definition `%s :: ...` was found in the file. " % t) + \
                        ("The checker reports on the whole file:\n" + file_diag if file_diag else "")
            continue
        r["lines"] = sum(1 for i in parts[t] for l in fs[i].split("\n") if l.strip() and not l.strip().startswith("//"))
        ok, diags, raw = chk["t_%s.yo" % t]
        r["check"] = ok
        r["codes"] = codes_of(diags)
        if not ok:
            r["diag"] = diag_text(diags, "t_%s.yo" % t, raw)
    passing = [t for t in TASKS if results[t]["check"]]
    if not check_only and passing:
        compile_and_run(head, fs, parts, imports, passing, results, work)
    for t in TASKS:
        r = results[t]
        r["pass"] = r["check"] and r["compile"] and r["output"]
    return [{"file": sol, "parse": parse_ok, "check_ok": wok, "codes": file_codes}] + [results[t] for t in TASKS]


def compile_one(prog, tasks, d):
    os.makedirs(d, exist_ok=True)
    src = os.path.join(d, "prog.yo")
    with open(src, "w") as fh:
        fh.write(prog + "\n" + main_fn(tasks))
    log = os.path.join(d, "compile.log")
    rc = run([YO, "compile", "prog.yo"] + STD + ["-o", "bin"], log, cwd=d)
    text = open(log).read()
    return rc == 0, text


def run_task(d, t, r):
    out = os.path.join(d, "out-%s.txt" % t)
    rc = run([os.path.join(d, "bin"), t], out, timeout=RUN_TIMEOUT)
    got = open(out).read()
    exp = os.path.join(HERE, "expected", t + ".expected")
    if os.environ.get("GRADE_RECORD"):
        os.makedirs(os.path.dirname(exp), exist_ok=True)
        shutil.copy(out, exp)
    want = open(exp).read()
    r["output"] = rc == 0 and got == want
    if not r["output"]:
        why = "the run timed out" if rc == 124 else ("the run exited %d" % rc if rc != 0 else "exit 0")
        r["diag"] = "it compiled, but the harness's output is wrong (%s).\nexpected:\n%s\ngot:\n%s" % (
            why, want.rstrip("\n"), clip(got, 20))


def compile_and_run(head, fs, parts, imports, passing, results, work):
    idx = set()
    for t in passing:
        idx |= set(parts[t])
    d = os.path.join(work, "combined")
    ok, text = compile_one(build_program(head, fs, idx, imports, passing), passing, d)
    if ok:
        for t in passing:
            results[t]["compile"] = True
            run_task(d, t, results[t])
        return
    def one(t):
        dd = os.path.join(work, "solo-" + t)
        ok1, text1 = compile_one(build_program(head, fs, parts[t], imports, [t]), [t], dd)
        r = results[t]
        r["compile"] = ok1
        r["codes"] = sorted(set(r["codes"]) | set(re.findall(r"^error\[(E\d+)\]", text1, re.M)))
        if ok1:
            run_task(dd, t, r)
        else:
            r["diag"] = "the checker passed, but the build failed:\n" + clip(text1.replace(dd + os.sep, ""))
    jobs = int(os.environ.get("GRADE_JOBS", "3"))
    with concurrent.futures.ThreadPoolExecutor(max_workers=jobs) as ex:
        list(ex.map(one, passing))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    for row in grade(args[0], args[1], "--check-only" in sys.argv):
        print(json.dumps(row))


if __name__ == "__main__":
    main()
