# `yo explain` E0911, E0912 and E0910 teach the pre-decision-43 model

**Status:** fixed (v0.3.0).

**Severity:** S3 — documentation drift in the diagnostic contract: `yo explain E0912` says a local borrow is second-class and may not be returned or stored, which decision 43 replaced

Found 2026-11-06 by the advisor's audit of the origin and borrow-checking design (VERDICTS-30), filed with the plan
`plans/backlog/BORROW_CHECKER_COMPLETENESS.md` (§10).

## Reproducer


`yo explain E0912`: "a local borrow is second-class … may not be returned, stored"; `yo explain E0911`: "a live LOCAL borrow (`y := &place`)"; `yo explain E0910`: "In Generation A the closure lives until the end of its binding's scope". The evaluator raises E0912 with decision 43's text.

## Root cause

The registry entries in `src/diagnostics_registry.yo` were not rewritten at N2b/N1e.

## Fix

E0911's text was right when this was closed. E0912 is rewritten: a result may point only into what the caller passed by
reference, and a local or a by-value parameter ends with the call. E0910's English and Chinese texts name the same `&mut` lends.
E0908 and E0920 had the same fault and are rewritten too: a `&T` is a read-only reference, not a copy, and `v.*` on one is its
value, so E0920 is about a second `.*`.

## Test that pins it

`tests/internal/diagnostics-registry-examples.test.yo` runs the examples of every one of these entries; E0920 was exempt from it
and is not any more.
