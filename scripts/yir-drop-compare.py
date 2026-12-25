#!/usr/bin/env python3
"""Compare the C emitter's drop trace with the lowered body's drops.

plans/backlog/LOAN_FACTS_PASS.md §8.2, CK1's third item
(plans/backlog/LOWERED_IR.md §14.4). One compile under YO_DROP_TRACE and
YO_YIR prints, for each body, what the emitter does (`[drop-trace]`,
src/codegen/utils/drop-trace.yo) and what the lowered body says
(`[yir-drops]`, src/evaluator/loans/report.yo). Both name a body by
`<module>:<row>:<column>#<root node>`, and the node is the same number in one
process, so the two are joined line by line of one log.

What is compared, for each emission of a body (a body fused into an await
site is emitted again there):

- drops. A drop is a target (a variable's name and where it is declared, or
  a temporary and where it was made) at a node (where the drop stands: the
  block, the exit, the statement). Every emitted drop has a `drop` statement
  with the same target at the same node and the reverse. One target dropped
  the same number of times at other nodes is one `site` difference. Two shapes
  are not differences and are counted. The emitter writes the drops of a
  node after it, so at a call that never returns they are C that never
  runs, where the body ends in `diverge` and has none; the same holds for
  the drops at the end of a body no path of which returns. And for a
  `consume(x)` the emitter names the argument where the body names the call.
- order. Where several drops stand at one node, they stand in one order.
- temporaries. Every `temp-end how=drop` of the trace (a temporary that ends
  right after its drop) has a `storage_dead` of a local without a name at the
  same node. A `temp-end how=scope` (a temporary that was moved out or has
  nothing to drop, ending with its C block) is paired the same way, and one
  with no `storage_dead` is counted and is not a difference: a body that
  writes such a value straight into its place has no temporary for it, and
  rule V6 holds every temporary the body does have to its `storage_dead`.
  The reverse is not asked: the body makes a temporary of every operand, and
  the emitter of the ones it needs.
- slots. At each suspension every local the body finds live across it has a
  frame slot, and the temporaries live across it are no more than the
  temporaries and operands the frame holds. With `--slots both` a slot of a
  local that is not live across is reported too.

A difference is one line of text. It is closed by a row of
tests/origins/facts/DROPS.tsv with the same unit, body and text:

  id TAB body TAB difference TAB kind TAB issue
  kind: codegen-bug (an issue is filed) | facts-wrong (the builder is fixed)
        | order (the same set in another order, with no access between)

`body` is the body's position, and ` [<instance>]` after it for an instance.
A difference with no row fails, and so does a row that closes nothing.
`--gate ck1` also fails on a `facts-wrong` row: CK1 wants none open.

  python3 -I scripts/yir-drop-compare.py --manifest m.tsv --ledger tests/origins/facts/DROPS.tsv
  python3 -I scripts/yir-drop-compare.py --self-test

The manifest is `<id> TAB <log>` a line.
"""

import argparse
import collections
import os
import re
import sys
import tempfile

KINDS = {"codegen-bug", "facts-wrong", "order"}
TRACE = re.compile(r"^\[drop-trace\] (\S+#\d+|-) (body|drop|temp-end|slots) (.*)$")
YIR = re.compile(r"^\[yir-drops\] (\S+#\d+) (body|drop|storage-dead|slots|diverge|never) (.*)$")
T_BODY = re.compile(r"^fn=(\S+) c=(\S+) in=(.*)$")
T_DROP = re.compile(r"^id=(\S+) why=(\S+) target=(\S+) node=(\S+) c=(.*)$")
T_END = re.compile(r"^how=(\S+) target=(\S+) node=(\S+)$")
T_SLOTS = re.compile(r"^state=(\S+) why=(\S+) node=(\S+) locals=(\S*) operands=(\S*)$")
Y_BODY = re.compile(r"^instance=(.*)$")
Y_DROP = re.compile(r"^why=(\S+) target=(\S+) kind=(\S+) node=(\S+) place=(.*)$")
Y_DEAD = re.compile(r"^why=(\S+) target=(\S+) kind=(\S+) node=(\S+)$")
Y_SLOTS = re.compile(r"^why=(\S+) node=(\S+) locals=(\S+) temps=(\S+)$")
Y_NODE = re.compile(r"^node=(\S+)$")
# A local the compiler made, as the emitter names it: a temporary, the
# `__yo_discard_<n>` of a `_ := e` or the `__yo_pin_<n>` of a pinned borrow.
# The body has these three without a name, so they are paired by where they
# are declared.
TEMP_NAME = re.compile(r"(_temp_\d+|^__yo_(discard|pin)_\d+)$")


