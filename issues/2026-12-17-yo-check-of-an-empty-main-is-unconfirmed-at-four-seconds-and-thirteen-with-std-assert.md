# `yo check` of an empty `main` took 4.1 s, and 13 s with `std/assert`, in one unconfirmed measurement (the floor was 1.8 s at v0.2.37)

**Severity:** S3 — a performance observation: if the numbers hold, every `yo check` an agent runs after an edit pays a multi-second floor before it reads any of its own code (`pack/context.md` says to run it after every edit).

- Filed: 2026-12-17 from the Roc study (`plans/backlog/ROC_ADOPTION_CANDIDATES.md` §9, F5 and RO16 "a latency budget, starting at the floor").
- Status: open, **numbers unconfirmed**. They come from a loaded shared box and were not re-measured for this filing; they must be re-measured on an idle box (heavy lock held `exclusive`, user CPU, three runs) before anything is concluded. The record this filing leans on is `plans/backlog/EVALUATOR_MEMORY_REDUCTION.md` line 47, which records `yo check hello.yo` at 1.8 s for v0.2.37; the study did not establish that the two machines are comparable.

## What was measured (by the study, 2026-12-16, released `yo` 0.2.89)

| Program | User CPU | RSS | Probe |
| --- | --- | --- | --- |
| `main :: (fn() -> unit)({});` | 4.1 s | 161 MB | `p0` |
| 16 lines importing `std/assert` | 13.0 to 13.7 s (14.1 to 15.0 s with the tree binary) | 230 MB | `p4`, three runs |

The probes on 2026-12-17 (this lane, same loaded box, tree binary `yo-final`, `--std-path ./std`) printed `real 0m17.2s` for a 13-line program that imports `std/assert` (`roc_f1.yo`) and `real 0m26.2s` for one that imports `std/regex` (`roc_f2.yo`), with a load average above 17. Those are wall times under load and confirm nothing either way.

## Reproducer

```text
cat > tmp/fixme.yo <<'EOF2'
main :: (fn() -> unit)({});
export(main);
EOF2
/usr/bin/time -f '%U user %M KB' yo check tmp/fixme.yo --std-path ./std
```

## Root cause

Not investigated. The study's reading (`ROC_ADOPTION_CANDIDATES.md` §5.5): the checker evaluates the 14,517-line prelude and the imported std closure from source in every process, and type checking is compile-time evaluation, so the floor is the prelude's evaluation plus the closure of what the program imports; `yo check --watch` keeps that state resident and a one-shot run does not.

## Test

Lands with the measurement: re-measure the two probes above on an idle box, three runs each, and record the result here. If the floor is confirmed, the RO16 harness (an empty `main`, `markdown-yo`, `src/`, counted in user CPU) with a ratchet in the release notes' performance section is the test.
