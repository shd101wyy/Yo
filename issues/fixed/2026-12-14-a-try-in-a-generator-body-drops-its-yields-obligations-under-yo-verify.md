# A `try` in a generator body drops every `yields` obligation after it under `yo verify`

**Severity:** S1. A false proof: `yo verify` reports `ok` and exits 0 for a generator whose `try` yields an `.Err` its `yields` clause forbids. The obligation at the `try` and at every `yield` after it are missing from the report, not refuted.

Found 2026-12-14 on `v0289/coro3` at `7f219c11b` (the merge of `v0289/g15b` `84f8ad177` into a branch that carries `v0289/se` and `v0289/coro`), stage 1 sha256 `758a6a1b…`, while checking why `tests/spec/fixtures/negative/yields-try-forbidden-err.yo` no longer evaluates (`issues/fixed/2026-12-14-two-g15b-fixtures-are-e0901-once-every-mode-asserts-the-clauses.md`).

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.Verify);
E :: enum(Bad);
pd :: (fn(b : u8) -> Result(i32, E))(
  cond(
    ((b >= u8(48)) && (b <= u8(57))) => .Ok(i32(b) - i32(48)),
    true => .Err(.Bad)
  )
);
one :: (
  fn(b : u8, ensures(yields(g, r => r.is_ok()))) -> (g : Impl(Iterator(Item := Result(i32, E))))
)(
  gen({ b }() => {
    d := try(pd(b));
    yield(.Ok(d));
  })
);
```

```text
  ok       fn@tmp/fixme.yo:9 [verify] — no obligations
```

With `d := i32(1);` in place of the `try`, the same function reports one `yields#0` obligation, proved. `tests/spec/fixtures/negative/yields-try-forbidden-err.yo` with its clause read through a borrow (`match(&r, …)`, `d.*`) reports `ok`, exit 0, with only the loop's entry invariant and the index bound: no `yields#0@…` at the `try` or at the `yield`, and no `loop-invariant-iterate`. A plain `ensures` of the same function (one over a `&mut` parameter the generator does not capture) is dropped too: the walk never reaches the function's exit.

## Root cause

The SE × G15b merge resolution is not the cause. G15b's own head (`84f8ad177`) drops the obligations the same way under `--verify-mode verify+`, where it already spliced the run-time checks. SE-A splices them in every mode, so the merge only made that path the only one.

When a `yields` clause is checked at run time, a `try` in the generator lowers (`evaluate_try_match`, `try.yo`) to `match(s, .Ok(v) => v, .Err(e) => { __yo_yields_item := .Err(e); __yo_yields_checks; yield(__yo_yields_item); return(); })`, and `fill_yields_checks` (`gen.yo`) replaces the placeholder statement with a block of the checks, `begin(cond(P => (), true => __yo_panic("yields failed: …")))`. The verifier follows the `try`'s recorded lowering. In a generator, `_begin_term` (`src/verifier/vc.yo`) skips a `yields failed` check, because the walk proves the clause itself at the `yield`. It skipped the check without giving the statement a value, so the nested block that holds only checks had none and returned `.None`. A `.None` term is the walk's "failed" signal, and `_begin_term` passes it up at once, but no subset error was recorded. The walk of the `.Err` arm stopped there, and so did the walks of the `try`, its binding and the whole generator. `_gen_term` and `verify_function_body` returned the obligations emitted so far with no error, and the driver never reads `VcBodyResult.value`. So the function was `ok`: nothing was owed after the `try`, and the body's exit `ensures` was never emitted.

`tests/internal/verifier-negative.test.yo`'s "a `try` that yields an `.Err` the clause forbids is refuted at the `try`" did not catch it. The test is gated on `YO_TEST_Z3=1`, which the lane battery did not set, so it returned before loading the fixture. With the solver on, the fixture's by-value clause is E0901 in that test too.

## Fix

- `_begin_term`: a skipped `yields failed` check is a `unit` statement. It leaves the block's value `()`, so a block of checks has a value and the walk goes on to the `yield` and past the `try`.
- `verify_function_body`: a body walk that ends with no value, on a live path, with no reason recorded is a subset error ("the walk of the body ended without a value and recorded no reason (a compiler defect …)"), never `ok`. A future walk that loses its way like this one fails loudly.

The run-time checks stay where they are: the `try`'s `.Err` arm and each `yield` assert the clause in every mode.

## Tests

- `tests/spec/fixtures/negative/yields-try-before-any-yield.yo` (the reproducer): refuted at the `try`, proved at the `yield` after it. Before the fix: `ok — no obligations`.
- `tests/spec/fixtures/valid/yields-try-allowed-err.yo`, its twin: a clause that allows the `.Err`, and a plain `ensures` over a `&mut` parameter the generator does not capture. The `try`, the `yield` and the `ensures` each prove. Before the fix: `ok — no obligations`.
- `tests/spec/fixtures/negative/yields-try-forbidden-err.yo`, with its clause now read through a borrow: refuted at the `try`, and the loop's `loop-invariant-iterate` is owed again.
- `tests/internal/verifier-negative.test.yo`: one test per fixture above (run with `YO_TEST_Z3=1`).