def site_of(text):
    """The site of `<name or id>@<site>`."""
    return text.rsplit("@", 1)[1] if "@" in text else "-"


class Target:
    """What is dropped: a named variable or a temporary, and where it is declared."""

    def __init__(self, text, nameless=False):
        name, _, site = text.rpartition("@")
        self.temp = nameless or name == "-" or bool(TEMP_NAME.search(name))
        self.name = "temp" if self.temp else name
        self.site = site or "-"

    def exact(self):
        return (self.name, self.site)

    def text(self):
        return f"{self.name}@{self.site}"


def split_list(cell):
    return [x for x in cell.split(",") if x and x != "-"]


class Emission:
    """One emission of a body: the trace's lines from a `body` line on."""

    def __init__(self, fn, into):
        self.fn = fn
        self.into = into
        self.drops = []  # (Target, node site, why)
        self.ends = []  # (Target, node site, how)
        self.slots = []  # (why, node site, [Target], operands)


class Lowered:
    """What the lowered body says: the lines after its last `body` line."""

    def __init__(self, instance):
        self.instance = instance
        self.drops = []  # (Target, node site, why)
        self.dead = []  # (Target, node site, why)
        self.slots = []  # (why, node site, [Target], number of temporaries)
        self.diverges = set()  # the node sites of its `diverge` statements
        self.never = None  # the site of its body when no path of it returns


class Unit:
    def __init__(self, uid, log):
        self.id = uid
        self.emissions = collections.OrderedDict()  # key -> [Emission]
        self.lowered = {}  # key -> Lowered
        self.outside = 0  # trace lines no body claims
        self.malformed = []
        try:
            with open(log, errors="replace") as f:
                lines = f.read().split("\n")
        except OSError as e:
            self.malformed.append(f"cannot read {log}: {e}")
            lines = []
        for line in lines:
            m = TRACE.match(line)
            if m:
                self.trace_line(m.group(1), m.group(2), m.group(3), line)
                continue
            m = YIR.match(line)
            if m:
                self.yir_line(m.group(1), m.group(2), m.group(3), line)
            elif line.startswith("[drop-trace] ") or line.startswith("[yir-drops] "):
                self.malformed.append(line)

    def trace_line(self, key, kind, rest, line):
        if kind == "body":
            m = T_BODY.match(rest)
            if not m:
                self.malformed.append(line)
                return
            self.emissions.setdefault(key, []).append(Emission(m.group(1), m.group(3)))
            return
        if key not in self.emissions:
            self.outside += 1
            return
        e = self.emissions[key][-1]
        if kind == "drop":
            m = T_DROP.match(rest)
            if m:
                e.drops.append((Target(m.group(3)), site_of(m.group(4)), m.group(2)))
        elif kind == "temp-end":
            m = T_END.match(rest)
            if m:
                e.ends.append((Target(m.group(2), nameless=True), site_of(m.group(3)), m.group(1)))
        else:
            m = T_SLOTS.match(rest)
            if m:
                e.slots.append((m.group(2), site_of(m.group(3)), [Target(x) for x in split_list(m.group(4))], len(split_list(m.group(5)))))
        if not m:
            self.malformed.append(line)

    def yir_line(self, key, kind, rest, line):
        if kind == "body":
            m = Y_BODY.match(rest)
            if not m:
                self.malformed.append(line)
                return
            # A body lowered again under its key replaces what it said.
            self.lowered[key] = Lowered(m.group(1))
            return
        low = self.lowered.get(key)
        if low is None:
            self.malformed.append(line)
            return
        if kind == "drop":
            m = Y_DROP.match(rest)
            if m:
                low.drops.append((Target(m.group(2)), site_of(m.group(4)), m.group(1)))
        elif kind == "storage-dead":
            m = Y_DEAD.match(rest)
            if m:
                low.dead.append((Target(m.group(2)), site_of(m.group(4)), m.group(1)))
        elif kind == "diverge":
            m = Y_NODE.match(rest)
            if m:
                low.diverges.add(site_of(m.group(1)))
        elif kind == "never":
            m = Y_NODE.match(rest)
            if m:
                low.never = site_of(m.group(1))
        else:
            m = Y_SLOTS.match(rest)
            if m:
                low.slots.append((m.group(1), site_of(m.group(2)), [Target(x) for x in split_list(m.group(3))], len(split_list(m.group(4)))))
        if not m:
            self.malformed.append(line)


