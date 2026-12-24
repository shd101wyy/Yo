#!/usr/bin/env python3
"""Checks plans/reference/VERIFICATION_COVERAGE.md, the list of what Yo can prove.

The page's tables have the header row HEADER. For each row:

  * the id is unique, and every status is one of the sets below;
  * `can` means that CI proves an example (or that the compiler decides it),
    `cannot` has the plan `never` and a reason, `not yet` has any other plan;
  * a status that claims something names its evidence, and the evidence exists;
  * a row that claims `proved` names a function of a fixture that CI's Z3 test
    expects to be proved; `refused` and `assumed` are held to it the same way
    (`expected_outcome`, the one place that reads the prover's record);
  * a status with `not tested` has a line in the table of untested claims.

The page's count line is checked too. Stdlib only, well under a second.

  python3 -I scripts/check-verification-coverage.py
  python3 -I scripts/check-verification-coverage.py --self-test
"""

import re
import sys
import tempfile
from pathlib import Path

PAGE = "plans/reference/VERIFICATION_COVERAGE.md"
KNOWN = "tests/spec/verify-fixtures-known.tsv"
VALID = "tests/spec/fixtures/valid/"
# verifier-std.test.yo asserts that every function of this file is proved.
BATTERY = "tests/spec/verify-straight-line.test.yo"

HEADER = ["Id", "Answer", "What", "Example clause", "Today", "In CI, by Z3", "Planned", "Note"]
UNTESTED_HEADER = ["Id", "Column", "Seen by hand"]
ANSWERS = {"can", "not yet", "cannot"}
TODAY = {"runs", "guard", "unchecked", "refused", "decided", "no clause"}
CI = {"proved", "refused", "assumed", "not tested", "none"}
PLANNED = {"KR", "K5", "K6", "S7", "L6", "PROVEN_CORE", "no plan", "never", "done"}
# A status that claims nothing needs no evidence.
NO_EVIDENCE = {"no clause", "none", "not tested"}

# The page's short paths.
SHORT = {
    "valid/": VALID,
    "negative/": "tests/spec/fixtures/negative/",
    "invalid/": "tests/spec/fixtures/invalid/",
    "cli/": "tests/cli-cases/",
    "internal/": "tests/internal/",
}


def cells(line):
    parts = re.split(r"(?<!\\)\|", line.strip())
    return [c.strip().replace("\\|", "|") for c in parts[1:-1]]


def tables(text, header):
    """(line number, cells) of every row of every table with this header."""
    rows, inside = [], False
    for number, line in enumerate(text.split("\n"), 1):
        if not line.startswith("|"):
            inside = False
        elif cells(line) == header:
            inside = True
        elif inside and not re.fullmatch(r"[|\s:-]+", line):
            rows.append((number, cells(line)))
    return rows


def function_rows(text, name):
    """The rows of the definitions of `name`, as the fixture sweep counts them:
    the 0-based line of the `->` of the function's type."""
    rows = []
    for m in re.finditer(rf"^[ \t]*{re.escape(name)}[ \t]*::?[ \t(]", text, re.M):
        at = text.find("fn(", m.end() - 1)
        if at < 0:
            continue
        at, depth = at + 3, 1
        while depth and at < len(text):
            depth += {"(": 1, ")": -1}.get(text[at], 0)
            at += 1
        arrow = text.find("->", at)
        if arrow >= 0:
            rows.append(text.count("\n", 0, arrow))
    return rows


def expected_outcome(root, path, name):
    """What CI's Z3 test expects of function `name` of `path`: `ok` is proved.
    Returns (outcomes, problem). When the prover's record moves (PROOF_KERNEL
    step KY, then K6), this function is what changes."""
    text = (root / path).read_text(encoding="utf-8")
    rows = function_rows(text, name)
    if not rows:
        return set(), f"{path} defines no function {name}"
    if path == BATTERY:
        return {"ok"}, None
    if not path.startswith(VALID):
        return set(), f"{path} is not a file whose outcomes CI's Z3 test checks ({VALID}, {BATTERY})"
    for line in (root / KNOWN).read_text(encoding="utf-8").split("\n"):
        if not line.startswith("#") and line.split("\t")[0] == path[len(VALID):]:
            return set(), f"{path} is listed in {KNOWN}: it misses its expected outcome"
    headers = dict(re.findall(r"^// expect-outcome:\s+(\d+)\s+(\S+)", text, re.M))
    return {headers.get(str(row), "ok") for row in rows}, None


def check_evidence(root, status, in_ci, refs):
    for ref in refs:
        path, _, symbol = ref.partition("#")
        for short, full in SHORT.items():
            if path.startswith(short):
                path = full + path[len(short):]
        if not (root / path).exists():
            yield f"{ref}: {path} does not exist"
        elif symbol and path.endswith(".test.yo") and path != BATTERY:
            if in_ci and status != "refused":
                yield f"{ref}: `{status}` must name a function of a fixture"
            elif f'test("{symbol}' not in (root / path).read_text(encoding="utf-8"):
                yield f"{ref}: no test of {path} has a name that starts so"
        elif symbol:
            outcomes, problem = expected_outcome(root, path, symbol)
            wanted = {
                "proved": {"ok"},
                "assumed": {"assumed"},
                "refused": {"runtime-checked", "outside-subset"},
            }.get(status, set())
            if problem:
                yield f"{ref}: {problem}"
            elif in_ci and not outcomes <= wanted:
                yield f"{ref}: the page says `{status}`, CI's Z3 test expects {', '.join(sorted(outcomes))}"
        elif in_ci:
            yield f"{ref}: `{status}` must name a function or a test, as path#name"


