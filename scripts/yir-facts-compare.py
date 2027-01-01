#!/usr/bin/env python3
"""Compare the checker's rejections with the loans pass's, unit by unit.

plans/backlog/LOAN_FACTS_PASS.md §8.1 (the ruling of 2026-12-24). Under
YO_BORROW_FACTS a body that either side rejects prints one line:

  [loan-facts] <key> instance=<i|-> checker=<code>@<token>|ACCEPT then=<code>@<token> ...
      pass=ACCEPT | pass=<code>@<token>:<rule> pass-then=... | pass=skip:<why> | pass=-
      [unreached=<module>:<row>;...] [needs=<rule>,...] [skip=failed:<code>|abstract]

and two lines stand outside every body: `[loan-facts] signature checker=<code>
at <token>` and `[loan-facts] executed checker=<code> at <token>`.

A unit is a program of a corpus (every body of one `yo check`) or a whole
`yo check` of a tree (`run/src`, `run/std`). The manifest names the units:

  <id> TAB <expect> TAB <log>        expect: accept | E0xxx | - (none)

For each unit the entries of the two sides are paired (same code, same
line), and what is left over must be excused by a rule of §8.1 or explained by
a row of tests/origins/facts/DISAGREEMENTS.tsv. A left-over entry with no row
fails, and so does a row that explains nothing.

  python3 -I scripts/yir-facts-compare.py --manifest m.tsv --ledger tests/origins/facts/DISAGREEMENTS.tsv
  python3 -I scripts/yir-facts-compare.py --self-test
"""

import argparse
import os
import re
import sys
import tempfile

OWNED = {"E0910", "E0911", "E0912", "E0923", "E0942"}
GENERATED = "auto-generated"
KINDS = {
    "hole", "precision", "pass-bug", "facts-wrong", "design", "code", "site",
    "follow-on", "cut-short", "no-verdict", "missed",
}
# A row of these kinds is a fault somebody has to fix: no gate passes with one.
FAULT_KINDS = {"pass-bug", "facts-wrong", "design"}
# B4 also wants these gone (§8.3).
B4_KINDS = FAULT_KINDS | {"hole", "code", "site", "cut-short", "no-verdict", "missed"}
ERROR_CODE = re.compile(r"error\[(E\d{4})\]")
# What the lowering says of a body it gave the pass no lowered form of
# (`YO_YIR=survey` names each; src/evaluator/yir-build/build.yo). Such a body
# has a `[loan-facts]` line only when the checker rejected it, so without
# these its silence would read as an accept.
UNLOWERED = re.compile(r"^\[yir\] unlowered (?!:)(.+?): body (\S+?)#\d+ at ")
FAULT = re.compile(r"^\[yir\] fault (\S+): body (\S+?)#\d+: ")
OPEN_IMPL = re.compile(r"^\[yir\] skipped unresolved Impl: body (\S+?)#\d+$")
# A verdict of the pass on a body the checker has no record of.
PASS_ONLY = re.compile(r"^\[loan-pass-only\] (\S+#\d+) (pass=.*)$")


def elsewhere(key):
    """Whether a body's key names std or generated code: no program of a corpus owns it."""
    module = key.rsplit(":", 2)[0] if key.count(":") >= 2 else key
    return module == GENERATED or module.startswith("std/") or "/std/" in module
# The solver's rules, in the order of LOAN_FACTS_PASS §5 (src/evaluator/loans/solve.yo).
RULES = [
    "classes", "H1", "H2", "H3", "H4", "old-save", "C1", "C2", "N1", "N2", "N3", "N4",
    "rule-3", "rule-4", "G6", "C16", "lazy", "N5",
]


def is_tree_run(ident):
    """Whether a unit is the check of a whole tree (`run/src`). It is judged by its
    bodies that have a verdict, and its rows only where the manifest has it."""
    return ident.startswith("run/")


def line_of(position):
    """`<module>:<row>` of `<module>:<row>:<column>`."""
    return position.rsplit(":", 1)[0]


CHAR_LITERAL = re.compile(r"'(?:\\.|[^'\\])'")


def line_depths(text):
    """The nesting of `{` and `(` at the start of each line of `text`.

    Comments, strings, template strings and character literals are skipped.
    A template's `${...}` is skipped with it: what it holds is balanced.
    """
    depths = [0]
    depth = 0
    in_template = False
    i = 0
    while i < len(text):
        c = text[i]
        if c == "\n":
            depths.append(depth)
        elif in_template:
            if c == "\\":
                i += 1
            elif c == "`":
                in_template = False
        elif c == "`":
            in_template = True
        elif c == "/" and text.startswith("//", i):
            while i + 1 < len(text) and text[i + 1] != "\n":
                i += 1
        elif c == '"':
            i += 1
            while i < len(text) and text[i] != '"':
                i += 2 if text[i] == "\\" else 1
        elif c == "'" and CHAR_LITERAL.match(text, i):
            i = CHAR_LITERAL.match(text, i).end() - 1
        elif c in "{(":
            depth += 1
        elif c in "})":
            depth -= 1
        i += 1
    return depths


def dead_after(named, entry_line, source_root):
    """Why the source text does not show `entry_line` dead after `named`, or "".

    Both are `<module>:<row>`. The named line begins with `return(` or
    `panic(`, the entry's line comes after it, and between the two the
    nesting never falls below the named line's: the entry is in the block
    the path left, or inside it. This reads the text alone, so it does not
    share a fault with the lowering's `unreached=`.
    """
    module, _, row = named.rpartition(":")
    entry_module, _, entry_row = entry_line.rpartition(":")
    if not row.isdigit() or not entry_row.isdigit():
        return f"`{named}` and `{entry_line}` are not `<module>:<row>`"
    if module != entry_module:
        return f"{named} is in another module than {entry_line}"
    first, last = int(row), int(entry_row)
    try:
        with open(os.path.join(source_root, module), encoding="utf-8", errors="replace") as handle:
            text = handle.read()
    except OSError as error:
        return f"the source of {module} is not readable: {error}"
    lines = text.split("\n")
    if first < 1 or last > len(lines):
        return f"{module} has {len(lines)} lines"
    if last <= first:
        return f"{entry_line} is not after {named}"
    start = lines[first - 1].lstrip()
    if not (start.startswith("return(") or start.startswith("panic(")):
        return f"{named} does not begin with `return(` or `panic(`"
    depths = line_depths(text)
    low = min(depths[first:last])
    if low < depths[first - 1]:
        return f"the block of {named} closes before {entry_line}"
    return ""