def same_target(a, b):
    """Whether two targets may be one: equal, or equal by name where one side has no site."""
    if a.temp != b.temp:
        return False
    if a.exact() == b.exact():
        return True
    return a.name == b.name and "-" in (a.site, b.site)


def pair(left, right, same):
    """Pair each item of `left` with one of `right` that `same` accepts.

    Returns (pairs, left over of `left`, left over of `right`), in order.
    """
    taken = [False] * len(right)
    pairs = []
    rest = []
    for a in left:
        for j, b in enumerate(right):
            if not taken[j] and same(a, b):
                taken[j] = True
                pairs.append((a, b))
                break
        else:
            rest.append(a)
    return pairs, rest, [b for j, b in enumerate(right) if not taken[j]]


def compare_drops(emitted, stated, diverges=frozenset(), never=None):
    """The differences, and how many emitted drops stand where nothing runs."""
    out = []
    unreached = 0
    # First the exact pairs, so that a target with no site does not take
    # another's statement.
    pairs, e_rest, s_rest = pair(emitted, stated, lambda a, b: a[0].exact() == b[0].exact() and a[1] == b[1])
    more, e_rest, s_rest = pair(e_rest, s_rest, lambda a, b: same_target(a[0], b[0]) and a[1] == b[1])
    pairs += more
    # The same target at another node: one difference that names both nodes.
    moved, e_rest, s_rest = pair(e_rest, s_rest, lambda a, b: same_target(a[0], b[0]))
    for a, b in moved:
        # `consume(x)`: the emitter names the argument, the body the call.
        if a[2] == "explicit" and b[2] == "consume":
            continue
        out.append(f"drop {b[0].text()}: emitted at {a[1]} ({a[2]}), the statement is at {b[1]} ({b[2]})")
    for a in e_rest:
        # After a call that never returns, or at the end of a body no path
        # of which returns: C that never runs.
        if a[1] in diverges or (never is not None and a[1] == never and a[2] == "scope"):
            unreached += 1
            continue
        out.append(f"drop {a[0].text()} at {a[1]}: emitted ({a[2]}), no statement")
    for b in s_rest:
        out.append(f"drop {b[0].text()} at {b[1]}: a statement ({b[2]}), not emitted")
    # Order, among the pairs, node by node.
    paired_e = {id(a) for a, _ in pairs}
    paired_s = {id(b) for _, b in pairs}
    by_node_e = collections.OrderedDict()
    by_node_s = collections.OrderedDict()
    for a in emitted:
        if id(a) in paired_e:
            by_node_e.setdefault(a[1], []).append(a[0])
    for b in stated:
        if id(b) in paired_s:
            by_node_s.setdefault(b[1], []).append(b[0])
    for node, es in by_node_e.items():
        ss = by_node_s.get(node, [])
        if len(es) > 1 and any(not same_target(x, y) for x, y in zip(es, ss)):
            out.append(f"order at {node}: emitted {', '.join(t.text() for t in es)}; the statements {', '.join(t.text() for t in ss)}")
    return out, unreached


