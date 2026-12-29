#!/usr/bin/env python3
"""The error-enum eval: prompts, grader and summary. README.md beside this file has the method and the threshold."""
import collections
import concurrent.futures
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
TASKS = ["extend", "order", "widen", "narrow"]
COMBINING = TASKS[:3]
TARGET = {"extend": "open_service", "order": "place_order", "widen": "show_profile", "narrow": "page_or_default"}
MODELS = ["opus", "sonnet"]
SAMPLES = 10
YO = os.environ.get("YO", "yo")
STD = ["--std-path", os.environ["YO_STD"]] if os.environ.get("YO_STD") else []
DIAG_LINES = 60


def out_dir():
    if not os.environ.get("OUT"):
        sys.exit("set OUT to a directory outside the repository")
    return Path(os.environ["OUT"])


def yo(args, cwd):
    r = subprocess.run([YO, *args, *STD], cwd=cwd, capture_output=True, text=True, timeout=600)
    return r.returncode, r.stdout + r.stderr


def shown(text, cwd):
    """What a person sees of the output: no progress lines, no path of the grader."""
    lines = [l for l in text.replace(str(cwd) + "/", "").split("\n") if not l.startswith("check: ")]
    # clang's warnings and Yo's note about the allocator say nothing about the answer
    keep = "\n".join(lines).strip().split("\n")
    first = next((i for i, l in enumerate(keep) if l.startswith("error")), 0)
    return "\n".join(keep[first : first + DIAG_LINES])


def error_type(code, task):
    """The text of E in the target's `-> Result(T, E)`; for the report alone."""
    m = re.search(rf"^{TARGET[task]}\s*::.*?->\s*(?:\([^()]*:\s*)?Result\(\s*\w+\s*,\s*(.+?)\)\)?\s*\)?\s*\(", code, re.M | re.S)
    return m.group(1).strip() if m else ""


def definition(code, name):
    m = re.search(rf"^{re.escape(name)}\s*::(.*?);\s*$", code, re.M | re.S) if re.fullmatch(r"\w+", name) else None
    return m.group(1) if m else ""


def grade(answer, task):
    code = Path(answer).read_text()
    r = {"task": task, "lines": sum(1 for l in code.split("\n") if l.strip() and not l.strip().startswith("//")),
         "map_err": len(re.findall(r"\bmap_err\(", code)), "error": error_type(code, task), "any": False, "pass": False, "class": "", "text": ""}
    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp).resolve()
        for f in (HERE / "tasks" / task).glob("*.yo"):
            shutil.copy(f, d)
        (d / "answer.yo").write_text(code)

        def failed(what, text):
            codes = re.findall(r"error\[(E\d+)\]", text)
            r["class"] = codes[0] if codes else what
            r["text"] = shown(text, d)
            return r

        rc, text = yo(["check", "answer.yo"], d)
        if rc:
            return failed("check", text)
        r["any"] = yo(["check", "any.yo"], d)[0] == 0
        rc, text = yo(["compile", "test.yo", "-o", "test"], d)
        if rc or not (d / "test").exists():
            return failed("compile", text)
        try:
            p = subprocess.run([str(d / "test")], capture_output=True, text=True, timeout=20)
            got = (p.stdout + p.stderr).rstrip("\n").split("\n")
        except subprocess.TimeoutExpired:
            got = ["(no end after 20 s)"]
        want = (HERE / "tasks" / task / "expected.txt").read_text().rstrip("\n").split("\n")
        if got != want:
            r["class"] = "output"
            r["text"] = ("The file compiles. The test prints for each call: its argument, what `failure_code` gives, and the value of a success.\n\nexpected:\n"
                         + "\n".join(want) + "\n\nprinted:\n" + "\n".join(got[:20]))
            return r
        if task == "narrow":
            wide = r["error"] == "PageError" or re.search(r"\bPageError\b|\bNotFound\b", definition(code, r["error"]))
            if yo(["check", "narrowed.yo"], d)[0] == 0 or wide:
                r["class"] = "not narrowed"
                r["text"] = "The file compiles, and the test prints what it should. The type of the result still has a case for a page that is not found."
                return r
    r["pass"] = True
    return r


