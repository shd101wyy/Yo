#!/usr/bin/env python3
"""The proved-arm eval: can a model write what the prover accepts? README.md beside this file has the method.

  TOOLCHAIN=<directory of a release, with bin/yo> python3 -I run.py selftest
  TOOLCHAIN=… OUT=<directory outside the repository> KEY=<file with the API key> [MODEL=deepseek-v4.1-flash] [ARMS="lenient proved"] [TASKS=…]
      [SAMPLES=5] [ROUNDS=3] [PARALLEL=4] [BUDGET=40] python3 -I run.py run
  OUT=… python3 -I run.py summary
"""
import concurrent.futures
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
import sandbox  # noqa: E402

KINDS = {"midpoint": "arithmetic", "to-clock": "arithmetic", "weekday": "arithmetic", "at-or": "index", "rotated": "index",
         "days-in-month": "option", "divide": "option", "withdraw": "option", "longest-run": "loop", "parse-port": "loop", "search": "loop", "window-sum": "loop",
         **dict.fromkeys(("common", "count-words", "fit-budget", "max-gain", "parse-time", "ring-pop"), "second set")}
TASKS = os.environ.get("TASKS", " ".join(t for t in KINDS if KINDS[t] != "second set")).split()
ARMS = os.environ.get("ARMS", "lenient proved").split()
MODEL = os.environ.get("MODEL", "deepseek-v4.1-flash")
SAMPLES = int(os.environ.get("SAMPLES", "5"))
ROUNDS = int(os.environ.get("ROUNDS", "3"))
PARALLEL = int(os.environ.get("PARALLEL", "4"))
BUDGET = float(os.environ.get("BUDGET", "40"))
METER_MAX = int(os.environ.get("METER_MAX", "80"))  # percent of the subscription's month that is never passed
FORBIDDEN = re.compile(r"\b(unsafe|assumed|extern|c_include|asm)\s*\(")
# USD for a million tokens on 2026-12-30 (GET https://opencode.ai/inference/go/v1/models): input, cached input, output
PRICES = {"deepseek-v4.1-flash": (0.15, 0.003, 0.60), "hy4-flash": (0.07, 0.003, 0.281), "mimo-v2.6-flash": (0.14, 0.0028, 0.28), "glm-5.3-flash": (0.15, 0.03, 0.50),
          "qwen3.8-flash": (0.15, 0.016, 0.47)}
LOCK = threading.Lock()
STOP = threading.Event()


def toolchain():
    return Path(os.environ["TOOLCHAIN"]).resolve()


def bare(text):
    """The text without comments, spaces and trailing commas: two spellings of one signature are equal."""
    text = re.sub(r"\s+", "", re.sub(r"//[^\n]*", "", text))
    return re.sub(r",(?=[)\]}])", "", text)


def missing_parts(start, code):
    """The given definitions that the answer does not hold as they were given."""
    body = start.split("(...)")[0]
    parts = [p for p in re.split(r"(?m)^(?=\w+ ::)", body) if re.match(r"\w+ ::", p)]
    whole = bare(code)
    return [p.split(" ::")[0] for p in parts if bare(p) not in whole]


def yo(work, args, timeout=300):
    try:
        r = sandbox.program(work, toolchain(), ["/yo/bin/yo", *args], timeout)
        text = (r.stdout + r.stderr).replace(os.path.expanduser("~"), "")  # a linker flag of the machine names it
        return r.returncode, "\n".join(l for l in text.split("\n") if not l.startswith("check: "))
    except subprocess.TimeoutExpired:
        return 124, f"(yo {args[0]} did not end within {timeout} s)"