def compare_ends(ends, dead):
    nameless = [d for d in dead if d[0].temp]
    _, rest, nameless = pair(ends, nameless, lambda a, b: a[0].site == b[0].site and a[1] == b[1])
    _, rest, nameless = pair(rest, nameless, lambda a, b: a[1] == b[1])
    count = collections.Counter(a[1] for a in rest if a[2] != "scope")
    direct = sum(1 for a in rest if a[2] == "scope")
    return [f"temp-end at {node}: {n} emitted with no storage_dead of a temporary there" for node, n in count.items()], direct


def compare_slots(emitted, stated, both):
    out = []
    seen = collections.Counter()
    by_site = collections.defaultdict(list)
    for s in stated:
        by_site[(s[0], s[1])].append(s)
    used = set()
    for why, node, slots, operands in emitted:
        here = by_site.get((why, node))
        if not here:
            out.append(f"slots {why} at {node}: a suspension is emitted, no suspend statement")
            continue
        # The k-th suspension emitted for a node against the k-th statement
        # there; an emitter that splits one into several states meets the
        # last again.
        k = min(seen[(why, node)], len(here) - 1)
        seen[(why, node)] += 1
        used.add((why, node, k))
        _, _, live, temps = here[k]
        named = [t for t in slots if not t.temp]
        held = len(slots) - len(named) + operands
        _, missing, extra = pair(live, named, same_target)
        for t in missing:
            out.append(f"slots {why} at {node}: {t.text()} is live across, no slot")
        if temps > held:
            out.append(f"slots {why} at {node}: {temps} temporaries are live across, the frame holds {held}")
        if both:
            for t in extra:
                out.append(f"slots {why} at {node}: {t.text()} has a slot, not live across")
    if both:
        for (why, node), here in by_site.items():
            for k in range(len(here)):
                if (why, node, k) not in used:
                    out.append(f"slots {why} at {node}: a suspend statement, no suspension emitted")
    return out


class Row:
    def __init__(self, cells, where):
        self.id, self.body, self.difference, self.kind, self.issue = cells
        self.where = where
        self.used = False


def read_ledger(path, errors):
    rows = []
    if not path or not os.path.exists(path):
        return rows
    with open(path) as f:
        for n, line in enumerate(f, 1):
            line = line.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            cells = line.split("\t")
            if cells[0] == "id":
                continue
            where = f"{path}:{n}"
            if len(cells) != 5:
                errors.append(f"{where}: {len(cells)} columns, want 5 (id, body, difference, kind, issue)")
                continue
            if cells[3] not in KINDS:
                errors.append(f"{where}: kind `{cells[3]}` is none of {', '.join(sorted(KINDS))}")
                continue
            if "#" in cells[1].split(" ")[0]:
                errors.append(f"{where}: a row names a body by position and instance, not by `#<node>`")
                continue
            if cells[3] == "codegen-bug" and cells[4] in ("", "-"):
                errors.append(f"{where}: a `codegen-bug` row names its issue")
                continue
            rows.append(Row(cells, where))
    return rows


class Report:
    def __init__(self):
        self.units = 0
        self.bodies = 0
        self.agree = 0
        self.closed = collections.Counter()  # kind -> differences a row closes
        self.unlowered = []  # (unit, body)
        self.direct = 0  # `temp-end how=scope` with no temporary in the body
        self.unreached = 0  # drops emitted where nothing runs
        self.outside = 0
        self.failures = []
        self.notes = []


def body_name(key, instance):
    position = key.rsplit("#", 1)[0]
    return position if instance in ("", "-") else f"{position} [{instance}]"