def prompt(task, earlier=None):
    part = lambda p: p.read_text().rstrip("\n") + "\n"
    base = HERE / "tasks" / task
    text = part(HERE / "intro.md") + "\n# The language pack\n\n" + part(ROOT / "pack" / "context.md")
    text += "\n# `sources.yo`\n\n```yo\n" + part(base / "sources.yo") + "```\n\n# The task\n\n" + part(base / "task.md")
    if earlier:
        code, output = earlier
        text += "\n" + part(HERE / "repair.md") + "\n```yo\n" + code.rstrip("\n") + "\n```\n\n```text\n" + output + "\n```\n"
    return text + "\n" + part(HERE / "answer.md")


def cmd_prompts():
    out = out_dir()
    out.mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in HERE.rglob("*") if p.is_file() and "__pycache__" not in p.parts) + [ROOT / "pack" / "context.md"]
    lines = [f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(ROOT)}" for p in files]
    lines.append(f"{hashlib.sha256(Path(shutil.which(YO)).read_bytes()).hexdigest()}  the compiler")
    (out / "manifest.txt").write_text("\n".join(lines) + "\n")
    for m in MODELS:
        for t in TASKS:
            for n in range(1, SAMPLES + 1):
                d = out / f"{m}-{t}-{n}"
                d.mkdir(exist_ok=True)
                (d / "prompt-0.md").write_text(prompt(t))
    print(f"{len(MODELS) * len(TASKS) * SAMPLES} prompts in {out}")


def grade_sample(name):
    d = out_dir() / name
    task = name.split("-")[1]
    done = []
    for k in (0, 1):
        answer = d / f"answer-{k}.yo"
        saved = d / f"grade-{k}.json"
        if saved.exists():
            g = json.loads(saved.read_text())
        elif answer.exists():
            g = grade(answer, task)
            saved.write_text(json.dumps(g))
        else:
            break
        done.append(f"{k}: {'pass' if g['pass'] else 'FAIL ' + g['class']}{' AnyError' if g['any'] else ''}")
        if g["pass"]:
            break
        if k == 0:
            (d / "prompt-1.md").write_text(prompt(task, (answer.read_text(), g["text"])))
    return f"{name}  " + "  ".join(done or ["no answer"])


def cmd_grade(names):
    with concurrent.futures.ThreadPoolExecutor(2) as ex:
        for line in ex.map(grade_sample, names):
            print(line, flush=True)


def cmd_collect(name, transcript):
    """The answer of the agent whose transcript this is, as answer-0.yo or, after a repair prompt, answer-1.yo."""
    d = out_dir() / name
    k = 1 if (d / "prompt-1.md").exists() else 0
    calls, report, model = [], None, ""
    for line in open(transcript):
        message = json.loads(line).get("message", {})
        if not isinstance(message, dict) or not isinstance(message.get("content"), list):
            continue
        model = message.get("model", model)
        for c in message["content"]:
            if c.get("type") == "tool_use" and c["name"] == "SubagentHandback":
                report = c["input"].get("message", "")
            elif c.get("type") == "tool_use":
                calls.append(f"{c['name']} {c['input'].get('file_path', c['input'])}")
    if not model.startswith("claude-" + name.split("-")[0]):
        sys.exit(f"{name}: DISCARD, the model is {model}")
    other = [c for c in calls if c != f"Read {d / f'prompt-{k}.md'}"]
    if other:
        sys.exit(f"{name}: DISCARD, it used {other}")
    blocks = re.findall(r"^```\w*\n(.*?)^```\s*$", report or "", re.M | re.S)
    if not blocks:
        sys.exit(f"{name}: no answer")
    (d / f"answer-{k}.yo").write_text(max(blocks, key=len))
    with open(d / "agents.txt", "a") as f:
        f.write(f"{k}\t{model}\t{transcript}\n")
    print(grade_sample(name))


