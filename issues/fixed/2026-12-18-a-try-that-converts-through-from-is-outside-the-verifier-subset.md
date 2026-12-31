# A `try` that converts the error through `From` is outside the verifier's subset

**Severity:** S3 — a lost proof, sound: a contracted function whose `try` converts its operand's error through a user `From` impl is a `subset-error` (the run-time assert stays in the default mode, and the function fails a `pragma(Pragma.Verify)` module). The same function with the conversion written as a constructor in a `match` arm proves.

**Found:** 2026-12-18, probing [`plans/backlog/COMPOSABLE_EFFECTS.md`](../../plans/backlog/COMPOSABLE_EFFECTS.md) §5.2 with the released v0.2.90 (bundled std, Z3 5.1.0). Not re-run on develop.

**Status:** FIXED in v0.2.95, by the step that gave the prover the compiler's IR (PROOF_KERNEL KY, #2784; `yo check --report`
shows it since KR, #2797). Closed 2026-12-28 with a test. In a lowered body the conversion is a call of the `From` that the
`impl` lists, resolved like any other, and the walk enters a small callee it knows (`_walk_callee`, `src/verifier/yir/gen.yo`). So
there is no witness and no rule for `From`: the reproducer's `run` is proved, through a constructor application and through a
`match` from variant to variant. The older walk over the source, which `yo verify` was and which CI still runs under Z3, refuses it
as before; it goes with Z3 (PROOF_KERNEL K6).

**Test:** `tests/prove-yir/errors.yo`: combining, widening, narrowing, a recovery, a payload that crosses, a source that owns
memory, and a `From` whose variants do not have the names of its sources. Seven false twins must stay unproved, judged by Z3
(`tests/internal/prove-yir.test.yo`) and by Yo's own prover (`tests/spec/report-fixtures.golden`). v0.2.91's `yo verify` refuses
every function of the file that converts.

## Reproducer

`tmp/fixme.yo`:

```yo
ParseError :: enum(Empty, TooBig(n : i32));
NetError :: enum(Down);
AppError :: enum(Parse(e : ParseError), Net(e : NetError));
impl(AppError, From(ParseError)(from : (e -> .Parse(e))), From(NetError)(from : (e -> .Net(e))));

parse :: (
  fn(n : i32, ensures(match(&r, .Ok(v) => ((v.* > i32(0)) && (v.* <= i32(100))), .Err(_) => true))) -> (r : Result(i32, ParseError))
)(
  cond((n <= i32(0)) => .Err(.Empty), (n > i32(100)) => .Err(.TooBig(n)), true => .Ok(n))
);

fetch :: (
  fn(n : i32, requires(n > i32(0)), ensures(match(&r, .Ok(v) => (v.* == (n + i32(1))), .Err(_) => true))) -> (r : Result(i32, NetError))
)(
  cond((n == i32(13)) => .Err(.Down), true => .Ok(n + i32(1)))
);

run :: (
  fn(n : i32, ensures(match(&r, .Ok(v) => ((v.* > i32(1)) && (v.* <= i32(101))), .Err(_) => true))) -> (r : Result(i32, AppError))
)({
  a := try(parse(n));
  b := try(fetch(a));
  .Ok(b)
});
main :: (fn() -> unit)({});
export(main);
```

`yo verify tmp/fixme.yo`:

```text
  ok       fn@tmp/fixme.yo:6 [verify+] — 1 obligation(s) proved
  ok       fn@tmp/fixme.yo:12 [verify+] — 1 obligation(s) proved
  subset   fn@tmp/fixme.yo:18 [verify+] — cannot verify: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (field/method access (outside the V3 core subset)))
           __yo_try_from(__yo_try_e_0)
```

With each `try` replaced by its expansion and the conversion written as a constructor, `run` proves:

```yo ignore
  a := match(parse(n), .Ok(v) => v, .Err(e) => { return(.Err(.Parse(e))); });
  b := match(fetch(a), .Ok(v) => v, .Err(e) => { return(.Err(.Net(e))); });
```

A `try` whose operand has the body's own error type proves too (`tests/spec/fixtures/valid/try-ensures.yo`).

## Root cause

`try` lowers the failing arm to `return(.Err(__yo_try_from(x)))`, and the prelude's `__yo_try_from` is `(D <: From(S)).from(value)`: a call of a trait member through a witness. The walk treats it as an uncontracted callee and looks for a spec-transparent body, and a member access through `(D <: From(S))` is outside the V3 core subset. The user's `from` here is one constructor application, which the walk models when it is written in place.

## Fix direction

Walk `__yo_try_from` as the `From` impl it resolves to at the site, and treat a `from` whose body is a constructor application (or any spec-transparent body) as that body. A `from` the walk cannot enter stays a `subset-error`. A test: the reproducer's `run` is `ok`, and a variant whose `ensures` the `.Err` arm breaks is refuted.