def grade(code, task):
    base = HERE / "tasks" / task
    g = {"task": task, "check": False, "signature": True, "output": False, "rows": 0, "unproved": [], "codes": [], "panics": 0, "lenient": False, "proved": False, "text": ""}
    said = []
    plain = re.sub(r"//[^\n]*", "", code)
    g["panics"] = len(re.findall(r"\bpanic\s*\(", plain))
    g["asserts"] = len(re.findall(r"\bassert\s*\(", plain))
    g["invariants"] = len(re.findall(r"\binvariant\s*\(", plain))
    changed = missing_parts((base / "start.txt").read_text(), code)
    bad = sorted(set(FORBIDDEN.findall(plain)))
    if changed or bad:
        g["signature"] = False
        g["codes"] = ["RULES"]
        said.append("".join(f"The given part `{c}` is not in the file as it was given.\n" for c in changed) + "".join(f"`{b}` is not allowed.\n" for b in bad))
    with tempfile.TemporaryDirectory(prefix="yo-eval-") as tmp:
        d = Path(tmp)
        (d / "answer.yo").write_text(code)
        shutil.copy(base / "test.yo", d)
        rc, text = yo(d, ["check", "answer.yo", "--report", "--format", "json"])
        line = next((l for l in text.split("\n") if l.startswith('{"summary"')), "")
        if rc or not line:
            g["codes"] += re.findall(r"error\[(E\d+)\]", text)[:6] or ["CHECK"]
            said.append("$ yo check answer.yo\n" + "\n".join(text.strip().split("\n")[:80]))
        else:
            g["check"] = True
            report = json.loads(line)
            g["summary"] = report["summary"]
            g["rows"] = len(report["checks"])
            lines = code.split("\n")
            rows = []
            for c in report["checks"]:
                if c["status"] in ("proved", "nothing to prove", "nothing_to_prove") or (c["kind"] == "requires" and "function's entry" in c["why"]):
                    continue
                g["unproved"].append({k: c[k] for k in ("at", "function", "kind", "callee", "status", "why")})
                at = int(c["at"].split(":")[1]) if c["at"].startswith("answer.yo:") else 0
                kind = c["kind"] + (f" of {c['callee']}" if c["callee"] else "")
                rows.append(f"{c['at']}: {c['function']}: {kind}: {c['status']} ({c['why']})" + (f"\n    {at} | {lines[at - 1].strip()}" if 0 < at <= len(lines) else ""))
            rc, text = yo(d, ["compile", "test.yo", "-o", "test"])
            if rc or not (d / "test").exists():
                g["codes"] += re.findall(r"error\[(E\d+)\]", text)[:6] or ["COMPILE"]
                said.append("$ yo compile test.yo\n" + "\n".join(text.strip().split("\n")[:60]))
            else:
                try:
                    p = sandbox.program(d, toolchain(), ["/work/test"], 20)
                    got = (p.stdout + p.stderr).rstrip("\n").split("\n")
                except subprocess.TimeoutExpired:
                    got = ["(no end after 20 s)"]
                want = (base / "expected.txt").read_text().rstrip("\n").split("\n")
                g["output"] = got == want
                if got != want:
                    g["codes"].append("OUTPUT")
                    k = next((i for i, (a, b) in enumerate(zip(got, want)) if a != b), min(len(got), len(want)))
                    said.append("The hidden test failed. It is this program:\n\n```yo\n" + (base / "test.yo").read_text() + "```\n\nLine " + str(k + 1)
                                + " of what it prints should be\n\n    " + (want[k] if k < len(want) else "(no more lines)") + "\n\nand it is\n\n    " + "\n    ".join(got[k : k + 6] or ["(no more lines)"]))
            g["rows_text"] = "$ yo check answer.yo --report     (only the lines that are not proved)\n" + "\n".join(rows) if rows else ""
    g["lenient"] = g["signature"] and g["output"]
    g["proved"] = g["lenient"] and not g["unproved"]
    g["text"] = "\n\n".join(said)
    return g


def passed(g, arm):
    return g["lenient" if arm == "lenient" else "proved"]


def feedback(g, arm):
    parts = [g["text"]] if g["text"] else []
    if arm != "lenient" and g.get("rows_text"):
        parts.append(g["rows_text"])
    return "\n\n".join(parts)


def prompt(task, arm):
    part = lambda p: p.read_text().rstrip("\n") + "\n"
    t = toolchain()
    return (part(HERE / "intro.md") + "\n<pack>\n" + part(t / "pack" / "context.md") + "</pack>\n\n<manual>\n" + part(t / "docs" / "en-US" / "FORMAL_VERIFICATION.md")
            + "</manual>\n\n# The task\n\n" + part(HERE / "tasks" / task / "task.md") + "\nThe given part of the file:\n\n```yo\n" + part(HERE / "tasks" / task / "start.txt") + "```\n\n"
            + part(HERE / f"arm-{arm}.md") + "\n" + part(HERE / "rules.md"))


