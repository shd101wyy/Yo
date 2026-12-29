#!/usr/bin/env python3
"""The subjects of the error-enum eval (README.md): each is a fresh `claude -p` session without tools, settings or an API key, in an empty directory.

  OUT=<dir> python3 -I scripts/eval/error-enums/session.py smoke
  OUT=<dir> python3 -I scripts/eval/error-enums/session.py answer <sample> …   # at most three at a time

`answer` sends prompt-1.md when the sample has one, else prompt-0.md, and writes the block of the reply to answer-<r>.yo. Grading is `run.py grade`.
A session that reports an error (a limit, a login, a payment) stops everything: rc 3.
"""
import concurrent.futures
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

OUT = Path(os.environ["OUT"])
STOP = threading.Event()
# The machine's environment and its normal login, without a key, another base URL, or what ties a session to the one that starts it.
DROP = re.compile(r"^(ANTHROPIC_.*|.*_BASE_URL|CLAUDECODE|CLAUDE_(?!CONFIG_DIR$).*)$")
SMOKE = ("Do not use any tool. List what you were given besides this message: every project instruction file (such as CLAUDE.md or AGENTS.md), every "
         "memory file, every earlier message of a user, and every tool you can call. Quote the first line of each. Say \"none\" for a kind that is absent.")


def ask(model, prompt, log):
    """The reply of a new session; its JSON goes to `log`."""
    env = {k: v for k, v in os.environ.items() if not DROP.match(k)}
    with tempfile.TemporaryDirectory(prefix="yo-eval-", dir="/var/tmp") as work:
        for d in [Path(work), *Path(work).parents]:
            for f in ("CLAUDE.md", "CLAUDE.local.md", "AGENTS.md"):
                if (d / f).exists():
                    sys.exit(f"{d / f} would be read by the session")
        r = subprocess.run(["claude", "-p", "--model", model, "--effort", "high", "--output-format", "json", "--setting-sources", "", "--tools", "",
                            "--strict-mcp-config", "--disable-slash-commands", "--no-session-persistence"],
                           input=prompt, cwd=work, env=env, capture_output=True, text=True, timeout=1200)
    Path(log).write_text(r.stdout + r.stderr)
    try:
        reply = json.loads(r.stdout)
    except ValueError:
        reply = {"is_error": True, "result": r.stdout + r.stderr}
    if r.returncode or reply.get("is_error"):
        STOP.set()
        raise RuntimeError(f"STOP ({log}): {str(reply.get('result'))[:500]}")
    return reply


def answer(name):
    if STOP.is_set():
        return f"{name}: not started"
    d = OUT / name
    k = 1 if (d / "prompt-1.md").exists() else 0
    if (d / f"answer-{k}.yo").exists():
        return f"{name}: answered already"
    reply = ask(name.split("-")[0], (d / f"prompt-{k}.md").read_text(), d / f"session-{k}.json")
    blocks = re.findall(r"^```\w*\n(.*?)^```\s*$", reply["result"], re.M | re.S)
    if not blocks:
        return f"{name}: no answer in round {k}"
    (d / f"answer-{k}.yo").write_text(max(blocks, key=len))
    return f"{name}: round {k}, {','.join(reply.get('modelUsage', {}))}, {reply.get('num_turns')} turn(s), {round(reply.get('duration_ms', 0) / 1000)} s"


def main():
    if sys.argv[1:] == ["smoke"]:
        OUT.mkdir(parents=True, exist_ok=True)
        for m in ("opus", "sonnet"):
            reply = ask(m, SMOKE, OUT / f"smoke-{m}.json")
            print(f"## {m}: {','.join(reply.get('modelUsage', {}))}\n{reply['result']}\n")
    elif len(sys.argv) > 2 and sys.argv[1] == "answer":
        with concurrent.futures.ThreadPoolExecutor(3) as ex:
            jobs = [ex.submit(answer, n) for n in sys.argv[2:]]
            for j in jobs:
                if j.exception():
                    print(j.exception(), flush=True)
                else:
                    print(j.result(), flush=True)
        sys.exit(3 if STOP.is_set() else 0)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
