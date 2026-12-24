#!/usr/bin/env python3
"""Compare the checker's rejections with the loans pass's, unit by unit.

plans/backlog/LOAN_FACTS_PASS.md §8.1 (the ruling of 2026-12-24). Under
YO_BORROW_FACTS a body that either side rejects prints one line:

  [loan-facts] <key> instance=<i|-> checker=<code>@<token>|ACCEPT then=<code>@<token> ...
      pass=ACCEPT | pass=<code>@<token>:<rule> pass-then=... | pass=skip:<why> | pass=-
      [unreached=<module>:<row>;...] [needs=<rule>,...] [skip=failed:<code>|abstract]

and two lines stand outside every body: `[loan-facts] signature checker=<code>
at <token>` and `[loan-facts] executed checker=<code> at <token>`.

A unit is a program of a corpus (every body of one `yo check`) or one body of
a larger run. The manifest names the units:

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
KINDS = {
    "hole", "precision", "pass-bug", "facts-wrong", "design", "code", "site",
    "follow-on", "cut-short",
}
# A row of these kinds is a fault somebody has to fix: no gate passes with one.
FAULT_KINDS = {"pass-bug", "facts-wrong", "design"}
# B4 also wants these gone (§8.3).
B4_KINDS = FAULT_KINDS | {"hole", "code", "site", "cut-short"}
ERROR_CODE = re.compile(r"error\[(E\d{4})\]")
# The solver's rules, in the order of LOAN_FACTS_PASS §5 (src/evaluator/loans/solve.yo).
RULES = [
    "classes", "H1", "H2", "H3", "H4", "old-save", "C1", "C2", "N1", "N2", "N3", "N4",
    "rule-3", "rule-4", "G6", "C16", "lazy",
]


def line_of(position):
    """`<module>:<row>` of `<module>:<row>:<column>`."""
    return position.rsplit(":", 1)[0]


class Entry:
    def __init__(self, code, line, mark=""):
        self.code = code
        self.line = line
        self.mark = mark  # the pass's rule, with `+` for a repeated N1

    def key(self):
        return (self.code, self.line)

    def text(self):
        return f"{self.code}@{self.line}"


def parse_entry(text, has_rule):
    code, _, position = text.partition("@")
    mark = ""
    if has_rule:
        position, _, mark = position.rpartition(":")
    return Entry(code, line_of(position), mark)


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
                body.checker.append(parse_entry(value, False))
        elif name in ("pass", "pass-then"):
            if value == "ACCEPT":
                body.pass_state = "accept"
            elif value == "-" or value.startswith("skip:"):
                body.pass_state = value
            else:
                body.pass_state = "reject"
                body.passed.append(parse_entry(value, True))
        elif name == "unreached":
            body.unreached = set(value.split(";"))
        elif name == "needs":
            body.needs = set(value.split(","))
        elif name == "skip":
            body.skip = value
        else:
            return ("bad", line)
    return ("body", body)


class Unit:
    def __init__(self, ident, expect):
        self.ident = ident
        self.expect = expect
        self.bodies = {}  # (key, instance) -> Body: the last line of a body stands
        self.signature = []
        self.executed = []
        self.bad = []
        self.error_codes = []

    def read(self, text):
        for line in text.splitlines():
            for code in ERROR_CODE.findall(line):
                self.error_codes.append(code)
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
        self.counts = {"marked:n1-repeat": 0, "marked:unreached": 0}
        self.notes = []
        self.needs = {}  # rule -> units whose entries change without it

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


def compare_unit(unit, rows, units, report, allow_no_verdict, excuse_known=False):
    ident = unit.ident
    for line in unit.bad:
        report.fail(ident, f"a [loan-facts] line that does not parse: {line}")
    for code in unit.executed:
        report.fail(ident, f"an owned code raised while a function runs at compile time ({code}): it has no ruling yet")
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

    # A body the pass gave no verdict on.
    unjudged = [body for body in unit.bodies.values() if body.pass_state == "-" or body.pass_state.startswith("skip:")]
    if unjudged:
        for body in unjudged:
            report.count("no-verdict:" + (body.pass_state if body.pass_state != "-" else "not-reached"))
        if not allow_no_verdict:
            report.fail(ident, f"the pass has no verdict ({unjudged[0].pass_state}) on {unjudged[0].key}")
        return

    checker = dedupe([e for body in unit.bodies.values() for e in body.checker])
    passed = dedupe([e for body in unit.bodies.values() for e in body.passed])
    unreached = set()
    for body in unit.bodies.values():
        unreached |= body.unreached

    # (1) Entry by entry.
    checker_keys = {e.key() for e in checker}
    passed_keys = {e.key() for e in passed}
    paired_lines = {e.line for e in checker if e.key() in passed_keys}
    left_c = [e for e in checker if e.key() not in passed_keys]
    left_p = [e for e in passed if e.key() not in checker_keys]
    first_c = checker[0] if checker else None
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
    # first report; no gate runs with it.
    for entry in [e for e in left_p if e.mark.endswith("+")]:
        report.count("marked:n1-repeat")
        if excuse_known:
            left_p.remove(entry)
            report.count("excused:n1-repeat")
        report.notes.append(f"{ident}: a repeated N1: {entry.text()}")
    for entry in [e for e in left_c if e.line in unreached and e is not first_c]:
        report.count("marked:unreached")
        if excuse_known:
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
        if row.kind == "follow-on":
            twin = units.get(row.evidence)
            if twin is None:
                report.fail(ident, f"ledger line {row.number}: the follow-on's twin `{row.evidence}` is not a unit of this run")
                continue
            twin_c = [e for body in twin.bodies.values() for e in body.checker]
            twin_p = [e for body in twin.bodies.values() for e in body.passed]
            if (names_entry(row.checker) and twin_c) or (names_entry(row.passed) and twin_p):
                report.fail(ident, f"ledger line {row.number}: the twin `{row.evidence}` is still rejected by that side")
                continue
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
    if unit.expect not in ("-", "") and verdict != unit.expect and not report.failed(ident):
        if not any(r.used and r.kind in ("precision", "code", "site", "hole", "follow-on") for r in my_rows):
            report.fail(ident, f"the pass says {verdict} and the row expects {unit.expect}, with no row for the difference")
    if report.failed(ident):
        return
    if not checker and not passed:
        report.count("agree:accept")
    elif any(r.used for r in my_rows):
        report.count("explained")
    else:
        report.count("agree:reject")


def run(manifest, ledger, gate, allow_no_verdict, partial=False, excuse_known=False):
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
        compare_unit(unit, rows, units, report, allow_no_verdict, excuse_known)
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
            if not partial:
                report.failures.append(f"ledger line {row.number}: `{row.ident}` is not a unit of this run")
        elif not row.used:
            report.failures.append(f"ledger line {row.number}: the row explains nothing now (the two sides agree, or its entries are gone)")
        if row.kind in blocked:
            report.failures.append(f"ledger line {row.number}: a `{row.kind}` row is open, and gate {gate} wants none")
        if row.kind == "hole" and not row.issue:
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
    for failure in report.failures:
        print(f"  FAIL {failure}")
    print(f"{len(report.failures)} failure(s)")


def self_test():
    """Canned lines through every rule; prints what differs from what is expected."""
    cases = [
        # (id, expect, lines)
        ("agree", "E0911", "[loan-facts] a.yo:1:1#7 instance=- checker=E0911@a.yo:4:8 pass=E0911@a.yo:4:3:C1 needs=H1,C1"),
        ("both-accept", "accept", ""),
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
        ("not-owned", "E0909", "error[E0909]: second class"),
        ("no-verdict", "E0911", "[loan-facts] l.yo:1:1#7 instance=- checker=E0911@l.yo:4:8 pass=skip:facts:unlowered"),
        ("stale", "E0911", "[loan-facts] m.yo:1:1#7 instance=- checker=E0911@m.yo:4:8 pass=E0911@m.yo:4:1:C1"),
        ("follow", "E0911", "[loan-facts] n.yo:1:1#7 instance=- checker=E0911@n.yo:3:1 then=E0911@n.yo:7:1 pass=E0911@n.yo:3:1:C1"),
        ("follow.repaired", "accept", ""),
        ("last-line", "E0911", "[loan-facts] o.yo:1:1#7 instance=- checker=E0911@o.yo:4:8 pass=-\n[loan-facts] o.yo:1:1#9 instance=- checker=E0911@o.yo:4:8 pass=E0911@o.yo:4:1:C1"),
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
    ]) + "\n"
    expected = {
        "no-row: the checker's E0911@c.yo:4 has no pair and no row (precision, pass-bug, site, code or follow-on)",
        "unrouted: E0911 was raised and no [loan-facts] line names it: a raise site that is not routed",
        "no-verdict: the pass has no verdict (skip:facts:unlowered) on l.yo:1:1",
        "ledger line 7: the row explains nothing now (the two sides agree, or its entries are gone)",
    }
    with tempfile.TemporaryDirectory() as scratch:
        manifest = os.path.join(scratch, "manifest.tsv")
        with open(manifest, "w", encoding="utf-8") as handle:
            for ident, expect, lines in cases:
                log = os.path.join(scratch, ident + ".log")
                with open(log, "w", encoding="utf-8") as out:
                    out.write(lines + "\n")
                handle.write(f"{ident}\t{expect}\t{log}\n")
        ledger_path = os.path.join(scratch, "DISAGREEMENTS.tsv")
        with open(ledger_path, "w", encoding="utf-8") as handle:
            handle.write(ledger)
        report, _units = run(manifest, ledger_path, "none", False, excuse_known=True)
        strict, _units = run(manifest, ledger_path, "none", False)
    got = set(report.failures)
    ok = True
    # Without --excuse-known the two marked kinds are left-overs with no row.
    newly = sorted(set(strict.failures) - got)
    if len(newly) != 2 or not any(f.startswith("repeat:") for f in newly) or not any(f.startswith("unreached:") for f in newly):
        print(f"self-test: the strict run adds {newly}")
        ok = False
    if strict.counts.get("marked:n1-repeat") != 1 or strict.counts.get("marked:unreached") != 1 or any(name.startswith("excused:") for name in strict.counts):
        print(f"self-test: the strict run counts {strict.counts}")
        ok = False
    for failure in sorted(got - expected):
        print(f"self-test: an unexpected failure: {failure}")
        ok = False
    for failure in sorted(expected - got):
        print(f"self-test: a failure that did not come: {failure}")
        ok = False
    wanted_counts = {
        "agree:accept": 2, "agree:reject": 6, "explained": 5, "same-line": 1, "marked:n1-repeat": 1,
        "excused:n1-repeat": 1, "marked:unreached": 1, "excused:unreached": 1, "cut-short": 1, "signature": 1, "not-owned": 1,
        "no-verdict:skip:facts:unlowered": 1,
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
    parser.add_argument("--excuse-known", action="store_true", help="take a repeated N1 and a checker entry on an unreached line out of the left-overs (for reading a first report; no gate)")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.manifest:
        parser.error("--manifest is required")
    report, units = run(args.manifest, args.ledger, args.gate, args.allow_no_verdict, args.partial, args.excuse_known)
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
