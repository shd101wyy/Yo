# `a.into(i64)` is E0610 "No matching call found: every overload candidate was rejected ... Value mismatch for parameter `_To`" and names no `i64(a)`

**Severity:** S3 — a misleading diagnostic with no repair on Rust's `x.into()`, the one conversion reflex the pack does not catch. In the TD-1 surface audit `haiku` with the pack wrote it in 5 of 10 pack and fix samples (`widen_sum`, `mean`: 7 items), the single largest first-attempt cost with the pack loaded; `yo fix` did not repair any of them.

- Filed: 2026-12-10 by lane `v87-td1` from the surface audit (`plans/backlog/AGENT_ONLY_A1_RESULTS.md` §3, forms table, `typed_literals:into_conversion`).
- Status: open. Reproduces on v0.2.86.
- No duplicate: no doc under `issues/` names `.into(` on an integer.

## Reproducer

`tmp/fixme.yo`:

```yo
widen_sum :: (fn(a : u8, c : i64) -> i64)(a.into(i64) + c);
export(widen_sum);
```

## Output

```text
error[E0610]: No matching call found: every overload candidate was rejected, and the closest one failed with:
Value mismatch for parameter "_To"
i64
  --> tmp/fixme.yo:1:51
  |
1 | widen_sum :: (fn(a : u8, c : i64) -> i64)((a.into(i64) + c));
  |                                                   ^^^
help: run `yo explain E0610` for more information
```

On an `i64` receiver the text is `No method "into" on i64: the type has no field or method with that name.` The text names the prelude's overload candidates and the parameter `_To`; it never says that a numeric conversion is written `i64(a)`.

## Expected

An E0610 on `.into(T)` with a numeric receiver and a numeric `T` says "write `T(x)`" and carries the unique repair `a.into(i64)` to `i64(a)`, which `yo fix` applies (the same shape as E0010's `x += 1` to `x = (x + 1)`).

## Root cause

Not investigated. `into` resolves to a prelude `From`/`Into` overload tuple whose `_To` parameter does not accept a type argument for an integer receiver; the failure is reported as the generic "no matching call".