class Entry:
    def __init__(self, code, line, mark=""):
        self.code = code
        self.line = line
        self.mark = mark  # the pass's rule, with `+` when the entry follows from an earlier refusal

    def key(self):
        return (self.code, self.line)

    def text(self):
        return f"{self.code}@{self.line}"


def parse_entry(text, has_rule, key=""):
    """An entry of a body whose key is `key`.

    A statement made from a node the evaluator rewrote (a projection tail's
    `&mut place`) carries a generated token: the module is `auto-generated`,
    the row and column are the source's. An entry there, of either side, is
    paired by the body's own module.
    """
    code, _, position = text.partition("@")
    mark = ""
    if has_rule:
        position, _, mark = position.rpartition(":")
    line = line_of(position)
    module, _, row = line.rpartition(":")
    own = key.rsplit(":", 2)[0] if key.count(":") >= 2 else ""
    if module == GENERATED and own and own != GENERATED:
        line = f"{own}:{row}"
    return Entry(code, line, mark)


class Body:
    """One `[loan-facts]` line of a body."""

    def __init__(self):
        self.key = ""
        self.instance = "-"
        self.checker = []
        self.passed = []
        self.pass_state = "-"  # accept | reject | skip:<why> | -
        self.unreached = set()
        self.needs = set()
        self.skip = ""


def parse_line(line):
    """A `[loan-facts]` line as (kind, value): body, signature, executed, or bad."""
    fields = line.split()
    if len(fields) < 2 or fields[0] != "[loan-facts]":
        return ("none", None)
    if fields[1] in ("signature", "executed"):
        code = ""
        for field in fields[2:]:
            if field.startswith("checker="):
                code = field[len("checker="):]
        if fields[1] == "executed":
            return (fields[1], parse_entry(f"{code}@{fields[-1]}", False))
        return (fields[1], code)
    body = Body()
    body.key = fields[1].split("#", 1)[0]
    for field in fields[2:]:
        name, sep, value = field.partition("=")
        if not sep:
            return ("bad", line)
        if name == "instance":
            body.instance = value
        elif name in ("checker", "then"):
            if value != "ACCEPT":
                body.checker.append(parse_entry(value, False, body.key))
        elif name in ("pass", "pass-then"):
            if value == "ACCEPT":
                body.pass_state = "accept"
            elif value == "-" or value.startswith("skip:"):
                body.pass_state = value
            else:
                body.pass_state = "reject"
                body.passed.append(parse_entry(value, True, body.key))
        elif name == "unreached":
            body.unreached = set(value.split(";"))
        elif name == "needs":
            body.needs = set(value.split(","))
        elif name == "skip":
            body.skip = value
        else:
            return ("bad", line)
    name_generated(body)
    return ("body", body)


def name_generated(body):
    """Give the generated entries of a body that is itself generated the other side's module.

    The key of such a body (a `Drop` impl's `drop`, say) names no module, so
    `parse_entry` leaves its entries at `auto-generated:<row>`; the other side
    may name the same row of the program.
    """
    for mine, theirs in ((body.checker, body.passed), (body.passed, body.checker)):
        for entry in mine:
            module, _, row = entry.line.rpartition(":")
            if module != GENERATED:
                continue
            named = {e.line for e in theirs if e.code == entry.code and e.line.rpartition(":")[2] == row and e.line != entry.line}
            if len(named) == 1:
                entry.line = named.pop()


def is_trial(body, instanced):
    """Whether a body without a verdict is the definition-time trial of a generic body.

    §2 does not lower a trial: its instances are judged. The evaluator marks
    most of them `skip=abstract`; a trial whose open type is in its signature
    has no mark, and is known by an instance at its position that has a
    verdict (`instanced`). A refused body (a fault of the builder) is never one.
    """
    if body.instance != "-" or body.pass_state not in ("skip:open", "skip:unlowered"):
        return False
    return body.skip == "abstract" or (body.pass_state == "skip:open" and body.key in instanced)


class Unit:
    def __init__(self, ident, expect):
        self.ident = ident
        self.expect = expect
        self.bodies = {}  # (key, instance) -> Body: the last line of a body stands
        self.signature = []
        self.executed = []
        self.bad = []
        self.error_codes = []
        self.ran = False  # the process printed the lowering's counts: the pass was reached
        self.silent = {}  # key -> skip:<why>, of the bodies the lowering named as not lowered

    def read(self, text):
        for line in text.splitlines():
            for code in ERROR_CODE.findall(line):
                self.error_codes.append(code)
            if line.startswith("[yir] "):
                if line.startswith("[yir] lowered: ") or line.startswith("[yir] pass: "):
                    self.ran = True
                m = UNLOWERED.match(line)
                if m:
                    self.silent[m.group(2)] = "skip:unlowered"
                m = FAULT.match(line)
                if m:
                    self.silent[m.group(2)] = "skip:refused"
                m = OPEN_IMPL.match(line)
                if m:
                    self.silent[m.group(1)] = "skip:open"
                continue
            m = PASS_ONLY.match(line)
            if m:
                kind, value = parse_line(f"[loan-facts] {m.group(1)} instance=- checker=ACCEPT {m.group(2)}")
                if kind == "body":
                    self.bodies[(value.key, "pass-only")] = value
                else:
                    self.bad.append(line)
                continue
            start = line.find("[loan-facts] ")
            if start < 0:
                continue
            kind, value = parse_line(line[start:])
            if kind == "body":
                self.bodies.pop((value.key, value.instance), None)
                self.bodies[(value.key, value.instance)] = value
            elif kind == "signature":
                self.signature.append(value)
            elif kind == "executed":
                self.executed.append(value)
            elif kind == "bad":
                self.bad.append(value)