def check(root):
    text = (root / PAGE).read_text(encoding="utf-8")
    problems, untested, seen = [], set(), {}
    counts = dict.fromkeys(["can", "not yet", "cannot"], 0)
    rows = tables(text, HEADER)
    if not rows:
        problems.append(f"{PAGE}: no table with the header {HEADER}")
    for number, row in rows:
        def err(message):
            problems.append(f"{PAGE}:{number}: {row[0]}: {message}")

        if len(row) != len(HEADER):
            err(f"{len(row)} cells, expected {len(HEADER)}")
            continue
        rid, answer, _what, _example, today, ci, planned, note = row
        if rid in seen:
            err(f"the id is used on line {seen[rid]} too")
        seen[rid] = number
        if answer not in ANSWERS:
            err(f"unknown answer `{answer}`")
            continue
        counts[answer] += 1
        if planned not in PLANNED:
            err(f"unknown plan `{planned}`")
        statuses = {}
        for column, cell, allowed in (("Today", today, TODAY), ("CI", ci, CI)):
            status, _, evidence = cell.partition(": ")
            statuses[column] = status
            if status not in allowed:
                err(f"{column}: unknown status `{status}`")
                continue
            if status == "not tested" or evidence == "not tested":
                untested.add((rid, column))
                continue
            refs = re.findall(r"`([^`]+)`", evidence)
            if not refs and status not in NO_EVIDENCE:
                err(f"{column}: `{status}` names no file; write `{status}: not tested` if there is none")
            for problem in check_evidence(root, status, column == "CI", refs):
                err(f"{column}: {problem}")
            if column == "CI" and status == "proved" and "#" not in evidence:
                err("CI: a proof names a fixture's function")
        shown = statuses["CI"] == "proved" or statuses["Today"] == "decided"
        if (answer == "can") != shown:
            err("the answer is `can` exactly when CI proves an example or the compiler decides it")
        if (answer == "cannot") != (planned == "never"):
            err("the answer is `cannot` exactly when the plan is `never`")
        if (planned == "done") != (statuses["Today"] == "decided"):
            err("the plan is `done` exactly when the compiler decides it")
        if answer == "cannot" and not note:
            err("`cannot` needs its reason in the note")

    listed = {(row[0], column) for _, row in tables(text, UNTESTED_HEADER) for column in row[1].split(", ")}
    for rid, column in sorted(untested - listed):
        problems.append(f"{PAGE}: {rid}: `not tested` under {column} has no line in the table of untested claims")
    for rid, column in sorted(listed - untested):
        problems.append(f"{PAGE}: {rid}: listed as untested under {column}, and its row does not say so")

    line = f"**{len(rows)} rows: {counts['can']} can, {counts['not yet']} not yet, {counts['cannot']} cannot.**"
    if line not in text:
        problems.append(f"{PAGE}: the count line must read {line}")
    return problems, line


def self_test():
    """Each case breaks a good page in one way and names the finding it wants."""
    good_can = "| A-1 | can | w | `e` | runs: `cli/c` | proved: `valid/f.yo#good` | KR | |"
    good_not = "| A-2 | not yet | w | `e` | runs: not tested | refused: `valid/f.yo#bad` | KR | |"
    good_never = "| A-3 | cannot | w | `e` | no clause | none | never | why |"
    cases = [
        (None, None, None),
        (good_can, good_can.replace("#good", "#bad"), "expects runtime-checked"),
        (good_can, good_can.replace("#good", "#gone"), "defines no function gone"),
        (good_can, good_can.replace("cli/c", "cli/d"), "does not exist"),
        (good_can, good_can.replace("runs", "holds"), "unknown status `holds`"),
        (good_can, good_can.replace("valid/f.yo#good", "valid/k.yo#good"), "is listed in"),
        (good_can, good_can.replace("| can |", "| not yet |"), "exactly when CI proves"),
        (good_can, good_can.replace("runs: `cli/c`", "runs"), "names no file"),
        (good_not, good_not.replace("#bad", "#good"), "expects ok"),
        (good_not, good_not.replace("A-2", "A-1"), "used on line"),
        (good_never, good_never.replace("| why |", "| |"), "needs its reason"),
        ("| A-2 | Today | x |", "", "no line in the table of untested claims"),
        ("3 rows", "4 rows", "count line"),
    ]
    failed = 0
    for old, new, wanted in cases:
        page = "\n".join([
            "**3 rows: 1 can, 1 not yet, 1 cannot.**", "",
            "| " + " | ".join(HEADER) + " |", "| --- " * len(HEADER) + "|",
            good_can, good_not, good_never, "",
            "| " + " | ".join(UNTESTED_HEADER) + " |", "| --- | --- | --- |",
            "| A-2 | Today | x |", "",
        ])
        if old:
            assert old in page
            page = page.replace(old, new)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            fixture = "good :: (fn() -> unit)(());\nbad :: (\n  fn(\n    f : (fn() -> i32)\n  ) -> unit\n)(());\n// expect-outcome: 4 runtime-checked\n"
            for path, body in ((PAGE, page), (KNOWN, "# c\nk.yo\tissue\n"), (VALID + "f.yo", fixture),
                               (VALID + "k.yo", fixture), ("tests/cli-cases/c/cmd", "")):
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_text(body, encoding="utf-8")
            problems, _ = check(root)
        ok = any(wanted in p for p in problems) if wanted else not problems
        if not ok:
            failed += 1
            print(f"FAIL: wanted {wanted!r}, got {problems}")
    print(f"self-test: {len(cases) - failed} of {len(cases)} cases pass")
    return 1 if failed else 0


def main():
    if sys.argv[1:] == ["--self-test"]:
        return self_test()
    problems, line = check(Path(__file__).resolve().parent.parent)
    for problem in problems:
        print(problem)
    if not problems:
        print(f"check-verification-coverage: {line.strip('*')}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
