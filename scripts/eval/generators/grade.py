#!/usr/bin/env python3
"""Grade one solution of the authorship eval (plans/reference/GENERATORS.md §9.3, stage E-a).

Usage: grade.py <H|K> <solution.yo> <workdir>      (YO: the yo binary, default `yo` on PATH;
       GRADE_RECORD=1 with a reference solution records expected/<task>.txt)

The solution holds the four task functions after the task's head. Each task is graded on
its own: the solution's top-level forms are split, the task function's dependency closure
(the forms defining every name it mentions, transitively, and the `impl`/`derive` forms
attached to them) is put after the head and before the task's harness, so a slip in one
function does not fail the others. Arm K goes through `prepass.py` and the eager shim
first. For each task, one JSON line: parse (`yo fmt` accepts it), check, compile, output
(the run prints the reference's lines), pass (all four), the solution lines (non-blank,
non-comment lines of the closure) and the diagnostic codes `yo check` reported.
"""
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TASKS = {"flatten": "flatten", "runs": "runs", "in_order": "in-order", "chunks": "chunks"}
MARK = "// ---- your code ----"
YO = os.environ.get("YO", "yo")


def forms(code):
    """Split top-level forms: a form starts at a column-0 line that is not a comment, a
    blank line or a closing bracket."""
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


def defined(form):
    # A form may open with blank lines and `//` comments (the file's first form keeps the
    # ones before it): skip them, or its definition is missed.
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
            if i in take:
                continue
            d = defined(f)
            # Names in comments are not uses: a form's trailing comment often names the next task.
            ids = set(re.findall(r"[A-Za-z_][A-Za-z0-9_]*", re.sub(r"//[^\n]*", "", f)))
            attached = d is None and bool(ids & want)  # impl(...), derive(...)
            if (d in want) or attached:
                take.add(i)
                for x in ids:
                    if x in names and x not in want:
                        want.add(x)
                changed = True
    return [fs[i] for i in sorted(take)]


def run(cmd, log):
    with open(log, "w") as fh:
        try:
            return subprocess.run(cmd, stdout=fh, stderr=subprocess.STDOUT, timeout=600).returncode
        except subprocess.TimeoutExpired:
            fh.write("TIMEOUT\n")
            return 124


def main():
    arm, sol, work = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(work, exist_ok=True)
    text = open(sol).read()
    head = open(os.path.join(HERE, "head.yo")).read()
    code = text.split(MARK, 1)[1] if MARK in text else text
    fs = forms(code)
    for fn, tag in TASKS.items():
        d = os.path.join(work, tag)
        os.makedirs(d, exist_ok=True)
        part = closure(fs, fn)
        body = "\n".join(part)
        lines = sum(1 for l in body.split("\n") if l.strip() and not l.strip().startswith("//"))
        res = {"task": tag, "found": bool(part), "lines": lines, "parse": False, "check": False,
               "compile": False, "output": False, "codes": []}
        full = os.path.join(d, "full.yo")
        with open(full, "w") as fh:
            fh.write(head + "\n" + body + "\n\n" + open(os.path.join(HERE, "harness", tag + ".yo")).read())
        shutil.copy(full, os.path.join(d, "parse.yo"))
        res["parse"] = run([YO, "fmt", os.path.join(d, "parse.yo")], os.path.join(d, "fmt.log")) == 0
        src = full
        if arm == "K":
            shutil.copy(os.path.join(HERE, "gen-shim.yo"), d)
            src = os.path.join(d, "shimmed.yo")
            if run([sys.executable, "-I", os.path.join(HERE, "prepass.py"), full, src], os.path.join(d, "prepass.log")) != 0:
                res["prepass"] = open(os.path.join(d, "prepass.log")).read().strip()[:200]
                print(json.dumps(res))
                continue
        clog = os.path.join(d, "check.log")
        res["check"] = run([YO, "check", src], clog) == 0
        res["codes"] = sorted(set(re.findall(r"^error\[(E\d+)\]", open(clog).read(), re.M)))
        if res["check"]:
            res["compile"] = run([YO, "compile", src, "-o", os.path.join(d, "bin")], os.path.join(d, "compile.log")) == 0
        if res["compile"]:
            out = os.path.join(d, "out.txt")
            run([os.path.join(d, "bin")], out)
            exp = os.path.join(HERE, "expected", tag + ".txt")
            if os.environ.get("GRADE_RECORD"):  # the reference solution writes the expected lines
                os.makedirs(os.path.dirname(exp), exist_ok=True)
                shutil.copy(out, exp)
            want = open(exp).read()
            res["output"] = open(out).read() == want
        res["pass"] = res["parse"] and res["check"] and res["compile"] and res["output"]
        print(json.dumps(res))


if __name__ == "__main__":
    main()