def compare_unit(unit, rows, report, both, allow_unlowered):
    report.units += 1
    report.outside += unit.outside
    for line in unit.malformed[:5]:
        report.failures.append(f"{unit.id}: a line this tool cannot read: {line[:200]}")
    if not unit.emissions and not unit.malformed:
        report.failures.append(f"{unit.id}: no `[drop-trace]` body line: the knob reached no emitter, or nothing was emitted")
        return
    mine = collections.defaultdict(list)
    for r in rows:
        if r.id == unit.id:
            mine[(r.body, r.difference)].append(r)
    for key, emissions in unit.emissions.items():
        low = unit.lowered.get(key)
        if low is None:
            report.unlowered.append((unit.id, key.rsplit("#", 1)[0]))
            continue
        name = body_name(key, low.instance)
        report.bodies += 1
        found = []
        direct = 0
        unreached = 0
        for e in emissions:
            ends, here = compare_ends(e.ends, low.dead)
            direct = max(direct, here)
            drops, dead_code = compare_drops(e.drops, low.drops, low.diverges, low.never)
            unreached = max(unreached, dead_code)
            for d in drops + ends + compare_slots(e.slots, low.slots, both):
                if d not in found:
                    found.append(d)
        report.direct += direct
        report.unreached += unreached
        if not found:
            report.agree += 1
        for d in found:
            closing = mine.get((name, d))
            if closing:
                for r in closing:
                    r.used = True
                report.closed[closing[0].kind] += 1
            else:
                report.failures.append(f"{unit.id}: {name}: {d}")
    if report.unlowered and not allow_unlowered:
        pass  # reported once, in `run`


def run(manifest, ledger, gate="none", both=False, allow_unlowered=False, partial=False):
    report = Report()
    rows = read_ledger(ledger, report.failures)
    ids = set()
    with open(manifest) as f:
        for line in f:
            line = line.rstrip("\n")
            if not line:
                continue
            uid, log = line.split("\t")[:2]
            ids.add(uid)
            compare_unit(Unit(uid, log), rows, report, both, allow_unlowered)
    if report.unlowered and not allow_unlowered:
        first = ", ".join(f"{u}: {b}" for u, b in report.unlowered[:10])
        report.failures.append(f"{len(report.unlowered)} emitted bodies were not lowered, so nothing was compared for them ({first}{' …' if len(report.unlowered) > 10 else ''})")
    for r in rows:
        if r.used:
            if gate == "ck1" and r.kind == "facts-wrong":
                report.failures.append(f"{r.where}: a `facts-wrong` row is open ({r.id}: {r.body}): CK1 wants none")
        elif not partial or r.id in ids:
            report.failures.append(f"{r.where}: the row closes nothing any more ({r.id}: {r.body}: {r.difference})")
    return report


def print_report(report):
    print(f"drop comparison: {report.units} units, {report.bodies} bodies compared, {report.agree} agree")
    for kind in sorted(report.closed):
        print(f"  closed by a `{kind}` row: {report.closed[kind]}")
    if report.unlowered:
        print(f"  emitted and not lowered: {len(report.unlowered)}")
    if report.direct:
        print(f"  temporaries the emitter ends with their block and the body does not have: {report.direct}")
    if report.unreached:
        print(f"  drops the emitter writes where nothing runs (after a call that never returns): {report.unreached}")
    if report.outside:
        print(f"  trace lines outside every body: {report.outside}")
    for f in report.failures:
        print(f"  FAIL {f}")
    print("drop comparison: " + ("ok" if not report.failures else f"{len(report.failures)} failures"))