def dedupe(entries):
    seen = set()
    out = []
    for entry in entries:
        if entry.key() not in seen:
            seen.add(entry.key())
            out.append(entry)
    return out


class Row:
    def __init__(self, number, cells):
        self.number = number
        self.ident, self.checker, self.passed, self.kind, self.evidence, self.issue = cells
        self.used = False
        self.closed = False  # its evidence was checked by this run: it blocks no gate


def read_ledger(path):
    rows = []
    problems = []
    if not path or not os.path.exists(path):
        return rows, problems
    with open(path, encoding="utf-8") as handle:
        for number, raw in enumerate(handle, 1):
            line = raw.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            cells = line.split("\t")
            if cells[0] == "id":
                continue
            if len(cells) != 6:
                problems.append(f"ledger line {number}: {len(cells)} columns, not 6")
                continue
            row = Row(number, cells)
            if row.kind not in KINDS:
                problems.append(f"ledger line {number}: `{row.kind}` is no kind")
                continue
            rows.append(row)
    return rows, problems


class Report:
    def __init__(self):
        self.failures = []
        # Printed in every run, also when none was met.
        self.counts = {"marked:n-follow-on": 0, "marked:unreached": 0}
        self.notes = []
        self.needs = {}  # rule -> units whose entries change without it
        self.unjudged = []  # (unit, expect, keys): the units with a body of their own that has no verdict

    def count(self, name, by=1):
        self.counts[name] = self.counts.get(name, 0) + by

    def fail(self, ident, text):
        self.failures.append(f"{ident}: {text}")

    def failed(self, ident):
        prefix = ident + ": "
        return any(f.startswith(prefix) for f in self.failures)


def names_entry(cell):
    return cell not in ("-", "", "ACCEPT")


def claim(cell, left, excused):
    """Remove the entry the row's cell names from the left-over or the excused ones."""
    if not names_entry(cell):
        return True
    for pool in (left, excused):
        for entry in pool:
            if entry.text() == cell:
                pool.remove(entry)
                return True
    return False


