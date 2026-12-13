# A method call that omits a defaulted argument leaves the callee's mutation mask unresolved

**Severity:** S2 — the omitted-argument call makes the callee's `ParamMutationMask` `all`, so the
`YO_AUDIT_INOUT_BORROW` listing reports `[inout-borrow-unresolved]` where it used to report the resolved
`[inout-borrow]`, and `param_mutation_mask_hits` then matches EVERY parameter: the atomic-hop rejection in
`src/evaluator/exprs/assignment.yo` can refuse a valid program because the callee never writes the parameter
the caller passes (valid program wrongly rejected, bounded to that diagnostic).

**Status:** FIXED 2026-12-13 (branch `v0289/msargv`, commit `0ebe2ccd`). Found while gating lane `v0289/c6b`
(C6 Generation B): its standard-library edit gives `Option.unwrap` and `Result.unwrap` a trailing
`(loc : SourceLocation) ?= caller_location()` parameter, and `std/collections/deque.yo`'s `push_back`
dot-calls `self._buf.unwrap()`, which turned `[inout-borrow] main.yo:15:3` into
`[inout-borrow-unresolved] main.yo:15:3` in `tests/cli-cases/audit-inout-borrow-lists-collection-writes`.
It was not that lane's defect: the reproducer below reproduced on develop's own stage-2 compiler
(`913dfa6b2`) with develop's own standard library, and a defaulted parameter on a user type's own method is
enough.

## Repro

A user type whose method `add` has a trailing `?=` parameter, called by a dot-call from `touch`'s body with
that argument omitted. Nothing here touches std's `unwrap`:

```yo
{ ArrayList } :: import("std/collections/array-list");

H :: struct(items : ArrayList(i32), n : i32);

impl(
  H,
  add : (fn(self : &mut Self, (loc : SourceLocation) ?= caller_location()) -> unit)({
    self.n = (self.n + i32(1));
  }),
  touch : (fn(self : &mut Self) -> unit)({
    self.add();
  })
);

fill :: (fn(h : &H) -> unit)({
  h.touch();
});

main :: (fn() -> unit)({
  mut(v) := H(items : ArrayList(i32).new(), n : i32(0));
  fill(&v);
});
export(main);
```

`fill` writes `h` through `touch` (an `&mut Self` receiver), so `fill`'s call `h.touch()` from `main` is the
row the audit lists. Remove the `(loc …)` parameter from `add` and the same program prints `[inout-borrow]`;
keep it and it printed `[inout-borrow-unresolved]`. Supplying the argument
(`self.add(source_location())`) restored `[inout-borrow]`.

## Output (verbatim, before the fix)

Saved as `main.yo` and run with `YO_AUDIT_INOUT_BORROW=1 yo check main.yo --std-path ./std` on the v0.2.88
base `c9884171b`'s stage-2 compiler (sha256 `a2519cb8310e4785…`, `yo 0.2.87`):

```
[inout-borrow-unresolved] main.yo:16:3 h -> yo_id_12335212479119463803000000 (h: a `&T` parameter, H)
```

rc=0, `check: main.yo — evaluator OK`: the audit listing is the only thing that differs
(`~/Workspace/Yo-wt/v89-msargv-logs/before/audit-main.txt`; rc on its last line).

The controls, same compiler: with `add`'s signature `(fn(self : &mut Self) -> unit)` and the same body the
program itself reports `[inout-borrow]`, but that program is not the defect's input (it has no omitted
default); with the argument supplied (`self.add(source_location())`) it is `[inout-borrow]` as well
(`before/audit-control.txt`).

## Root cause

`_MsP.argv` (`src/evaluator/effects/mutation-summary.yo:1202`) maps a call's arguments into the callee's
parameter order. Before the fix its three arms did not cover a DOT call that supplies fewer arguments than
the callee has parameters:

- `args.len() == labels_len` (every parameter supplied) — no;
- `args.len() + 1 == labels_len` AND `ast_expr_is_fn_call_of(func_expr, BF_DOT, …)`: the receiver is
  prepended. That was the arm for `h.touch()` (one parameter `self`, zero explicit args), and it is why
  the control works: `touch` has no defaulted parameter, so `labels_len` is 1 and `0 + 1 == 1` held;
- `args.len() < labels_len` AND **NOT** `BF_DOT`: the plain-call fallback that bound the given arguments to
  the leading parameters and left the omitted defaulted positions absent. A dot-call was explicitly refused
  here.

With `add(self, loc ?= …)`, a dot-call `self.add()` has 0 explicit args and `labels_len == 2`, so the
receiver arm's `(0 + 1) == 2` was false and the fallback refused `BF_DOT`; `argv` returned `None`. The caller
of `argv` takes `None` as "the arity does not line up" and calls `_MsP.taint_all_args`, which roots every
argument (the receiver included), so the analysis of `add` — and hence of `touch`, its caller — settled on
`mask.all = true`; the `-unresolved` tag at `src/evaluator/exprs/assignment.yo:1711` reads exactly that bit.

