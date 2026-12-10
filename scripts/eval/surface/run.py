#!/usr/bin/env python3
"""The surface audit (plans/backlog/AGENT_ONLY_POSITION.md section 3.5, item TD-1; results in
plans/backlog/AGENT_ONLY_A1_RESULTS.md).

What it measures: which of Yo's surface forms cost an LLM author the most. task.md holds twenty-nine small
self-checking items, each exercising one or more rows of the plan's surface table (tasks.tsv maps item
to form). One *sample* is one model on one arm: a fresh `claude -p` session in an empty directory writes
the whole file (attempt 0); grade.py grades every item on its own with the real compiler; while an item
fails, up to ROUNDS repair rounds follow, each a fresh session that gets the task, its previous file and
the failing items' compiler diagnostics (repair.md) and writes the whole file again.

Arms (the same task text, the same grader):
  pack    a session may run `yo context ...` (and only that; no file reads), told to start with the pack.
  nopack  no command at all: only the Write and Edit tools for its file.
  fix     as pack, and between attempts the harness runs `yo fix` on the file: the graded and
          repaired file is the fixed one (grade-<r>-raw.jsonl keeps the raw file's `check` verdicts).
Models: haiku, sonnet, opus (the `claude -p` aliases). Tokens and cost come from the stream-json log;
every `yo context` call's reply size is logged (chars; the summary divides by 4 for tokens) for DM-3.

Usage: OUT=<dir outside the repo> [MODELS="haiku sonnet opus"] [ARMS="pack nopack fix"] [SAMPLES=3]
         [FIRST_SAMPLE=1] [ROUNDS=3] [PARALLEL=4] [BUDGET=76] [YO=yo] python3 -I scripts/eval/surface/run.py
  Then: python3 -I scripts/eval/surface/summarize.py <OUT>
A sample with a `done` file is skipped (a second invocation resumes). costs.tsv logs every session's
cost; the run stops launching sessions once the sum reaches BUDGET (USD). Items, grader, arms and
prompts are frozen before the measured run: manifest.txt in OUT holds their sha256.
"""
import concurrent.futures
import fcntl
import hashlib
import json
import os
import shutil
import subprocess
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)
import grade as G  # noqa: E402

OUT = os.environ.get("OUT")
MODELS = os.environ.get("MODELS", "haiku sonnet opus").split()
ARMS = os.environ.get("ARMS", "pack nopack fix").split()
SAMPLES = int(os.environ.get("SAMPLES", "3"))
FIRST = int(os.environ.get("FIRST_SAMPLE", "1"))
ROUNDS = int(os.environ.get("ROUNDS", "3"))
PARALLEL = int(os.environ.get("PARALLEL", "4"))
BUDGET = float(os.environ.get("BUDGET", "76"))
YO = os.environ.get("YO", "yo")
CLAUDE = os.environ.get("CLAUDE", "claude")
LOCK = threading.Lock()
STOP = threading.Event()

INTRO = "You are taking part in a small authorship exercise for the Yo programming language."
PACK_NOTE = ("Yo is a statically typed language that compiles to C. The Yo toolchain describes the "
             "language through `yo context`: run `yo context` first (it prints the language pack), then "
             "`yo context --list`, `yo context <module> [name]`, `yo context --search <query>` or "
             "`yo context --doc NAME` whenever you need more. You may run no other command and read no "
             "other file; write your file with the Write tool.")
NOPACK_NOTE = ("Yo is a statically typed language that compiles to C. You have no manual, no compiler "
               "and no command: only the Write and Edit tools for your file. Write the file from what "
               "you know and what the task shows.")
FIX_NOTE = (" Between attempts the harness runs `yo fix` on your file (it applies the compiler's "
            "mechanical repairs and reformats), so the file you are given in a repair round is the "
            "fixed one.")


def sha_manifest():
    lines = ["started %s" % time.strftime("%Y-%m-%dT%H:%M:%S"),
             "yo %s" % subprocess.run([YO, "--version"], capture_output=True, text=True).stdout.strip(),
             "models %s; arms %s; samples %s..%s; rounds %s; budget %s" % (MODELS, ARMS, FIRST, FIRST + SAMPLES - 1, ROUNDS, BUDGET)]
    names = ["task.md", "repair.md", "head.yo", "tasks.tsv", "grade.py", "run.py", "summarize.py"]
    names += sorted("harness/" + f for f in os.listdir(os.path.join(HERE, "harness")))
    names += sorted("expected/" + f for f in os.listdir(os.path.join(HERE, "expected")))
    for n in names:
        p = os.path.join(HERE, n)
        if os.path.exists(p):
            lines.append("%s  %s" % (hashlib.sha256(open(p, "rb").read()).hexdigest(), n))
    with open(os.path.join(OUT, "manifest.txt"), "a") as fh:
        fh.write("\n".join(lines) + "\n")