def compare_unit(unit, rows, units, report, allow_no_verdict, excuse_known=False, source_root="."):
    ident = unit.ident
    for line in unit.bad:
        report.fail(ident, f"a [loan-facts] line that does not parse: {line}")
    # A function literal in the body of a compile-time function is judged as a body of its
    # own while that function runs: its refusal has the body's line and this one.
    of_bodies = {entry.key() for body in unit.bodies.values() for entry in body.checker}
    for entry in unit.executed:
        if entry.key() not in of_bodies:
            report.fail(ident, f"an owned code raised while a function runs at compile time ({entry.code}): it has no ruling yet")
    if unit.signature:
        report.count("signature")
    if unit.expect.startswith("E") and unit.expect not in OWNED:
        report.count("not-owned")
        return
    my_rows = [row for row in rows if row.ident == ident]

    # An owned code that reached the user with no line: a raise site that was not routed.
    routed = bool(unit.bodies) or bool(unit.signature) or bool(unit.executed)
    raised = [code for code in unit.error_codes if code in OWNED]
    if raised and not routed:
        report.fail(ident, f"{raised[0]} was raised and no [loan-facts] line names it: a raise site that is not routed")
        return
    if unit.signature and not unit.bodies:
        return

    # A body that a rule the pass does not own ended: a row by name, never agreement.
    cut = [body for body in unit.bodies.values() if body.skip.startswith("failed:")]
    if cut:
        report.count("cut-short")
        row = next((r for r in my_rows if r.kind == "cut-short"), None)
        if row is None:
            report.fail(ident, f"cut short by {cut[0].skip[len('failed:'):]} after an owned rejection, and no cut-short row")
        else:
            row.used = True
        return

    # Nothing shows that the pass was reached: no line is then no verdict.
    if not unit.ran:
        report.count("silent")
        report.fail(ident, "nothing shows that the pass ran in this process (no `[yir] lowered:` or `[yir] pass:` count): no line is not an accept")
        return

    # A body the pass gave no verdict on: one whose line says so, and one the
    # lowering named as not lowered, which has no line when the checker
    # accepted it. A body of std or of generated code is counted and is no
    # part of this unit's verdict: std's own run judges std.
    # A trial is judged by its instances: what the checker says of it stays
    # among the entries below, where an instance's entry pairs it or a row
    # explains it.
    unjudged = []
    lined = set()
    instanced = {b.key for b in unit.bodies.values() if b.instance != "-" and b.pass_state in ("accept", "reject")}
    for body in unit.bodies.values():
        if is_trial(body, instanced):
            lined.add(body.key)
            report.count("trial")
        elif body.pass_state == "-" or body.pass_state.startswith("skip:"):
            lined.add(body.key)
            # With an entry of the checker the body is this unit's whatever its module.
            if elsewhere(body.key) and not body.checker:
                report.count("no-verdict-elsewhere:" + body.pass_state)
            else:
                unjudged.append((body.pass_state, body.key))
    for key in sorted(unit.silent):
        if key in lined:
            continue
        if elsewhere(key):
            report.count("no-verdict-elsewhere:" + unit.silent[key])
        else:
            unjudged.append((unit.silent[key], key))
    if unjudged:
        for state, _key in unjudged:
            report.count("no-verdict:" + (state if state != "-" else "not-reached"))
        report.unjudged.append((ident, unit.expect, [key for _state, key in unjudged]))
        named = any(row.kind == "no-verdict" for row in my_rows)
        if not allow_no_verdict and not named:
            report.fail(ident, f"the pass has no verdict ({unjudged[0][0]}) on {unjudged[0][1]}")
        if not is_tree_run(ident) and not named:
            return

    # In the check of a whole tree a body the pass did not judge is counted
    # above and compared with nothing.
    bodies = [b for b in unit.bodies.values() if not (is_tree_run(ident) and (b.pass_state == "-" or b.pass_state.startswith("skip:")))]
    checker = dedupe([e for body in bodies for e in body.checker])
    passed = dedupe([e for body in bodies for e in body.passed])
    unreached = set()
    for body in bodies:
        unreached |= body.unreached

    # (1) Entry by entry.
    checker_keys = {e.key() for e in checker}
    passed_keys = {e.key() for e in passed}
    paired_lines = {e.line for e in checker if e.key() in passed_keys}
    left_c = [e for e in checker if e.key() not in passed_keys]
    left_p = [e for e in passed if e.key() not in checker_keys]
    # A body the pass has no verdict on has no first to compare: its entries need
    # their `no-verdict` row.
    judged = dedupe([e for body in bodies if not body.pass_state.startswith("skip:") for e in body.checker]) or checker
    first_c = judged[0] if judged else None
    first_p = passed[0] if passed else None

    # A left-over entry on a line where its own side has a paired entry needs no row,
    # except the checker's first entry, which always has a pair or a row.
    excused_c = [e for e in left_c if e.line in paired_lines and e is not first_c]
    excused_p = [e for e in left_p if e.line in paired_lines]
    left_c = [e for e in left_c if e not in excused_c]
    left_p = [e for e in left_p if e not in excused_p]
    for entry in excused_c + excused_p:
        report.count("same-line")
        report.notes.append(f"{ident}: same line, both sides reject it: {entry.text()}")
    # The two marks of the pass's half (tests/origins/facts/README.md). Each
    # marked left-over is counted in every run and is a left-over like any
    # other: it needs its row. --excuse-known takes them out, for reading a
    # first report; no gate runs with it, and it leaves an entry that a row
    # names to its row.
    rowed = {row.passed for row in my_rows} | {row.checker for row in my_rows}
    for entry in [e for e in left_p if e.mark.endswith("+")]:
        report.count("marked:n-follow-on")
        if excuse_known and entry.text() not in rowed:
            left_p.remove(entry)
            report.count("excused:n-follow-on")
        report.notes.append(f"{ident}: an N entry that follows from an earlier refusal: {entry.text()}")
    for entry in [e for e in left_c if e.line in unreached and e is not first_c]:
        report.count("marked:unreached")
        if excuse_known and entry.text() not in rowed:
            left_c.remove(entry)
            report.count("excused:unreached")
        report.notes.append(f"{ident}: the checker judged a line no path reaches: {entry.text()}")

    firsts_differ = first_c is not None and first_p is not None and first_c.key() != first_p.key()
    firsts_row = False
    for row in my_rows:
        if row.kind == "precision":
            if left_c:
                row.used = True
                left_c = []
            continue
        if row.kind in ("code", "site") and firsts_differ and row.checker == first_c.text() and row.passed == first_p.text():
            wanted = "site" if first_c.code == first_p.code else "code"
            if row.kind != wanted:
                report.fail(ident, f"ledger line {row.number}: the firsts differ by {wanted}, and the row says {row.kind}")
            row.used = True
            firsts_row = True
            claim(row.checker, left_c, excused_c)
            claim(row.passed, left_p, excused_p)
            continue
        if row.kind == "follow-on" and row.evidence == "mark":
            # The solver's own evidence: the entry is absent from the solve
            # in which a refused put does not enter its class (`:N1+`).
            entry = next((e for e in left_p + excused_p if e.text() == row.passed), None)
            if entry is None or not entry.mark.endswith("+"):
                report.fail(ident, f"ledger line {row.number}: the pass's entry {row.passed} carries no `+` mark, so the mark is no evidence")
                continue
            row.closed = True
        elif row.kind == "design" and row.evidence.startswith("dead-after:"):
            # Two derivations that share no code: the body's `unreached=`
            # and the source text.
            entry = next((e for e in left_c + excused_c if e.text() == row.checker), None)
            if entry is None:
                continue
            if entry.line not in unreached:
                report.fail(ident, f"ledger line {row.number}: {entry.line} is not in the pass's unreached= lines")
                continue
            why = dead_after(row.evidence[len("dead-after:"):], entry.line, source_root)
            if why:
                report.fail(ident, f"ledger line {row.number}: {why}")
                continue
            row.closed = True
        elif row.kind == "follow-on":
            twin = units.get(row.evidence)
            if twin is None:
                report.fail(ident, f"ledger line {row.number}: the follow-on's twin `{row.evidence}` is not a unit of this run")
                continue
            twin_c = [e for body in twin.bodies.values() for e in body.checker]
            twin_p = [e for body in twin.bodies.values() for e in body.passed]
            if (names_entry(row.checker) and twin_c) or (names_entry(row.passed) and twin_p):
                report.fail(ident, f"ledger line {row.number}: the twin `{row.evidence}` is still rejected by that side")
                continue
            row.closed = True
        got_c = claim(row.checker, left_c, excused_c)
        got_p = claim(row.passed, left_p, excused_p)
        if (names_entry(row.checker) or names_entry(row.passed)) and got_c and got_p:
            row.used = True

    for entry in left_c:
        report.fail(ident, f"the checker's {entry.text()} has no pair and no row (precision, pass-bug, site, code or follow-on)")
    for entry in left_p:
        report.fail(ident, f"the pass's {entry.text()}:{entry.mark} has no pair and no row (hole, pass-bug, site, code or follow-on)")
    # (2) The first of each side, which is what a user sees.
    if firsts_differ and not firsts_row and not left_c and not left_p:
        if not any(r.used and r.kind == "precision" for r in my_rows):
            wanted = "site" if first_c.code == first_p.code else "code"
            report.fail(ident, f"the firsts differ, checker {first_c.text()} and pass {first_p.text()}: a `{wanted}` row names both")

    # What the corpus expects of the pass (§8.3, B2).
    verdict = first_p.code if first_p else "accept"
    # The check of an impl member's signature stays: a unit that expects its
    # code has it, whatever bodies it lists beside it, and `signature` counts it.
    if verdict == "accept" and unit.expect in unit.signature and not report.failed(ident):
        return
    # A holder that outlives its place is E0909 of the evaluator, which ends the body before the pass. Where the pass
    # decides, the evaluator goes on and the pass gives the code the unit expects (`raise_outlives_violation`):
    # scripts/origins-unsound.sh checks that, and here there is nothing to compare.
    if verdict == "accept" and unit.expect in OWNED and "E0909" in unit.error_codes and not report.failed(ident):
        report.count("ended-by:E0909")
        return
    if unit.expect not in ("-", "") and verdict != unit.expect and not report.failed(ident):
        if not any(r.used and r.kind in ("precision", "code", "site", "hole", "follow-on", "pass-bug", "facts-wrong", "no-verdict", "missed") for r in my_rows):
            report.fail(ident, f"the pass says {verdict} and the row expects {unit.expect}, with no row for the difference")
    if report.failed(ident):
        return
    if not checker and not passed:
        report.count("agree:accept")
    elif any(r.used for r in my_rows):
        report.count("explained")
    else:
        report.count("agree:reject")


