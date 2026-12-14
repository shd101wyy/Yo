# A `try` in a generator body drops every `yields` obligation after it under `yo verify`

**Severity:** S1. A false proof: `yo verify` reports `ok` and exits 0 for a generator whose `try` yields an `.Err` its `yields` clause forbids. The obligation at the `try` and at every `yield` after it are missing from the report, not refuted.

Found 2026-12-14 on `v0289/coro3` at `7f219c11b` (the merge of `v0289/g15b` `84f8ad177` into a branch that carries `v0289/se` and `v0289/coro`), stage 1 sha256 `758a6a1b…`, while checking why `tests/spec/fixtures/negative/yields-try-forbidden-err.yo` no longer evaluates (`issues/2026-12-14-two-g15b-fixtures-are-e0901-once-every-mode-asserts-the-clauses.md`).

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

With `d := i32(1);` in place of the `try`, the same function reports one `yields#0` obligation, proved. `tests/spec/fixtures/negative/yields-try-forbidden-err.yo` with its clause read through a borrow (`match(&r, …)`, `d.*`) reports `ok`, exit 0, with only the loop's entry invariant and the index bound: no `yields#0@…` at the `try` or at the `yield`, and no `loop-invariant-iterate`.

## Root cause (partial)

Not established. What is measured: `tests/internal/verifier-negative.test.yo` ("a `try` that yields an `.Err` the clause forbids is refuted at the `try`") still passes on the same binary. It loads the fixture through `_verify_fixture`, where the by-value clause `match(r, …)` evaluates without E0901, so on that path the run-time checks are not spliced into the generator. `yo verify` splices them in every mode (SE-A, CV-1a's `step_clause_checked_at_sites`), and on that path a `try` in the generator ends the walk's path. The suspicion is the walk over the body as written meeting a `try` whose `.Err` item check (`gen_body_yields_checks`) was lowered in the spliced body. It belongs to the owner of the SE × G15b resolution.

## Tests

None yet. The fix adds `tmp/fixme.yo` above as a `tests/spec/fixtures/negative/` fixture run through the `yo verify` path, expecting `refuted` at the `try`.