def spent():
    p = os.path.join(OUT, "costs.tsv")
    if not os.path.exists(p):
        return 0.0
    tot = 0.0
    for l in open(p):
        f = l.rstrip("\n").split("\t")
        try:
            tot += float(f[-1])
        except ValueError:
            pass
    return tot


def log_cost(tag, cost):
    with LOCK:
        with open(os.path.join(OUT, "costs.tsv"), "a") as fh:
            fcntl.flock(fh, fcntl.LOCK_EX)
            fh.write("%s\t%s\t%.4f\n" % (time.strftime("%H:%M:%S"), tag, cost))


def parse_stream(path):
    """Session metrics from the stream-json log."""
    m = {"cost": 0.0, "input": 0, "output": 0, "cache_read": 0, "cache_write": 0, "turns": 0,
         "context": [], "is_error": False, "result": ""}
    uses = {}
    for l in open(path):
        l = l.strip()
        if not l.startswith("{"):
            continue
        try:
            j = json.loads(l)
        except ValueError:
            continue
        t = j.get("type")
        if t == "assistant":
            for c in j.get("message", {}).get("content", []):
                if c.get("type") == "tool_use" and c.get("name") == "Bash":
                    uses[c["id"]] = c.get("input", {}).get("command", "")
        elif t == "user":
            c = j.get("message", {}).get("content", [])
            for x in c if isinstance(c, list) else []:
                if x.get("type") == "tool_result" and x.get("tool_use_id") in uses:
                    body = x.get("content", "")
                    if isinstance(body, list):
                        body = "".join(b.get("text", "") for b in body if isinstance(b, dict))
                    m["context"].append({"cmd": uses[x["tool_use_id"]], "chars": len(body or ""),
                                         "error": bool(x.get("is_error"))})
        elif t == "result":
            u = j.get("usage", {})
            m["cost"] = j.get("total_cost_usd", 0.0) or 0.0
            m["input"] = u.get("input_tokens", 0)
            m["output"] = u.get("output_tokens", 0)
            m["cache_read"] = u.get("cache_read_input_tokens", 0)
            m["cache_write"] = u.get("cache_creation_input_tokens", 0)
            m["turns"] = j.get("num_turns", 0)
            m["is_error"] = bool(j.get("is_error"))
            m["result"] = str(j.get("result", ""))[:300]
    return m


def session(d, tag, model, arm, rnd, prompt_file, sol):
    if STOP.is_set() or spent() >= BUDGET:
        STOP.set()
        raise RuntimeError("budget reached (%.2f of %.2f USD)" % (spent(), BUDGET))
    tools = "Write,Edit" if arm == "nopack" else "Write,Edit,Bash"
    allowed = ["Edit(/%s)" % sol, "Write(/%s)" % sol]
    if arm != "nopack":
        allowed += ["Bash(yo context)", "Bash(yo context:*)"]
    t0 = time.time()
    with open(os.path.join(d, "claude-%d.jsonl" % rnd), "w") as out, open(os.path.join(d, "claude-%d.err" % rnd), "w") as err:
        rc = subprocess.run(
            [CLAUDE, "-p", open(prompt_file).read(), "--model", model, "--output-format", "stream-json",
             "--verbose", "--no-session-persistence", "--strict-mcp-config", "--setting-sources", "",
             "--tools", tools, "--allowedTools"] + allowed,
            stdout=out, stderr=err, cwd=os.path.join(d, "work"), timeout=1800).returncode
    m = parse_stream(os.path.join(d, "claude-%d.jsonl" % rnd))
    m.update({"rc": rc, "seconds": round(time.time() - t0), "round": rnd, "has_file": os.path.exists(sol) and os.path.getsize(sol) > 0})
    json.dump(m, open(os.path.join(d, "session-%d.json" % rnd), "w"))
    log_cost(tag + ":r%d" % rnd, m["cost"])
    return m


def failing_text(rows):
    parts = []
    file_diag_done = False
    for j in rows:
        if "task" not in j or j["pass"]:
            continue
        if j["diag"].startswith("no top-level definition"):
            head, _, rest = j["diag"].partition(". The checker reports")
            parts.append("\n### `%s`\n\n%s." % (j["task"], head))
            if rest and not file_diag_done:
                file_diag_done = True
                parts.append("\n### The whole file\n\n```text\n%s\n```" % rest.split(":\n", 1)[-1])
            continue
        parts.append("\n### `%s`\n\n```text\n%s\n```" % (j["task"], j["diag"] or "(no diagnostic)"))
    return "\n".join(parts)


