#!/usr/bin/env python3
"""Grade one solution of the authorship eval's gate run (plans/reference/GENERATORS.md §9.3, E-b, M2).

Usage: grade-e-b.py <solution.yo> <workdir>     (YO: the yo binary, default `yo` on PATH;
       YO_STD: a std directory passed as --std-path; EB_KIT: the kit directory, default e-b
       (the scope run's is scope/, its tasks in scope/tasks.txt); GRADE_RECORD=1 with a
       reference solution records <kit>/expected/<task>.expected)

Both arms are graded the same way, on the compiler itself (no prepass, no shim): the
solution's top-level forms are split and each task is graded on its own, as in stage E-a
(grade.py): the task function's dependency closure goes after the head and before the
task's harness. For each task, one JSON line: parse (`yo fmt` accepts it), check (one
`yo compile` reports no error of the checker), compile,
output (the run prints the expected lines within RUN_TIMEOUT seconds; `ramps` never ends
if it is eager), pass (all four), the solution lines (non-blank, non-comment lines of the
closure), the diagnostic codes and `diag`, the text a repair round is given.
"""
import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # no __pycache__ in the tree
sys.path.insert(0, HERE)
from grade import closure, forms  # noqa: E402  (stage E-a's splitter and closure)

EB = os.environ.get("EB_KIT") or os.path.join(HERE, "e-b")
TASKS = ["flatten", "runs", "chunks", "words", "merge", "ramps"]
if os.path.exists(os.path.join(EB, "tasks.txt")):
    TASKS = open(os.path.join(EB, "tasks.txt")).read().split()
MARK = "// ---- your code ----"
YO = os.environ.get("YO", "yo")
STD = ["--std-path", os.environ["YO_STD"]] if os.environ.get("YO_STD") else []
RUN_TIMEOUT = int(os.environ.get("RUN_TIMEOUT", "20"))
DIAG_LINES = 60


def run(cmd, log, timeout=900):
    with open(log, "w") as fh:
        try:
            return subprocess.run(cmd, stdout=fh, stderr=subprocess.STDOUT, timeout=timeout).returncode
        except subprocess.TimeoutExpired:
            fh.write("TIMEOUT after %ds\n" % timeout)
            return 124


def clip(text, n=DIAG_LINES):
    lines = [l for l in text.rstrip("\n").split("\n") if not l.startswith("check:") and "_FORTIFY_SOURCE" not in l]
    if len(lines) > n:
        lines = lines[:n] + ["... (%d more lines)" % (len(lines) - n)]
    return "\n".join(lines)


def grade_task(task, fs, head, work):
    d = os.path.join(work, task)
    os.makedirs(d, exist_ok=True)
    part = closure(fs, task)
    body = "\n".join(part)
    lines = sum(1 for l in body.split("\n") if l.strip() and not l.strip().startswith("//"))
    res = {"task": task, "found": bool(part), "lines": lines, "parse": False, "check": False,
           "compile": False, "output": False, "pass": False, "codes": [], "diag": ""}
    if not part:
        res["diag"] = "no top-level definition `%s :: ...` was found in the file" % task
        return res
    full = os.path.join(d, "full.yo")
    with open(full, "w") as fh:
        fh.write(head + "\n" + body + "\n\n" + open(os.path.join(EB, "harness", task + ".yo")).read())
    shutil.copy(full, os.path.join(d, "parse.yo"))
    flog = os.path.join(d, "fmt.log")
    res["parse"] = run([YO, "fmt", os.path.join(d, "parse.yo")], flog) == 0
    # One `yo compile` per task (it runs the checker first): `check` is its evaluator verdict
    # (no `error` line of Yo's own), `compile` the whole build including the C compiler.
    clog = os.path.join(d, "compile.log")
    rc = run([YO, "compile", full] + STD + ["-o", os.path.join(d, "bin")], clog)
    ctext = open(clog).read().replace(d + os.sep, "")  # diagnostics name `full.yo`, the graded program
    res["codes"] = sorted(set(re.findall(r"^error\[(E\d+)\]", ctext, re.M)))
    res["check"] = rc == 0 or not re.search(r"^error", ctext, re.M)
    res["compile"] = rc == 0
    if not res["check"]:
        res["diag"] = clip(ctext if ctext.strip() else open(flog).read())
        return res
    if not res["compile"]:
        res["diag"] = "the checker passed, but the build failed:\n" + clip(ctext)
        return res
    out = os.path.join(d, "out.txt")
    rc = run([os.path.join(d, "bin")], out, timeout=RUN_TIMEOUT)
    got = open(out).read()
    exp = os.path.join(EB, "expected", task + ".expected")
    if os.environ.get("GRADE_RECORD"):
        os.makedirs(os.path.dirname(exp), exist_ok=True)
        shutil.copy(out, exp)
    want = open(exp).read()
    res["output"] = rc == 0 and got == want
    if not res["output"]:
        why = "the run timed out after %ds (is it lazy?)" % RUN_TIMEOUT if rc == 124 else "the run exited %d" % rc
        res["diag"] = "it compiled, but the harness's output is wrong (%s).\nexpected:\n%s\ngot:\n%s" % (
            why if rc != 0 else "exit 0", want.rstrip("\n"), clip(got, 20))
    res["pass"] = res["parse"] and res["check"] and res["compile"] and res["output"]
    if res["output"] and not res["parse"]:
        res["diag"] = "`yo fmt` rejects the program:\n" + clip(open(flog).read())
    return res


def main():
    sol, work = sys.argv[1], sys.argv[2]
    os.makedirs(work, exist_ok=True)
    text = open(sol).read()
    head = open(os.path.join(EB, "head.yo")).read()
    code = text.split(MARK, 1)[1] if MARK in text else text
    fs = forms(code)
    jobs = int(os.environ.get("GRADE_JOBS", "6"))
    with concurrent.futures.ThreadPoolExecutor(max_workers=jobs) as ex:
        results = list(ex.map(lambda t: grade_task(t, fs, head, work), TASKS))
    for r in results:
        print(json.dumps(r))


if __name__ == "__main__":
    main()