def run(manifest, ledger, gate, allow_no_verdict, partial=False, excuse_known=False, source_root="."):
    report = Report()
    rows, problems = read_ledger(ledger)
    for problem in problems:
        report.failures.append(problem)
    units = {}
    with open(manifest, encoding="utf-8") as handle:
        for raw in handle:
            line = raw.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            cells = line.split("\t")
            if len(cells) != 3:
                report.failures.append(f"manifest: {len(cells)} columns, not 3: {line}")
                continue
            unit = Unit(cells[0], cells[1])
            try:
                with open(cells[2], encoding="utf-8", errors="replace") as log:
                    unit.read(log.read())
            except OSError as error:
                report.failures.append(f"{cells[0]}: its log is not readable: {error}")
                continue
            units[unit.ident] = unit
    for unit in units.values():
        compare_unit(unit, rows, units, report, allow_no_verdict, excuse_known, source_root)
        needed = set()
        for body in unit.bodies.values():
            needed |= body.needs
        for rule in needed:
            report.needs[rule] = report.needs.get(rule, 0) + 1
            if rule not in RULES:
                report.fail(unit.ident, f"needs={rule} names no rule of the solver")
    blocked = FAULT_KINDS if gate == "b2" else B4_KINDS if gate == "b4" else set()
    for row in rows:
        report.count("row:" + row.kind)
        if row.ident not in units:
            if is_tree_run(row.ident):
                report.count("not-run:" + row.ident)
            elif not partial:
                report.failures.append(f"ledger line {row.number}: `{row.ident}` is not a unit of this run")
        elif not row.used:
            report.failures.append(f"ledger line {row.number}: the row explains nothing now (the two sides agree, or its entries are gone)")
        if row.kind in blocked and not row.closed:
            report.failures.append(f"ledger line {row.number}: a `{row.kind}` row is open, and gate {gate} wants none")
        if row.kind in ("hole", "missed") and not row.issue:
            report.failures.append(f"ledger line {row.number}: a hole names its issue")
    return report, len(units)


def print_ablation(report):
    """The rules no unit needs (§8.3: each gets a row of the corpus before B3)."""
    unneeded = []
    for rule in RULES:
        print(f"  ablation {rule}: {report.needs.get(rule, 0)} unit(s)")
        if report.needs.get(rule, 0) == 0:
            unneeded.append(rule)
    print("ablation: every rule is needed by a unit" if not unneeded else "ablation: no unit needs " + ", ".join(unneeded))
    return unneeded


def print_report(report, units, verbose):
    print(f"units: {units}")
    for name in sorted(report.counts):
        print(f"  {name}: {report.counts[name]}")
    if verbose:
        for note in report.notes:
            print(f"  note {note}")
        for ident, expect, keys in report.unjudged:
            print(f"  unjudged {ident} expect={expect}: {' '.join(keys)}")
    for failure in report.failures:
        print(f"  FAIL {failure}")
    print(f"{len(report.failures)} failure(s)")


