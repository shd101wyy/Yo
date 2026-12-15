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

- `f`'s plain `ensures(buf.* == i32(5))` becomes an assert after the body, and the body has moved `buf` into the generator's capture. The same function without the `yields` clause is E0901 too (`tmp/fixme.yo` with `ensures(buf.* == i32(5))` alone, with or without the pragma), so the fixture's premise, an exit `ensures` on a `&mut` parameter the generator keeps, cannot be written once the `ensures` runs. `h`'s `ensures(buf.* == i32(5))` is the same case.
- `digits`'s clause matches its item by value (`match(r, …)`). The check spliced before the `try`'s `.Err` item and before each `yield` consumes `__yo_yields_item`, which the `yield` then reads. `docs/en-US/FORMAL_VERIFICATION.md` already says a clause over an item that is not `Copy` reads it through a borrow.

## Fix

Each fixture keeps its designed outcome under every-mode asserts:

- `yields-mut-param-generator.yo`: `f` keeps only its `yields` clause, and `h`'s `ensures` is `true`; each still writes `buf.* = 5` before the generator, whose `next` writes `-1`. The four callers are still the subset error "a call to a generator function with the `&mut` parameter 'buf'". The rule stays as the conservative one. A caller learns nothing about its argument from an exit `ensures` that cannot be written, but the walk still does not follow the writes the generator makes after the call, so a call stays outside the subset.
- `yields-try-forbidden-err.yo`: the clause reads the item through a borrow, `match(&r, .Ok(d) => ((d.* >= i32(0)) && (d.* <= i32(9))), .Err(_) => false)`. It is refuted at the `try` again once `issues/fixed/2026-12-14-a-try-in-a-generator-body-drops-its-yields-obligations-under-yo-verify.md` is fixed; before that fix it reported a false `ok`.

The diagnostic for an exit `ensures` that reads a `&mut` parameter the returned generator captured is right: the `ensures` runs after the body, and the capture moved the reference, so the read is a use of a moved value, and the note points at the capture. It is terse rather than misleading. It does not say that an `ensures` reads the parameter at the function's exit, which is the step a reader of the signature may miss. A help line ("an `ensures` reads `buf` when the function returns, after the generator's capture took it") would close that gap; it is not part of this fix.

## Tests

`tests/internal/verifier-negative.test.yo`: the `&mut` parameter test passes again with the rewritten fixture. The `try` test, run with `YO_TEST_Z3=1`, loads the rewritten `yields-try-forbidden-err.yo` and expects it refuted at the `try`.
