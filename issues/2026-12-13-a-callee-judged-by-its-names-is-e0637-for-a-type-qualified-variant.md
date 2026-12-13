# A callee judged by its names is E0637 for a type-qualified variant of a generic enum

**Severity:** S2: a valid program is rejected. An observer whose implementation calls a helper of another module fails with E0637 when the helper builds `Option(A).Some(x)` — the form `Option<&T>::copied` itself compiles to — or `Option(i64).None`, because the by-name walk does not resolve the variant of a generic enum instantiation.

Found on `d6654ea35` (the `v0288/lh2rss` fix tree) on 2026-12-13, by the lane's differential check against develop's CI stage-2 binary of `913dfa6b2`: probe `p13-variant.yo` and corpus programs `xp-07.yo` and `xp-14.yo` read `DIFF` where the branch is expected to agree with develop, and the failure reproduces with the branch's own stage-1 binary (`~/Workspace/Yo-wt/v88-lh2rss-logs/s1-d6654ea35`). `990eb69ac` added `_observer_is_a_variant` to fix exactly this shape; it fixes a non-generic enum but not a generic one, as measured below.

## Reproducer

`tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/by-name-variant.yo`, with `names-helpers.yo` in the same directory:

```yo
{ ArrayList } :: import("std/collections");
{ peek } :: import("./names-helpers.yo");

Counter :: trait(
  count : (fn(self : &Self) -> Option(i64)),
  tick : (fn(self : &mut Self, requires(self.count() == self.count()), ensures(self.count() == self.count())) -> unit)
);

Bag :: struct(xs : ArrayList(i64));
impl(
  Bag,
  Counter(
    count : (fn(self : &Self) -> Option(i64))(peek(&self.xs)),
    tick : (fn(self : &mut Self) -> unit)({
      self.xs.push(i64(1));
    })
  )
);

main :: (fn() -> unit)({
  (mut(xs) : ArrayList(i64)) = ArrayList(i64).new();
  xs.push(i64(4));
  (mut(b) : Bag) = Bag(xs : xs);
  b.tick();
});
export(main);
```

`names-helpers.yo`'s `peek` and `first` reach `Option(i64).Some(..)` through `Option(&A).copied`:

```yo
{ ArrayList } :: import("std/collections");
first :: (fn(xs : &ArrayList(i64)) -> i64)(
  match(
    xs.get(usize(0)).copied(),
    .Some(v) => v,
    .None => i64(0)
  )
);
peek :: (fn(xs : &ArrayList(i64)) -> Option(i64))(.Some(first(xs)));
export(first, peek);
```

`check` on `d6654ea35`:

```text
error[E0637]: Type "Bag" implements the observer "count" of trait "Counter", which a clause of the trait reads, so its body is what that clause means and must be a function of the receiver, but it calls 'peek', which calls 'first', which calls '((xs.get)(usize(0)).copied)', which calls '(Option(A).Some)', which is not resolved here
   --> tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/by-name-variant.yo:16:47
help: run `yo explain E0637` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

The minimal form, `tmp/lh2rss-probe/p13-variant.yo` against `tmp/lh2rss-probe/peek-helper.yo` (`peek :: (fn(xs : &ArrayList(i64)) -> Option(i64))(xs.get(usize(0)).copied());`), fails with the same text at `p13-variant.yo:14:47`; develop's `913dfa6b2` binary loads it (rc=0).

## The boundary, measured

Both binaries on the same box; `~/Workspace/Yo-wt/v88-lh2rss-logs/probe-qualified/` holds the probes:

| Program (a callee of another module, judged by name) | `ca519980e` | `d6654ea35` |
| --- | --- | --- |
| `E.B(v : i64(1))`, `E` a NON-generic enum named in the result | E0637 `calls '(E.B)'` | loads (rc=0) |
| `Mine(i64).B` (payload), `Mine` generic, named in the result | E0637 | E0637 |
| `Mine(i64).B` (no payload), `Mine` generic | loads | loads |
| `Option(i64).Some(x)` with `-> Option(i64)` | E0637 | E0637 |
| `Option(i64).None` with `-> Option(i64)` | E0637 | E0637 |
| `.Some(x)` (leading dot) | loads | loads |

So `990eb69ac` does what its commit message says for a non-generic enum, and the generic instantiation is the residual. A payload-free variant of a locally declared generic enum loads, a payload-bearing one does not; the prelude's `Option` fails both ways.

## Root cause (not established)

`_observer_is_a_variant` accepts `E.member(..)` when `member` is a variant of an enum the walked function's signature names. The signature's enum types are collected by `_observer_fn_of`/`_observer_note_enums`, and `_observer_enums_have_variant` compares the receiver's path head to `EnumT.name` and looks the member up in `variant_names`.

For a generic enum the signature holds an instantiation (`Option(i64)`, `Option(A)`), and one of the two — the name comparison, or the variant list on that instantiation or its shell — does not match, while the same shape on a non-generic enum does. The lane did not bisect which of the two: the `EnumT` an instantiation carries may be a shell whose `variant_names` is empty, or its `name` may carry the arguments. Establishing it needs a print of `_observer_fn_of`'s `enums` for `copied` and for the probe's `qv`.

## Test-coverage defect found with it

The cli case's `cmd` lists `check by-name-list.yo` and `check by-name-variant.yo` AFTER `check impure-observer.yo`, which exits 1 by design; the harness stops at the first non-zero rc (`run_case` in `scripts/cli-diff-test.sh` breaks on failure), so those two checks (and the three after them) never run. The case's golden therefore does not cover the fixtures it was extended with, and `by-name-list.yo`/`by-name-variant.yo` would fail if it did.

## Fix direction (not done)

Resolve the instantiated enum to a form whose `variant_names` are populated (the type creators' `resolve_enum_shell` resolves a generic shell to its final) when `_observer_note_enums` collects the signature's enums, or compare against the enum final rather than the shell. Then reorder the cli case's `cmd` so every loading fixture is checked before the first failing one, and re-record.

Not fixed in `v0288/lh2rss`: the lane's brief forbids changing the compiler after the measurement, and this is the residual the coordinator must route. The coordinator (GLM-5.4) confirmed these four DIFFs are real false E0637s and is writing the fix on a branch off `b34eccb37`; a module-level enum resolves through the walk's environment there, and the prelude's `Option` snapshots need `resolve_enum_shell`. The cli case's golden must be re-recorded with the fixed binary, not this head.