REPAIR = "Your file does not pass yet. This is what the tools say of it:\n\n{}\n\nCorrect it, and answer with the whole text of the file again, in one ```yo block.\n"


def cost(model, tokens, when):
    i, c, o = PRICES[model]
    peak = 2 if model.startswith("deepseek") and time.gmtime(when).tm_wday < 5 and (1 <= time.gmtime(when).tm_hour < 4 or 6 <= time.gmtime(when).tm_hour < 10) else 1
    return peak * (tokens["input"] * i + tokens["cache"]["read"] * c + tokens["cache"]["write"] * i + (tokens["output"] + tokens["reasoning"]) * o) / 1e6


def spent(out):
    p = out / "costs.tsv"
    return sum(float(l.split("\t")[-1]) for l in p.read_text().splitlines()) if p.exists() else 0.0


def meter(key):
    """The highest of the subscription's meters that matter here: percent of the month used."""
    r = urllib.request.Request("https://opencode.ai/inference/go/v1/usage", headers={"Authorization": "Bearer " + key, "User-Agent": "yo-eval/1.0"})
    return json.loads(urllib.request.urlopen(r, timeout=60).read())["usage"]


CONFIG = {"$schema": "https://opencode.ai/config.json", "autoupdate": False, "share": "disabled", "snapshots": False, "default_agent": "author",
          "permissions": [{"action": "*", "resource": "*", "effect": "deny"}],
          "agents": {"author": {"mode": "primary", "system": "You write programs. You have no tools: answer in text.", "permissions": [{"action": "*", "resource": "*", "effect": "deny"}]},
                     "title": {"disabled": True}}}


def ask(out, d, name, text, key):
    """One turn of the sample's session; the reply's text."""
    home = d / "home"
    cfg = home / ".config" / "opencode"
    cfg.mkdir(parents=True, exist_ok=True)
    (cfg / "opencode.jsonc").write_text(json.dumps(CONFIG))
    sid = "ses_" + hashlib.sha256((str(d.name) + str((d / "session-seed").read_text())).encode()).hexdigest()[:24]
    for attempt in (1, 2):
        if STOP.is_set() or spent(out) >= BUDGET:
            STOP.set()
            raise RuntimeError("stopped: the budget is used, or another session failed")
        now = time.time()
        try:
            r = sandbox.session(home, out / "proxy.sock", os.path.realpath(shutil.which("opencode") or os.path.expanduser("~/.opencode/bin/opencode")), key,
                                ["run", "--standalone", "--format", "json", "--title", "task", "--session", sid, "--agent", "author", "--model", "opencode-go/" + MODEL, text], 1200)
            log = r.stdout + r.stderr
        except subprocess.TimeoutExpired:
            log = '{"type":"error","error":"no end after 1200 s"}'
        events = [json.loads(l) for l in log.split("\n") if l.startswith("{")]
        with open(d / "events.jsonl", "a") as f:
            f.write(log.replace(key, "KEY") + "\n")
        total, tokens = 0.0, {}
        for e in events:
            if e.get("type") == "step_finish":
                tokens = e["part"]["tokens"]
                total += cost(MODEL, tokens, now)
        with LOCK, open(out / "costs.tsv", "a") as f:
            f.write(f"{time.strftime('%m-%d %H:%M:%S')}\t{name}\t{json.dumps(tokens)}\t{time.time() - now:.0f}\t{total:.6f}\n")
        reply = "".join(e["part"]["text"] for e in events if e.get("type") == "text")
        if reply:
            return reply
        print(f"{name}: no reply (attempt {attempt}): {log.replace(key, 'KEY')[-400:]}", flush=True)
        time.sleep(20)
    raise RuntimeError(f"{name}: no reply twice")