def self_test():
    k = "t.yo:1:1#7"
    agree = [
        f"[yir-drops] {k} body instance=-",
        f"[yir-drops] {k} slots why=await node=12@t.yo:3:3 locals=x@t.yo:2:3 temps=temp@t.yo:3:9",
        f"[yir-drops] {k} drop why=scope target=x@t.yo:2:3 kind=named node=-@t.yo:5:1 place=_1",
        f"[yir-drops] {k} drop why=scope target=y@t.yo:2:9 kind=named node=-@t.yo:5:1 place=_2",
        f"[yir-drops] {k} storage-dead why=drop-scope target=-@t.yo:3:12 kind=temp node=-@t.yo:5:1",
        f"[yir-drops] {k} storage-dead why=drop-scope target=x@t.yo:2:3 kind=named node=-@t.yo:5:1",
        f"[drop-trace] {k} body fn=yo_id_1 c=f in=-",
        f"[drop-trace] {k} slots state=1 why=await node=40@t.yo:3:3 locals=x@t.yo:2:3,io@- operands=41",
        f"[drop-trace] {k} drop id=90 why=scope target=x@t.yo:2:3 node=30@t.yo:5:1 c=x",
        f"[drop-trace] {k} drop id=91 why=scope target=y@- node=30@t.yo:5:1 c=y",
        f"[drop-trace] {k} temp-end how=scope target=_file____User_temp_12@- node=30@t.yo:5:1",
    ]

    def swap(lines, old, new):
        assert any(old in line for line in lines), old
        return [line.replace(old, new) for line in lines]

    def without(lines, part):
        assert any(part in line for line in lines), part
        return [line for line in lines if part not in line]

    cases = {
        "agree": agree,
        "no-statement": without(agree, "drop why=scope target=y@"),
        "not-emitted": without(agree, "drop id=91"),
        "site": swap(agree, "target=x@t.yo:2:3 node=30@t.yo:5:1", "target=x@t.yo:2:3 node=31@t.yo:4:1"),
        "order": [agree[0], agree[1], agree[3], agree[2]] + agree[4:],
        "temp-end": swap(without(agree, "storage-dead why=drop-scope target=-@"), "temp-end how=scope", "temp-end how=drop"),
        "temp-direct": without(agree, "storage-dead why=drop-scope target=-@"),
        "no-slot": swap(agree, "locals=x@t.yo:2:3,io@-", "locals=io@-"),
        "temps": swap(agree, "operands=41", "operands="),
        "rowed": without(agree, "drop id=91"),
        # A drop of `y` the emitter writes after a call that never returns, and
        # one at the end of a body that never returns: C that never runs.
        "after-never": without(agree, "drop why=scope target=y@") + [f"[yir-drops] {k} diverge node=77@t.yo:5:1"],
        "never-returns": without(agree, "drop why=scope target=y@") + [f"[yir-drops] {k} never node=-@t.yo:5:1"],
        "never-elsewhere": without(agree, "drop why=scope target=y@") + [f"[yir-drops] {k} never node=-@t.yo:1:1", f"[yir-drops] {k} diverge node=78@t.yo:4:1"],
        # `consume(x)`: the argument's node in the trace, the call's in the body.
        "consumed": swap(swap(agree, "drop id=90 why=scope target=x@t.yo:2:3 node=30@t.yo:5:1", "drop id=90 why=explicit target=x@t.yo:2:3 node=31@t.yo:4:9"), "drop why=scope target=x@t.yo:2:3 kind=named node=-@t.yo:5:1", "drop why=consume target=x@t.yo:2:3 kind=named node=-@t.yo:4:1"),
        # `_ := e`: the emitter's minted name, the body's nameless local.
        "minted": agree
        + [
            f"[yir-drops] {k} drop why=scope target=-@t.yo:4:3 kind=hidden node=-@t.yo:5:1 place=_3",
            f"[drop-trace] {k} drop id=92 why=scope target=__yo_discard_6747620481@t.yo:4:3 node=30@t.yo:5:1 c=__yo_discard_6747620481",
        ],
        "unlowered": [line for line in agree if line.startswith("[drop-trace]")],
        "silent": ["nothing"],
    }
    want = {
        "agree": [],
        "no-statement": ["no-statement: t.yo:1:1: drop y@- at t.yo:5:1: emitted (scope), no statement"],
        "not-emitted": ["not-emitted: t.yo:1:1: drop y@t.yo:2:9 at t.yo:5:1: a statement (scope), not emitted"],
        "site": ["site: t.yo:1:1: drop x@t.yo:2:3: emitted at t.yo:4:1 (scope), the statement is at t.yo:5:1 (scope)"],
        "order": ["order: t.yo:1:1: order at t.yo:5:1: emitted x@t.yo:2:3, y@-; the statements y@t.yo:2:9, x@t.yo:2:3"],
        "temp-end": ["temp-end: t.yo:1:1: temp-end at t.yo:5:1: 1 emitted with no storage_dead of a temporary there"],
        "temp-direct": [],
        "no-slot": ["no-slot: t.yo:1:1: slots await at t.yo:3:3: x@t.yo:2:3 is live across, no slot"],
        "temps": ["temps: t.yo:1:1: slots await at t.yo:3:3: 1 temporaries are live across, the frame holds 0"],
        "rowed": [],
        "after-never": [],
        "never-returns": [],
        "never-elsewhere": ["never-elsewhere: t.yo:1:1: drop y@- at t.yo:5:1: emitted (scope), no statement"],
        "consumed": [],
        "minted": [],
        "unlowered": [],
        "silent": ["silent: no `[drop-trace]` body line: the knob reached no emitter, or nothing was emitted"],
    }
    with tempfile.TemporaryDirectory() as d:
        manifest = os.path.join(d, "m.tsv")
        ledger = os.path.join(d, "DROPS.tsv")
        with open(manifest, "w") as m:
            for name, lines in cases.items():
                log = os.path.join(d, name + ".log")
                with open(log, "w") as f:
                    f.write("\n".join(lines) + "\n")
                m.write(f"{name}\t{log}\n")
        with open(ledger, "w") as f:
            f.write("id\tbody\tdifference\tkind\tissue\n")
            f.write("rowed\tt.yo:1:1\tdrop y@t.yo:2:9 at t.yo:5:1: a statement (scope), not emitted\tfacts-wrong\t-\n")
            f.write("agree\tt.yo:1:1\tdrop q@t.yo:9:9 at t.yo:5:1: emitted (scope), no statement\torder\t-\n")
        report = run(manifest, ledger)
        got = report.failures
        expected = [line for name in cases for line in want[name]]
        expected.append("1 emitted bodies were not lowered, so nothing was compared for them (unlowered: t.yo:1:1)")
        expected.append(f"{ledger}:3: the row closes nothing any more (agree: t.yo:1:1: drop q@t.yo:9:9 at t.yo:5:1: emitted (scope), no statement)")
        ok = got == expected and report.closed == {"facts-wrong": 1} and report.agree == 6 and report.direct == 1 and report.unreached == 2
        gated = run(manifest, ledger, gate="ck1", allow_unlowered=True)
        ok = ok and any("a `facts-wrong` row is open" in f for f in gated.failures) and not any("not lowered" in f for f in gated.failures)
        both = run(manifest, ledger, both=True)
        ok = ok and any("io@- has a slot, not live across" in f for f in both.failures)
        if not ok:
            print("self-test FAILED")
            for line in got:
                print("  got   ", line)
            for line in expected:
                print("  wanted", line)
            return 1
    print("self-test ok")
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--manifest")
    p.add_argument("--ledger")
    p.add_argument("--gate", choices=["none", "ck1"], default="none")
    p.add_argument("--slots", choices=["missing", "both"], default="missing")
    p.add_argument("--allow-unlowered", action="store_true")
    p.add_argument("--partial", action="store_true", help="a shard: a row of a unit that is not in the manifest is not stale")
    p.add_argument("--self-test", action="store_true")
    args = p.parse_args()
    if args.self_test:
        return self_test()
    if not args.manifest:
        p.error("--manifest is required")
    report = run(args.manifest, args.ledger, args.gate, args.slots == "both", args.allow_unlowered, args.partial)
    print_report(report)
    return 1 if report.failures else 0


if __name__ == "__main__":
    sys.exit(main())