def self_test():
    """Canned lines through every rule; prints what differs from what is expected."""
    cases = [
        # (id, expect, lines)
        ("agree", "E0911", "[loan-facts] a.yo:1:1#7 instance=- checker=E0911@a.yo:4:8 pass=E0911@a.yo:4:3:C1 needs=H1,C1"),
        ("both-accept", "accept", ""),
        ("run/src", "accept", "[loan-facts] v.yo:1:1#7 instance=- checker=ACCEPT pass=skip:unlowered\n[loan-facts] v.yo:9:1#7 instance=- checker=ACCEPT pass=E0912@v.yo:9:4:N2"),
        ("same-line", "E0923", "[loan-facts] b.yo:1:1#7 instance=- checker=E0923@b.yo:3:5 then=E0911@b.yo:3:9 pass=E0923@b.yo:3:5:N1"),
        ("no-row", "E0911", "[loan-facts] c.yo:1:1#7 instance=- checker=E0911@c.yo:4:8 pass=ACCEPT"),
        ("precision", "E0911", "[loan-facts] d.yo:1:1#7 instance=- checker=E0911@d.yo:4:8 then=E0911@d.yo:6:8 pass=ACCEPT"),
        ("hole", "accept", "[loan-facts] e.yo:1:1#7 instance=- checker=ACCEPT pass=E0911@e.yo:5:1:rule-3"),
        ("site", "E0912", "[loan-facts] f.yo:1:1#7 instance=- checker=E0912@f.yo:3:3 pass=E0912@f.yo:5:1:N2"),
        ("firsts", "E0911", "[loan-facts] g.yo:1:1#7 instance=- checker=E0911@g.yo:9:1 then=E0923@g.yo:3:1 pass=E0923@g.yo:3:1:N1 pass-then=E0911@g.yo:9:1:C1"),
        ("repeat", "E0923", "[loan-facts] h.yo:1:1#7 instance=- checker=E0923@h.yo:3:1 pass=E0923@h.yo:3:1:N1 pass-then=E0923@h.yo:6:1:N1+"),
        ("unreached", "E0911", "[loan-facts] i.yo:1:1#7 instance=- checker=E0911@i.yo:3:1 then=E0911@i.yo:9:1 pass=E0911@i.yo:3:1:C1 unreached=i.yo:9"),
        ("cut", "E0912", "[loan-facts] j.yo:1:1#7 instance=- checker=E0912@j.yo:3:1 pass=- skip=failed:E0909"),
        ("unrouted", "E0911", "error[E0911]: a conflict"),
        ("signature", "E0923", "[loan-facts] signature checker=E0923 at k.yo:2:3"),
        ("signature-and-bodies", "E0923", "[loan-facts] signature checker=E0923 at s.yo:2:3\n[loan-facts] s.yo:9:1#7 instance=- checker=ACCEPT pass=ACCEPT"),
        ("signature-other-code", "E0911", "[loan-facts] signature checker=E0923 at t.yo:2:3\n[loan-facts] t.yo:9:1#7 instance=- checker=ACCEPT pass=ACCEPT"),
        ("executed-body", "E0911", "[loan-facts] x.yo:1:1#7 instance=- checker=E0911@x.yo:4:8 pass=E0911@x.yo:4:3:C1\n[loan-facts] executed checker=E0911 at x.yo:4:8"),
        ("executed-alone", "E0911", "[loan-facts] executed checker=E0911 at y.yo:4:8"),
        ("not-owned", "E0909", "error[E0909]: second class"),
        ("ended", "E0911", "error[E0909]: a holder outlives its place"),
        ("no-verdict", "E0911", "[loan-facts] l.yo:1:1#7 instance=- checker=E0911@l.yo:4:8 pass=skip:facts:unlowered"),
        ("stale", "E0911", "[loan-facts] m.yo:1:1#7 instance=- checker=E0911@m.yo:4:8 pass=E0911@m.yo:4:1:C1"),
        ("follow", "E0911", "[loan-facts] n.yo:1:1#7 instance=- checker=E0911@n.yo:3:1 then=E0911@n.yo:7:1 pass=E0911@n.yo:3:1:C1"),
        ("follow.repaired", "accept", ""),
        ("follow-mark", "E0923", "[loan-facts] p.yo:1:1#7 instance=- checker=E0923@p.yo:3:1 pass=E0923@p.yo:3:1:N1 pass-then=E0923@p.yo:6:1:N1+"),
        ("follow-nomark", "E0923", "[loan-facts] q.yo:1:1#7 instance=- checker=E0923@q.yo:3:1 pass=E0923@q.yo:3:1:N1 pass-then=E0923@q.yo:6:1:N1"),
        ("dead", "E0911", "[loan-facts] dead.yo:1:1#7 instance=- checker=E0911@dead.yo:2:3 then=E0911@dead.yo:5:5 pass=E0911@dead.yo:2:3:C1 unreached=dead.yo:5"),
        ("dead-outside", "E0911", "[loan-facts] dead.yo:1:1#9 instance=- checker=E0911@dead.yo:2:3 then=E0911@dead.yo:8:3 pass=E0911@dead.yo:2:3:C1 unreached=dead.yo:8"),
        ("dead-not-listed", "E0911", "[loan-facts] dead.yo:1:1#11 instance=- checker=E0911@dead.yo:2:3 then=E0911@dead.yo:5:5 pass=E0911@dead.yo:2:3:C1"),
        ("last-line", "E0911", "[loan-facts] o.yo:1:1#7 instance=- checker=E0911@o.yo:4:8 pass=-\n[loan-facts] o.yo:1:1#9 instance=- checker=E0911@o.yo:4:8 pass=E0911@o.yo:4:1:C1"),
        ("generated", "E0923", "[loan-facts] r.yo:1:1#7 instance=- checker=E0923@r.yo:14:11 pass=E0923@auto-generated:14:5:N1"),
        ("generated-checker", "E0911", "[loan-facts] rg.yo:1:1#7 instance=- checker=E0911@auto-generated:14:11 pass=E0911@rg.yo:14:5:C1"),
        # The body itself is generated: the other side's entry names the module.
        ("generated-body", "E0911", "[loan-facts] auto-generated:15:7#7 instance=- checker=E0911@auto-generated:15:7 pass=E0911@rh.yo:15:7:C1"),
        # No count of the lowering in the log: the pass was not reached.
        ("silent", "accept", ""),
        # A body of the program that was not lowered and that the checker accepted has no `[loan-facts]` line.
        ("skipped-own", "accept", "[yir] unlowered yield: body s.yo:1:1#7 at s.yo:2:3"),
        ("skipped-std", "accept", "[yir] unlowered (call): body std/x.yo:1:1#7 at std/x.yo:2:3\n[yir] fault V4: body /w/std/y.yo:1:1#9: what at /w/std/y.yo:2:3\n[yir] unlowered: (call): 1"),
        ("pass-only", "accept", "[loan-pass-only] t.yo:1:1#7 pass=E0911@t.yo:5:1:C1"),
        # A skipped body's own line, as the hook prints it: std's is counted apart, the program's is the unit's.
        ("skipped-lined", "accept", "[loan-facts] std/z.yo:1:1#7 instance=- checker=ACCEPT pass=skip:unlowered\n[loan-pass-only] std/w.yo:1:1#9 pass=skip:refused"),
        # A generic body's trial is judged by its instances; without the evaluator's mark one of them has to have a verdict.
        ("trial", "E0911", "[loan-facts] ta.yo:1:1#7 instance=- checker=E0911@ta.yo:2:3 pass=skip:open skip=abstract\n[loan-facts] ta.yo:1:1#9 instance=i32 checker=E0911@ta.yo:2:3 pass=E0911@ta.yo:2:1:C1"),
        ("trial-unmarked", "E0911", "[loan-facts] tb.yo:1:1#7 instance=- checker=E0911@tb.yo:2:3 pass=skip:open\n[loan-facts] tb.yo:1:1#9 instance=i32 checker=E0911@tb.yo:2:3 pass=E0911@tb.yo:2:1:C1"),
        ("trial-alone", "E0911", "[loan-facts] tc.yo:1:1#7 instance=- checker=E0911@tc.yo:2:3 pass=skip:open skip=abstract"),
        ("open-alone", "E0911", "[loan-facts] td.yo:1:1#7 instance=- checker=E0911@td.yo:2:3 pass=skip:open"),
        ("no-verdict-row", "E0911", "[loan-facts] te.yo:1:1#7 instance=- checker=E0911@te.yo:2:3 pass=skip:open"),
        ("no-verdict-first", "E0923", "[loan-facts] tf.yo:1:1#7 instance=- checker=E0923@tf.yo:2:3 pass=skip:unlowered\n[loan-facts] tf.yo:4:1#9 instance=- checker=E0923@tf.yo:5:3 pass=E0923@tf.yo:5:3:N3"),
        ("skipped-own-lined", "accept", "[loan-facts] u.yo:1:1#7 instance=- checker=ACCEPT pass=skip:unlowered"),
    ]
    ledger = "\n".join([
        "id\tchecker\tpass\tkind\tevidence\tissue",
        "precision\tE0911@d.yo:4\tACCEPT\tprecision\trust/d.rs accepts; ASan clean\t",
        "hole\t-\tE0911@e.yo:5\thole\tASan: heap-use-after-free\t2026-12-24-a-hole",
        "site\tE0912@f.yo:3\tE0912@f.yo:5\tsite\tthe storage's end, not the return\t",
        "firsts\tE0911@g.yo:9\tE0923@g.yo:3\tcode\tthe closure's result is checked after the body\t",
        "cut\tE0912\tskip=failed:E0909\tcut-short\t\t",
        "stale\tE0911@m.yo:4\tACCEPT\tprecision\t\t",
        "follow\tE0911@n.yo:7\t-\tfollow-on\tfollow.repaired\t",
        "follow-mark\t-\tE0923@p.yo:6\tfollow-on\tmark\t",
        "follow-nomark\t-\tE0923@q.yo:6\tfollow-on\tmark\t",
        "dead\tE0911@dead.yo:5\t-\tdesign\tdead-after:dead.yo:4\t",
        "dead-outside\tE0911@dead.yo:8\t-\tdesign\tdead-after:dead.yo:4\t",
        "dead-not-listed\tE0911@dead.yo:5\t-\tdesign\tdead-after:dead.yo:4\t",
        "no-verdict-row\tE0911@te.yo:2\t-\tno-verdict\tan `Impl` that is not known yet\t",
        "no-verdict-first\tE0923@tf.yo:2\t-\tno-verdict\ta cast the lowering refuses\t",
        "run/src\t-\tE0912@v.yo:9\tpass-bug\tthe source is right\t",
        "run/std\t-\tE0912@w.yo:9\tpass-bug\tnot in this manifest\t",
    ]) + "\n"
    expected = {
        "no-row: the checker's E0911@c.yo:4 has no pair and no row (precision, pass-bug, site, code or follow-on)",
        "unrouted: E0911 was raised and no [loan-facts] line names it: a raise site that is not routed",
        "no-verdict: the pass has no verdict (skip:facts:unlowered) on l.yo:1:1",
        "trial-alone: the checker's E0911@tc.yo:2 has no pair and no row (precision, pass-bug, site, code or follow-on)",
        "open-alone: the pass has no verdict (skip:open) on td.yo:1:1",
        "executed-alone: an owned code raised while a function runs at compile time (E0911): it has no ruling yet",
        "signature-other-code: the pass says accept and the row expects E0911, with no row for the difference",
        "silent: nothing shows that the pass ran in this process (no `[yir] lowered:` or `[yir] pass:` count): no line is not an accept",
        "run/src: the pass has no verdict (skip:unlowered) on v.yo:1:1",
        "skipped-own: the pass has no verdict (skip:unlowered) on s.yo:1:1",
        "skipped-own-lined: the pass has no verdict (skip:unlowered) on u.yo:1:1",
        "pass-only: the pass's E0911@t.yo:5:C1 has no pair and no row (hole, pass-bug, site, code or follow-on)",
        "ledger line 7: the row explains nothing now (the two sides agree, or its entries are gone)",
        "follow-nomark: ledger line 10: the pass's entry E0923@q.yo:6 carries no `+` mark, so the mark is no evidence",
        "follow-nomark: the pass's E0923@q.yo:6:N1 has no pair and no row (hole, pass-bug, site, code or follow-on)",
        "ledger line 10: the row explains nothing now (the two sides agree, or its entries are gone)",
        "dead-outside: ledger line 12: the block of dead.yo:4 closes before dead.yo:8",
        "dead-outside: the checker's E0911@dead.yo:8 has no pair and no row (precision, pass-bug, site, code or follow-on)",
        "ledger line 12: the row explains nothing now (the two sides agree, or its entries are gone)",
        "dead-not-listed: ledger line 13: dead.yo:5 is not in the pass's unreached= lines",
        "dead-not-listed: the checker's E0911@dead.yo:5 has no pair and no row (precision, pass-bug, site, code or follow-on)",
        "ledger line 13: the row explains nothing now (the two sides agree, or its entries are gone)",
    }
    # Line 4 returns inside a block that line 6 closes; the `}` of a string
    # and of a comment are not nesting.
    source = "\n".join([
        "f :: (fn() -> unit)({",
        "  a(&mut x);",
        "  if(c, {",
        "    return(println(\"}\")); // }",
        "    b(&mut x);",
        "  });",
        "  d();",
        "  e(&mut x);",
        "});",
    ]) + "\n"
    with tempfile.TemporaryDirectory() as scratch:
        manifest = os.path.join(scratch, "manifest.tsv")
        with open(manifest, "w", encoding="utf-8") as handle:
            for ident, expect, lines in cases:
                log = os.path.join(scratch, ident.replace("/", "_") + ".log")
                with open(log, "w", encoding="utf-8") as out:
                    out.write(lines + "\n" + ("" if ident == "silent" else "[yir] lowered: 1\n[yir] pass: accept: 1\n"))
                handle.write(f"{ident}\t{expect}\t{log}\n")
        ledger_path = os.path.join(scratch, "DISAGREEMENTS.tsv")
        with open(ledger_path, "w", encoding="utf-8") as handle:
            handle.write(ledger)
        with open(os.path.join(scratch, "dead.yo"), "w", encoding="utf-8") as handle:
            handle.write(source)
        report, _units = run(manifest, ledger_path, "none", False, excuse_known=True, source_root=scratch)
        strict, _units = run(manifest, ledger_path, "none", False, source_root=scratch)
        gated, _units = run(manifest, ledger_path, "b2", False, source_root=scratch)
    got = set(report.failures)
    ok = True
    # Without --excuse-known the two marked kinds are left-overs with no row.
    newly = sorted(set(strict.failures) - got)
    if len(newly) != 2 or not any(f.startswith("repeat:") for f in newly) or not any(f.startswith("unreached:") for f in newly):
        print(f"self-test: the strict run adds {newly}")
        ok = False
    if strict.counts.get("marked:n-follow-on") != 2 or strict.counts.get("marked:unreached") != 3 or any(name.startswith("excused:") for name in strict.counts):
        print(f"self-test: the strict run counts {strict.counts}")
        ok = False
    # A `design` row whose `dead-after:` evidence held blocks no gate; one
    # whose evidence failed is an open fault.
    open_design = sorted(f for f in gated.failures if "a `design` row is open" in f)
    if open_design != ["ledger line 12: a `design` row is open, and gate b2 wants none", "ledger line 13: a `design` row is open, and gate b2 wants none"]:
        print(f"self-test: gate b2 says {open_design}")
        ok = False
    for failure in sorted(got - expected):
        print(f"self-test: an unexpected failure: {failure}")
        ok = False
    for failure in sorted(expected - got):
        print(f"self-test: a failure that did not come: {failure}")
        ok = False
    wanted_counts = {
        "agree:accept": 4, "agree:reject": 12, "explained": 9, "trial": 3, "no-verdict:skip:open": 2, "not-run:run/std": 1, "same-line": 1, "marked:n-follow-on": 2,
        "excused:n-follow-on": 1, "marked:unreached": 3, "excused:unreached": 1, "cut-short": 1, "signature": 3, "not-owned": 1, "ended-by:E0909": 1,
        "no-verdict:skip:facts:unlowered": 1, "no-verdict:skip:unlowered": 4, "no-verdict-elsewhere:skip:unlowered": 2,
        "no-verdict-elsewhere:skip:refused": 2, "silent": 1,
    }
    for name, count in wanted_counts.items():
        if report.counts.get(name, 0) != count:
            print(f"self-test: count {name} is {report.counts.get(name, 0)}, not {count}")
            ok = False
    if report.needs != {"H1": 1, "C1": 1}:
        print(f"self-test: the needed rules are {report.needs}")
        ok = False
    print("self-test: ok" if ok else "self-test: FAILED")
    return 0 if ok else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--manifest", help="<id> TAB <expect> TAB <log>, one unit a line")
    parser.add_argument("--ledger", help="tests/origins/facts/DISAGREEMENTS.tsv")
    parser.add_argument("--gate", choices=["none", "b2", "b4"], default="b2", help="which kinds of row may be open")
    parser.add_argument("--allow-no-verdict", action="store_true", help="count the bodies the pass did not judge and do not fail on them")
    parser.add_argument("--verbose", action="store_true", help="print each excused entry")
    parser.add_argument("--partial", action="store_true", help="the manifest is one shard: a row of a unit that is not in it is not judged")
    parser.add_argument("--ablation", action="store_true", help="the logs are of a YO_BORROW_FACTS_ABLATE run: print how many units need each rule")
    parser.add_argument("--require-needed", default="", help="rules, separated by commas, that some unit has to need (with --ablation)")
    parser.add_argument("--excuse-known", action="store_true", help="take an N entry marked `+` and a checker entry on an unreached line out of the left-overs (for reading a first report; no gate)")
    parser.add_argument("--source-root", default=".", help="where a line's `<module>` is read from, for `dead-after:` evidence (default: the working directory)")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.manifest:
        parser.error("--manifest is required")
    report, units = run(args.manifest, args.ledger, args.gate, args.allow_no_verdict, args.partial, args.excuse_known, args.source_root)
    print_report(report, units, args.verbose)
    missing = []
    if args.ablation:
        unneeded = print_ablation(report)
        missing = [rule for rule in args.require_needed.split(",") if rule and rule in unneeded]
        for rule in missing:
            print(f"  FAIL ablation: no unit needs {rule}")
    return 1 if report.failures or missing else 0


if __name__ == "__main__":
    sys.exit(main())
