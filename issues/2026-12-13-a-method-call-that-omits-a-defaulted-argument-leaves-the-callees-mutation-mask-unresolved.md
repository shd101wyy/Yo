# A method call that omits a defaulted argument leaves the callee's mutation mask unresolved

**Severity:** S2 — the omitted-argument call makes the callee's `ParamMutationMask` `all`, so the
`YO_AUDIT_INOUT_BORROW` listing reports `[inout-borrow-unresolved]` where it used to report the resolved
`[inout-borrow]`, and `param_mutation_mask_hits` then matches EVERY parameter: the atomic-hop rejection in
`src/evaluator/exprs/assignment.yo` can refuse a valid program because the callee never writes the parameter
the caller passes (valid program wrongly rejected, bounded to that diagnostic).

**Status:** open. Found 2026-12-13 while gating lane `v0289/c6b` (C6 Generation B, #2403): its prelude edit
gives `Option.unwrap`/`Result.unwrap` a trailing `(loc : SourceLocation) ?= caller_location()` parameter, and
`std/collections/deque.yo`'s `push_back` dot-calls `self._buf.unwrap()`, which turned
`[inout-borrow] main.yo:15:3` into `[inout-borrow-unresolved] main.yo:15:3` in
`tests/cli-cases/audit-inout-borrow-lists-collection-writes`. It is NOT a defect of that lane: the reproducer
below reproduces on develop's own stage-2 binary (`913dfa6b2`), and a defaulted parameter on a user type's
own method is enough. The lane does not fix it (its brief forbids `src/` edits); the red case is reported to
the coordinator, not re-recorded.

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
keep it and it prints `[inout-borrow-unresolved]`. Supplying the argument (`self.add(source_location())`)
restores `[inout-borrow]`.

## Output (verbatim)

Develop's own stage-2, `~/Workspace/Yo-wt/lh2rss-bins/r48997670963/yo-stage2-bin` (stage 2 of `913dfa6b2`),
`--std-path` at a tree whose std is this lane's — the reproducer depends on no std code, so the std tree does
not matter here:

```
$ YO_AUDIT_INOUT_BORROW=1 /home/yiyiwang/Workspace/Yo-wt/lh2rss-bins/r48997670963/yo-stage2-bin check repro.yo --std-path /home/yiyiwang/Workspace/Yo-wt/v89-c6b/std
[inout-borrow-unresolved] repro.yo:18:3 h -> yo_id_1409688527801055748000000 (h: a `&T` parameter, H)
check: …
check: repro.yo — evaluator OK
rc=0
```

The lane's stage-1 (`yo-s1b`, built from `f52c3da98`) prints the same line, rc=0.

The control: with `add`'s signature `(fn(self : &mut Self) -> unit)` and the same body, develop's stage-2
prints `[inout-borrow] …:18:3 h -> … (h: a `&T` parameter, H)`, rc=0.

## Root cause

`_MsP.argv` (`src/evaluator/effects/mutation-summary.yo:1203`) maps a call's arguments into the callee's
parameter order. Its three arms do not cover a DOT call that supplies fewer arguments than the callee has
parameters:

- `:1222` — `args.len() == labels_len` (every parameter supplied) — no;
- `:1230` — `args.len() + 1 == labels_len` AND `ast_expr_is_fn_call_of(func_expr, BF_DOT, …)`: the receiver
  is prepended. This is the arm for `h.touch()` (one parameter `self`, zero explicit args), and it is why
  the control works: `touch` has no defaulted parameter, so `labels_len` is 1 and `0 + 1 == 1` holds;
- `:1258` — `args.len() < labels_len` AND **NOT** `BF_DOT`: the plain-call fallback that binds the given
  arguments to the leading parameters and leaves the omitted defaulted positions absent. A dot-call is
  explicitly refused here.

With `add(self, loc ?= …)`, a dot-call `self.add()` has 0 explicit args and `labels_len == 2`, so
`:1230`'s `(0 + 1) == 2` is false and `:1258` refuses `BF_DOT`; `argv` returns `None`. The caller of `argv`
takes `None` as "the arity does not line up" and calls `_MsP.taint_all_args`, which roots every argument
(the receiver included), so the analysis of `add` — and hence of `touch`, its caller — settles on `mask.all
= true` (`:1332`'s fixpoint path, and the `-unresolved` tag at
`src/evaluator/exprs/assignment.yo:1711` reads exactly that bit).

The general shape: any dot-called method with a trailing `?=` parameter, called without it, degrades every
caller's mask to `all`. `Option.unwrap`/`Result.unwrap`/`expect` are such methods after C6 Generation B, so
the effect became visible in std's own methods (`Deque.push_back`'s `self._buf.unwrap()`).

## Impact

- Under `YO_AUDIT_INOUT_BORROW=1`, a listed row reads `-unresolved` instead of its resolved tag; that is the
  observable symptom and the policy audit's signal for a resolved mask is lost in every affected module.
- With the mask `all`, `param_mutation_mask_hits` (`:474`) returns true for every parameter index, so the
  atomic-hop rejection in `src/evaluator/exprs/assignment.yo` (`:1892`, the `E_WRITE_THROUGH_BORROW` path)
  can reject a safe program whose callee does not write the parameter the caller passes. That is the
  user-visible risk behind the audit tag; the reproducer above exercises only the listing side.

## Fix direction

Give `_MsP.argv` the missing arm for a dot-call: prepend the receiver and bind the explicit arguments to the
leading parameters when `args.len() + 1 < labels_len`, leaving the omitted trailing defaults absent exactly
as the plain-call fallback (`:1258`) already does — provided the omitted positions are `?=` parameters
(a callee with a required trailing parameter is a real arity error and should keep tainting). The default is
the callee's own value and cannot name the caller's storage; the existing comment at `:1254` states the rule
the dot-call arm is missing.

## Test (to write with the fix)

A cli-case in the shape of `tests/cli-cases/audit-inout-borrow-lists-collection-writes` — a by-value
parameter write through a callee that dot-calls a method with a trailing `?=` parameter, asserting the
resolved `[inout-borrow]` tag — plus the same program with an explicit `loc` argument as the control. Not
added here: this branch does not fix the defect.