def prompt_for(arm, rnd, prev_sol, rows, sol):
    note = NOPACK_NOTE if arm == "nopack" else PACK_NOTE + (FIX_NOTE if arm == "fix" else "")
    base = INTRO + " " + note + "\n\n" + open(os.path.join(HERE, "task.md")).read()
    if rnd == 0:
        return base + "\nWrite your file to: %s\n" % sol
    prev = open(prev_sol).read() if os.path.exists(prev_sol) and os.path.getsize(prev_sol) else "// (no file was written)\n"
    return (base + "\n" + open(os.path.join(HERE, "repair.md")).read() + "\n## Your file\n\n```yo\n" + prev +
            "```\n\n## The failing items\n" + failing_text(rows) +
            "\n\nWrite the whole corrected file to: %s\n" % sol)


def job(model, arm, sample):
    d = os.path.join(OUT, "%s-%s-%d" % (model, arm, sample))
    if os.path.exists(os.path.join(d, "done")):
        return
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(os.path.join(d, "work"))
    tag = "%s-%s-%d" % (model, arm, sample)
    rows = []
    for rnd in range(ROUNDS + 1):
        sol = os.path.join(d, "work", "solution-%d.yo" % rnd)
        pf = os.path.join(d, "prompt-%d.md" % rnd)
        open(pf, "w").write(prompt_for(arm, rnd, os.path.join(d, "work", "solution-%d.yo" % (rnd - 1)), rows, sol))
        m = session(d, tag, model, arm, rnd, pf, sol)
        if m["rc"] != 0 and not m["has_file"]:
            raise RuntimeError("session %s round %d exited %d (%s)" % (tag, rnd, m["rc"], m["result"]))
        if m["has_file"]:
            if arm == "fix":
                shutil.copy(sol, sol + ".raw")
                fdir = os.path.join(d, "fix-%d" % rnd)
                os.makedirs(fdir)
                shutil.copy(sol, os.path.join(fdir, "solution.yo"))
                head = open(os.path.join(HERE, "head.yo")).read()
                code = open(sol).read()
                # `yo fix` runs on the whole file (head + code), as a person's project would hold it
                with open(os.path.join(fdir, "solution.yo"), "w") as fh:
                    fh.write(code if G.MARK in code else head + "\n" + code)
                G.run([YO, "fix", "solution.yo"] + G.STD, os.path.join(d, "fix-%d.log" % rnd), cwd=fdir)
                shutil.copy(os.path.join(fdir, "solution.yo"), sol)
                raw = G.grade(sol + ".raw", os.path.join(d, "graw-%d" % rnd), check_only=True)
                with open(os.path.join(d, "grade-%d-raw.jsonl" % rnd), "w") as fh:
                    fh.write("\n".join(json.dumps(r) for r in raw) + "\n")
            rows = G.grade(sol, os.path.join(d, "g-%d" % rnd))
        else:
            rows = [{"task": t, "found": False, "check": False, "compile": False, "output": False, "pass": False,
                     "lines": 0, "codes": ["NOFILE"], "diag": "no top-level definition was found: no file was written"} for t in G.TASKS]
        with open(os.path.join(d, "grade-%d.jsonl" % rnd), "w") as fh:
            fh.write("\n".join(json.dumps(r) for r in rows) + "\n")
        shutil.rmtree(os.path.join(d, "g-%d" % rnd), ignore_errors=True) if os.environ.get("KEEP_GRADE") is None else None
        if all(r["pass"] for r in rows if "task" in r):
            break
    open(os.path.join(d, "done"), "w").write("")


def main():
    if not OUT:
        sys.exit("set OUT to a results directory outside the repository")
    os.makedirs(OUT, exist_ok=True)
    sha_manifest()
    jobs = [(m, a, s) for s in range(FIRST, FIRST + SAMPLES) for m in MODELS for a in ARMS]
    errors = []

    def wrap(j):
        try:
            job(*j)
        except Exception as e:  # noqa: BLE001
            errors.append((j, str(e)))
            print("FAILED %s: %s" % (j, e), file=sys.stderr, flush=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=PARALLEL) as ex:
        list(ex.map(wrap, jobs))
    print("done: %d jobs, %d failed, spent %.2f USD" % (len(jobs), len(errors), spent()))


if __name__ == "__main__":
    main()