NO_NOMINAL = re.compile(r"^(String|str|&.*|[iu]\d+|usize|isize|bool|unit)$")


def cmd_summary():
    out = out_dir()
    rows, classes = [], collections.Counter()
    for m in MODELS:
        for t in TASKS:
            n = first = final = bad = anys = rounds = maps = 0
            lines = []
            for i in range(1, SAMPLES + 1):
                gs = [json.loads(p.read_text()) for p in sorted((out / f"{m}-{t}-{i}").glob("grade-*.json"))]
                n += 1
                if not gs:
                    bad += 1
                    classes[(t, m, 0, "no answer")] += 1
                    continue
                last = gs[-1]
                first += gs[0]["pass"]
                final += last["pass"]
                rounds += len(gs) - 1
                fell = last["any"] or bool(NO_NOMINAL.match(last["error"]))
                anys += last["any"]
                bad += (not last["pass"]) or fell
                maps += last["map_err"]
                lines.append(last["lines"])
                for k, g in enumerate(gs):
                    if not g["pass"]:
                        classes[(t, m, k, g["class"])] += 1
            rows.append((m, t, n, first, final, rounds, anys, bad, maps, sorted(lines)[len(lines) // 2] if lines else 0))
    print("| Model | Task | Samples | Passed first | Passed after one repair | Repair rounds | `AnyError` | Bad | `map_err` calls | Lines, median |")
    print("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    for r in rows:
        print("| " + " | ".join(str(x) for x in r) + " |")
    for who in [[m] for m in MODELS] + [MODELS]:
        c = [r for r in rows if r[0] in who and r[1] in COMBINING]
        n, bad = sum(r[2] for r in c), sum(r[7] for r in c)
        print(f"\ncombining, {' and '.join(who)}: passed first {sum(r[3] for r in c)}/{n}, after one repair {sum(r[4] for r in c)}/{n}, bad {bad}/{n} = {100 * bad / n:.1f}%")
    print(f"\nmore than 15% bad of all combining functions: {'YES, #2861 is reopened' if bad / n > 0.15 else 'no'}")
    print("\n| Task | Model | Attempt | Class | Count |\n| --- | --- | --- | --- | --- |")
    for (t, m, k, c), n in sorted(classes.items()):
        print(f"| {t} | {m} | {k + 1} | {c} | {n} |")


def cmd_selftest():
    want = {"extend": (True, False, ""), "extend-any": (True, True, ""), "order": (True, False, ""), "widen": (True, False, ""),
            "narrow": (True, False, ""), "narrow-wide": (False, False, "not narrowed")}
    bad = 0
    for name, w in want.items():
        g = grade(HERE / "refs" / f"{name}.yo", name.split("-")[0])
        ok = (g["pass"], g["any"], g["class"]) == w
        bad += not ok
        print(f"{'ok  ' if ok else 'FAIL'} {name}: pass={g['pass']} any={g['any']} class={g['class']!r} error={g['error']!r} lines={g['lines']}")
        if not ok:
            print(g["text"])
    g = grade(HERE / "tasks" / "extend" / "start.yo", "extend")
    print(f"{'ok  ' if g['class'] == 'output' else 'FAIL'} the start file of extend: class={g['class']!r}")
    sys.exit(bool(bad) or g["class"] != "output")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "grade" and len(sys.argv) > 2:
        cmd_grade(sys.argv[2:])
    elif cmd == "collect" and len(sys.argv) == 4:
        cmd_collect(sys.argv[2], sys.argv[3])
    elif cmd in ("prompts", "summary", "selftest"):
        globals()["cmd_" + cmd]()
    else:
        sys.exit(__doc__ + "\nusage: run.py selftest | prompts | collect <sample> <transcript> | grade <sample>… | summary")
