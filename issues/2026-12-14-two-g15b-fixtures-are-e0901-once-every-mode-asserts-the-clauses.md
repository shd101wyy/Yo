# Two G15b fixtures are E0901 once every mode asserts the clauses

**Severity:** S2. `tests/internal/verifier-negative.test.yo` fails one test, and `yo verify` cannot evaluate two of G15b's negative fixtures, on any head that carries both `v0289/g15b` and SE Generation A (every mode asserts `ensures`, and CV-1a's per-step clauses with it).

Found 2026-12-14 on `v0289/coro3` at `7f219c11b` (g15b `84f8ad177` merged over se `d82e2b521` and coro `48d51b027`), stage 1 sha256 `758a6a1b…`.

## Symptom

`yo verify ./tests/spec/fixtures/negative/yields-mut-param-generator.yo --format json`:

```text
error[E0901]: use of moved value: `buf`
   --> ./tests/spec/fixtures/negative/yields-mut-param-generator.yo:9:30
   |
 9 |   fn(buf : &mut i32, ensures(buf.* == i32(5), yields(g, v => (v >= i32(0))))) -> (g : Impl(Iterator(Item := i32)))
   |                              ^^^
note: value moved here
   --> ./tests/spec/fixtures/negative/yields-mut-param-generator.yo:12:9
   |
12 |   gen({ buf }() => {
   |         ^^^
```

`yo verify ./tests/spec/fixtures/negative/yields-try-forbidden-err.yo --format json`:

```text
error[E0901]: use of moved value: `__yo_yields_item`
   --> ./tests/spec/fixtures/negative/yields-try-forbidden-err.yo:32:42
note: value moved here: a `match` takes its scrutinee by value
   --> ./tests/spec/fixtures/negative/yields-try-forbidden-err.yo:20:11
```

`tests/internal/verifier-negative.test.yo`: 19 of 20; "G15b: a call to a generator function with a `&mut` parameter is outside the subset, whatever consumes the generator (no solver needed)" exits 6.

## Root cause

Both fixtures were written for G15b's own branch, where a `Pragma.Verify` module does not assert its contracts at run time. With SE-A every mode asserts them:

- `f`'s plain `ensures(buf.* == i32(5))` becomes an assert after the body, and the body has moved `buf` into the generator's capture. The same function without the `yields` clause is E0901 too (`tmp/fixme.yo` with `ensures(buf.* == i32(5))` alone, with or without the pragma), so the fixture's premise, an exit `ensures` on a `&mut` parameter the generator keeps, cannot be written once the `ensures` runs.
- `digits`'s clause matches its item by value (`match(r, …)`); the check spliced before the `try`'s `.Err` item and before each `yield` consumes `__yo_yields_item`, which the `yield` then reads. `docs/en-US/FORMAL_VERIFICATION.md` already says a clause over an item that is not `Copy` reads it through a borrow. Rewritten that way, the fixture runs into `issues/2026-12-14-a-try-in-a-generator-body-drops-its-yields-obligations-under-yo-verify.md`.

The repair of the first fixture is a design choice (what the soundness rule it guards still protects once such an `ensures` cannot be written), so it is left to the owner of the SE × G15b resolution.

## Tests

`tests/internal/verifier-negative.test.yo` is the failing test; it passes once the fixture evaluates under SE-A.
