# A coroutine that yields a lend of the resume argument's place is accepted (C2)

**Severity:** S2 — a rule of the design is not enforced: `yield(&first.load)` and `yield(&w.load)` with `w := yield(…)` hand out a borrow of the consumer's per-resume argument, which COROUTINES C2 rejects (E0923). No dangling read was found: the consumer's call rule ties the item to the lent argument (measured below), so the program is rejected at the consumer instead of at the body.

**Status: FIXED** on `v0289/coro` (the review fixes of 2026-12-14), before C-1 merged.

Found by the second reader's review of `v0289/coro` at `824cfc4e3` (finding F2), before C-1 merged.

## Symptom

`tmp/fixme.yo`:

```yo
World :: struct(load : i64);
Config :: struct(k : i64);
f :: (fn(cfg : &Config) -> Impl(Coroutine(&World)(Yield := &i64, Return := unit)))(
  coro({ cfg }(first : &World) => {
    yield(&first.load);
  })
);
```

```text
$ yo check tmp/fixme.yo   # 824cfc4e3's stage 1
check: tmp/fixme.yo — evaluator OK
```

COROUTINES §3's table: "The resume argument, or a reborrow of it | No (C16) | No (C2)". The same holds for `w := yield(&cfg.k); yield(&w.load);`.

The consumer that keeps the item past the resume is rejected, so the review's dangling scenario does not compile:

```text
error[E0911]: Cannot end this block while its result borrows `w`: `w` is a local of the block and is dropped here, and `o` would read through it afterwards (Rust's E0597).
```

## Root cause

`_check_rho_exits` (`src/evaluator/builtins/gen.yo`) judged `yield(&p)` by the stripped place `p`: `_carries_rho(first.load)` asks whether `p`'s own type holds a borrow, and `first.load : i64` holds none. The lend branch of `evaluate_yield` checks only G2's frame places, and a shared reference binding (the parameter, a `yield`'s reference) is not one.

## Fix

`_lends_rho`: `&p` / `&mut p` carries the per-resume origin when `p` is reached through a ρ-value that holds a reference (`_place_root`'s `through_ref`). `_carries_rho` answers for a lend through it, so a `yield`, a `return` and a store of such a lend are E0923 from the body check.

## Tests

`tests/coroutines.test.yo`, "a lend through the resume argument does not leave the body (C2, E0923)" (both shapes; accepted before the fix). Corpus rows `coro-arg-lent-yielded`, `coro-yield-arg-lent-yielded`.