## Impact

- Under `YO_AUDIT_INOUT_BORROW=1`, a listed row read `-unresolved` instead of its resolved tag; that is the
  observable symptom and the policy audit's signal for a resolved mask is lost in every affected module.
- With the mask `all`, `param_mutation_mask_hits` (`:473`) returned true for every parameter index, so the
  atomic-hop rejection in `src/evaluator/exprs/assignment.yo` (`E_WRITE_THROUGH_BORROW`) could reject a
  safe program whose callee does not write the parameter the caller passes. The second case below exercises
  that half.

## Fix

`_MsP.argv` (`src/evaluator/effects/mutation-summary.yo`, commit `0ebe2ccd`) now maps a call's arguments by
ONE rule after the index-call and exact-arity arms. When the call is a dot call (`BF_DOT` with two children)
and its receiver is not a type value, the receiver is the first parameter's argument; a receiver that is a
type (`ArrayList(i64).new()`, `Type.method(x)`) contributes nothing, as in a plain call. The given
arguments then bind the leading parameters that follow, in order, when
`out.len() + args.len() <= labels_len`. A named argument (`name : value`) makes the reading `None` (there is
no positional reading of a call that skips a leading default), and a call with more arguments than the
callee declares also answers `None`. Omitted trailing positions stay absent: a default is the callee's own
value and cannot name the caller's storage, so a caller that needs one (a mask hit, a returned root) stays
conservative.

The two arms this replaces were the receiver-plus-args arm (exact `args.len() + 1 == labels_len` with a
non-type receiver) and the plain-call fallback (`args.len() < labels_len` and NOT a dot call). A dot call
with a trailing `?=` parameter omitted matched neither.

No check was added that the omitted parameters are `?=` ones: a call that omits a required parameter is an
arity error the evaluator reports, and the plain-call fallback never had that check. All five readers of
`argv` (`:1668`, `:2379`, `:2501`, `:2922`, `:3365`) tolerate a list shorter than `labels_len` (the
plain-call fallback returned one); the reader at `:2501` even has an explicit offset for the omitted
positions (`off := av.len() - args.len()`).

## Tests

Before/after binaries: before is the v0.2.88 base `c9884171b`'s stage 2 (sha256 `a2519cb8310e4785…`,
`yo 0.2.87`); after is this branch's stage 1 built from `0ebe2ccd` with the v0.2.87 seed (sha256
`39e4a495bec4bc87…`).

1. `tests/cli-cases/audit-inout-borrow-resolves-a-dot-call-that-omits-a-defaulted-argument` — the issue's
   self-contained reproducer as `fixture/main.yo`, and the same program with `self.add(source_location())` as
   `fixture/control.yo`; both commands run in one case (`cmd`), under `env=YO_AUDIT_INOUT_BORROW=1`.
   - Before: `main.yo` gave `[inout-borrow-unresolved] main.yo:16:3 h -> …` (`before/audit-main.txt`, rc=0);
     `control.yo` gave `[inout-borrow] control.yo:16:3 h -> …` (`before/audit-control.txt`, rc=0).
   - After: `[inout-borrow] main.yo:16:3` and `[inout-borrow] control.yo:16:3`, rc=0
     (`audit-after/main.txt`, `audit-after/control.txt`). The golden pins both tag lines
     (`stdout_keep_match` keeps the tag of `main.yo` or `control.yo`), so neither command is scored by rc
     alone.
2. `tests/cli-cases/atomic-hop-through-a-dot-call-that-omits-a-defaulted-argument` — the user-visible half: a
   safe program the atomic-hop rejection refuses. `fill(p : &mut A, h : &mut H)` writes only `h` (`h.bump()`,
   `bump` with a trailing `(loc : SourceLocation) ?= caller_location()`); `main` passes `&mut arc.*.a` for
   `p`.
   - Before: rc=1, `Cannot pass a mut argument rooted in atomic object 'arc' (type Arc(S)) …` at
     `main.yo:24:18` (`before/atomic-hop-check.txt`); the same program with `bump`'s `?=` parameter stripped
     is rc=0 (`before/check-atomic-hop-control.txt`), which pins the cause to the omitted argument.
   - After: rc=0, `check: main.yo — evaluator OK` (`atomic-after.txt`); the case pins that line
     (`stdout_keep_match`), so a passing run is not a vacuous empty stream.
3. `tests/internal/`: `check-watch`, `module-invalidation`, `mutation-summary` and `reserved-names` — the four
   files that import `src/evaluator/effects/mutation-summary.yo` or name `_MsP` / `param_mutation_mask`; each
   run in its own `yo test` call with `--parallel 1`.