def job(out, key, task, arm, n):
    name = f"{MODEL}+{arm}+{task}+{n}"
    d = out / name
    if (d / "done").exists():
        return
    shutil.rmtree(d, ignore_errors=True)
    d.mkdir(parents=True)
    (d / "session-seed").write_text(str(time.time()))
    text = prompt(task, arm)
    for k in range(ROUNDS + 1):
        (d / f"prompt-{k}.md").write_text(text)
        reply = ask(out, d, f"{name}:{k}", text, key)
        (d / f"reply-{k}.md").write_text(reply)
        blocks = re.findall(r"^```\w*\n(.*?)^```\s*$", reply, re.M | re.S)
        if blocks:
            code = max(blocks, key=len)
            (d / f"answer-{k}.yo").write_text(code)
            g = grade(code, task)
        else:
            g = {"task": task, "check": False, "signature": False, "output": False, "rows": 0, "unproved": [], "codes": ["NO-ANSWER"], "panics": 0, "lenient": False, "proved": False,
                 "text": "Your answer holds no ```yo block with the file."}
        (d / f"grade-{k}.json").write_text(json.dumps(g))
        if passed(g, arm):
            break
        text = REPAIR.format(feedback(g, arm))
    (d / "done").write_text("")
    print(f"{name}: {'pass' if passed(g, arm) else 'FAIL ' + ','.join(g['codes'] or ['UNPROVED'])} in round {k}; {spent(out):.3f} USD so far", flush=True)


def cmd_run():
    out = Path(os.environ["OUT"]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    key = Path(os.environ["KEY"]).read_text().strip()
    m = meter(key)
    print("the subscription's meters:", {k: v["percent"] for k, v in m.items()}, flush=True)
    if m["monthly"]["percent"] >= METER_MAX:
        sys.exit("the month's allowance is nearly used")
    files = sorted(p for p in HERE.rglob("*") if p.is_file() and "__pycache__" not in p.parts) + [toolchain() / "bin" / "yo", toolchain() / "pack" / "context.md"]
    with open(out / "manifest.txt", "a") as f:
        f.write(f"started {time.strftime('%Y-%m-%dT%H:%M:%S')} model {MODEL} arms {ARMS} samples {SAMPLES} rounds {ROUNDS}\n")
        f.writelines(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name if p.is_relative_to(toolchain()) else p.relative_to(HERE)}\n" for p in files)
    sandbox.start_proxy(out / "proxy.sock")
    failed = 0
    with concurrent.futures.ThreadPoolExecutor(PARALLEL) as ex:
        jobs = {ex.submit(job, out, key, t, a, n): (t, a, n) for n in range(1, SAMPLES + 1) for t in TASKS for a in ARMS}
        for i, j in enumerate(concurrent.futures.as_completed(jobs), 1):
            if j.exception():
                failed += 1
                print("FAILED", jobs[j], j.exception(), flush=True)
                if failed >= 4:
                    STOP.set()
            if i % 12 == 0 and not STOP.is_set():
                m = meter(key)
                print("meters:", {k: v["percent"] for k, v in m.items()}, flush=True)
                if m["monthly"]["percent"] >= METER_MAX or any(v["status"] != "ok" for v in m.values()):
                    STOP.set()
    print(f"end: {len(jobs)} samples, {failed} not finished, {spent(out):.3f} USD")


def cmd_selftest():
    """Each reference passes both arms, and each changed one fails as it must."""
    def one(item):
        name, task, code, want = item
        g = grade(code, task)
        got = (g["lenient"], g["proved"])
        return got == want, f"{'ok  ' if got == want else 'FAIL'} {name}: lenient={got[0]} proved={got[1]} rows={g['rows']} codes={g['codes']}" + ("" if got == want else "\n" + feedback(g, "proved"))
    only = sys.argv[2:]
    ref = lambda t: (HERE / "tasks" / t / "ref.yo").read_text()
    items = [(t, t, ref(t), (True, True)) for t in KINDS]
    items += [("window-sum, no invariant", "window-sum", re.sub(r"invariant\(.*?\)\)\),|invariant\(i <= count\),", "", ref("window-sum")), (True, False)),
              ("at-or, wrong at the end", "at-or", ref("at-or").replace("k < n", "k <= n"), (False, False)),
              ("rotated, a clause taken away", "rotated", ref("rotated").replace("requires(start < xs.len()),", ""), (False, False)),
              ("divide, does not compile", "divide", ref("divide").replace(".Ok(a / b)", ".Ok(a / c)"), (False, False))]
    items = [i for i in items if not only or i[1] in only]
    with concurrent.futures.ThreadPoolExecutor(2) as ex:
        results = []
        for ok, line in ex.map(one, items):
            print(line, flush=True)
            results.append(ok)
    sys.exit(not all(results))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd in ("run", "selftest"):
        globals()["cmd_" + cmd]()
    elif cmd == "summary":
        import summarize
        summarize.main(Path(os.environ["OUT"]))
    else:
        sys.exit(__doc__)
