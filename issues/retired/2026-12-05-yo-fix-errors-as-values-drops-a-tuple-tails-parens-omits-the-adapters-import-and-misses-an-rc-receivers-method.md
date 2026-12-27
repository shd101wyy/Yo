# `yo fix --errors-as-values` drops a tuple tail's parentheses, omits the adapter's import, and misses a method reached through an `Rc`

**Severity:** S3 — the migration tool writes a program that fails `yo check` (shapes 1 and 2) or leaves a call unconverted with a report (shape 3); each site is easy to fix by hand, and the check or the report names it.

- Filed: 2026-12-05 by lane v84-e4b, moving the three shapes lane E-3c (ERRORS_AS_VALUES E-3c, #2275) recorded in `issues/fixed/2026-12-02-yo-fix-errors-as-values-leaves-code-after-a-converted-throw.md` when E-4b fixed that issue's own shape.
- Status: **retired with E-4d (2026-12-06), none of the shapes fixed in the tool.** E-4d converted the
  evaluator, the parser, the lexer, `src/expr.yo` and `src/types/`, the last definitions the tool had
  left; `src/fix-errors-as-values.yo`, its `--errors-as-values` and `--callers` options and its two
  cli-cases are deleted in the same PR (lane v85-e4d, branch `v0285/e4d-evaluator`). This record stays
  for the history of the conversion. E-3c fixed its sites by hand while converting `std/net`,
  `std/crypto/tls`, `std/http` and `std/url`; E-4a to E-4d fixed theirs by hand too.

## Reproducer (shape 1)

```yo
{ Exception } :: import("std/error");
{ panic } :: import("std/assert");
{ println } :: import("std/fmt");

pair :: (fn(x : i32, exn : Exception) -> Tuple(i32, i32))({
  if(x < i32(0), {
    exn.throw(dyn(Box.new(`negative`)));
  });
  (x, x)
});

main :: (fn() -> unit)({
  p := pair(i32(1), Exception(throw : (e -> panic(e.to_string()))));
  println(&p.0);
});
export(main);
```

`yo fix tmp/fixme.yo --errors-as-values` rewrites the tail to `.Ok(x, x)`, and the result fails:

```text
error[E0605]: Failed to call the type. Too many members provided. Expected 1 arguments, got 2.
  --> tuple.yo:9:3
  |
9 |   .Ok(x, x)
  |   ^
```

## The three shapes

1. **A tuple tail loses its parentheses.** A body whose value is a tuple,
   `(usize(r), from)`, becomes `.Ok(usize(r), from)`, a two-argument variant
   call (E0605 "Too many members provided"). It must be `.Ok((usize(r), from))`.
   E-3c's sites: `UdpSocket.recv_from`'s two tails, `HttpServer._accept_request`.
2. **The adapter is inserted without its import.** A converted `io.async`
   body that keeps calling a handler-style callee starts with
   `e_exn := Exception(...)`, but the module's `{ ... } :: import("../error")`
   gains only `AnyError`; `std/http/wire.yo` then failed with E0401
   (`Variable "Exception" not found`).
3. **A method reached through an `Rc` is not rewritten.** In
   `std/http/server.yo`, `e.await(listener.*.accept(e), e_bundle)` and
   `e.await(listener.*.close(e), e_bundle)` (`listener : Rc(TcpListener)`) were
   reported as "a call of a converted function the rewrite does not reach"
   instead of becoming `try(e.await(listener.*.accept(e), e))`.

## A fourth shape (E-4c-2, 2026-12-05)

4. **A template string's literal text that spells the handler's name is
   reported as a use.** `src/module-manager.yo`'s `_reject_non_unit_main`
   holds the diagnostic text `` `… (for example: exn := Exception(throw :
   ((err) -> { unwind(()); }));).` ``. The run reported "the handler is used
   inside a template string's interpolation; rewrite that use by hand"
   (`module-manager.yo:2805`), exited 1, and kept an adapter in the converted
   definition that nothing uses. `_ev_template` searches the whole raw
   template token (`_ev_names(&raw, &ctx.h_name)`) instead of only its
   `${…}` interpolations. E-4c-2 dropped the unused adapter by hand. The fix
   is to search only the interpolations; the fixture gains such a string.

## Root cause

All three are in `src/fix-errors-as-values.yo`:

1. The tail walk wraps the tail with `_ev_wrap(st, a, b, ".Ok(", ")")`; for a
   parenthesized tuple the wrapped range ends up inside the tuple's own
   parentheses, so they are lost (the output is `.Ok(x, x)`). Not traced past
   the tail walk.
2. `_ev_import_any_error` adds only `AnyError` to the import that brings
   `Exception` or `IoExn`; when that import brings only `IoExn`, the
   `Exception(...)` of an inserted adapter has no binding.
3. Not traced: the call-site matcher does not resolve a method call whose
   receiver is `rc.*` to the converted definition.

## Fix

Not fixed. A fix keeps a tuple tail's parentheses (`.Ok((a, b))`), adds
`Exception` to the pick list with the adapter, and resolves the callee through
a `.*` receiver; the `fix-errors-as-values` cli-case's fixture gains one site
of each.

## The shapes E-4d met (2026-12-06, the evaluator sweep: 679 definitions in 144 files, 32 reports)

The tool ran once over the group and once with `--callers` over the other `src/` files and
`tests/internal/` (15,765 edits in 154 files). Its output passed `yo check ./src` (272/272 with the
seed) after these hand edits; none of them is fixed in the tool, which is deleted.

5. **A call that omits a defaulted trailing parameter is reported, not rewritten.** 30 sites, each
   `<callee> (converted) is called with <n> argument(s); adapt this call by hand`, where the callee's
   last parameter is `(p : T) ?= …` and the call leaves it out. The bare `exn` argument goes and the
   call is wrapped in `try(...)` when the callee now returns a `Result`
   (`src/evaluator/calls/closure-type.yo`'s `transfer_captured_variables` and
   `validate_capture_trait_requirements`, for two). Not traced.
6. **A function-TYPE alias is invisible.** A `::` definition whose value is a function TYPE
   (`EvaluateExprRawFn` in `src/evaluator/exprs/expr.yo`, `PromoteIndexPlacesFn` and `EvaluateFnBodyFn`
   in `src/evaluator/context.yo`) has no body for the tool to see, and the dispatcher that calls
   through it keeps an `Exception` parameter and an adapter. Hand-converted: the alias's parameter
   goes, its result becomes `Result(…, AnyError)`, the dispatcher returns the call's `Result`.
7. **A catch handler the tool keeps because its own checks fail through it.** `spec_trap` in
   `src/evaluator/calls/helper.yo`'s `_eval_and_check_specialized_body` (6 uses) stays, and its
   `unwind(Option(AnyError).Some(e))` carries the error out of the helper. Hand-converted to
   `return(Option(AnyError).Some(e))` — the helper already returned `Option(AnyError)`.
8. **A tuple tail once more** (shape 1): `src/evaluator/builtins/sizeof.yo`'s `_eval_builtin_args`
    became `(.Ok(call, out))`; the seed reports E0605 at `sizeof.yo:208`. `.Ok((call, out))` by hand.
    The other 8 `.Ok(a, b)` sites the same grep finds are `UnicodeEscape.Ok(cp, consumed)` patterns,
    which are correct.
9. **A local closure named `recur` in a converted body is reported as a call that omits arguments**
   (2 of the 32 reports are this): the report names a local, not the definition's own `recur(...)`
   call (which the tool handles, E-4a). Nothing to edit.
10. **The adapters a second pass would drop.** 25 definitions converted "with the adapter"; once the
    `--callers` pass turned their callers into `try(...)`, 22 of those adapters had no use left and
    were deleted by hand (`tools/drop_adapters.py`: a binding `h := Exception(throw : (err ->
    unwind(.Err(err))));` with no later use of `h` in its definition). A run of the tool over the
    same paths a second time, or a final sweep in the tool, would have removed them.
11. **A comment that outlives its handler.** The seed-window note "A block, not a bare `e -> unwind(...)`
    body: a seed before v0.2.73 releases a bare body's parameter …" stayed above five `match(…)`s
    whose handler the tool had just removed (`src/evaluator/calls/function.yo` twice, `calls/helper.yo`
    twice, `values/impl.yo` once). Cosmetic; about 180 comments that described a handler, a
    capture-free `->` body or an `unwind` that their file no longer has were rewritten by hand in E-4d.
12. **A `throw` inside an `if` arm turns the enclosing block's tail into dead code the tool leaves.**
    `src/evaluator/types/trait.yo`'s `_parse_trait_where_clauses` had a `match` arm
    `{ if(c, { …; continue; }, { exn.throw(x); }); new_expr_info(…) }`. The tool rewrote the arm's
    `throw` as `return(.Err(x))`, so the `if` exited on every path and the tail value that gave the
    arm its type was never evaluated: `yo check ./src` passed, `yo compile --skip-c-compiler` exited
    0, and the emitted C voided the whole function with an abort stub (the seed's own defect,
    `issues/fixed/2026-12-06-a-match-arm-block-whose-last-statement-diverges-leaves-its-tail-unevaluated-and-codegen-voids-the-function.md`).
    E-4d's stage-1 C compile would have failed on it. Fixed by hand: the two exits before the `match`.
    E-4b's rule ("the dead statements after a throw go", shape `issues/fixed/2026-12-02-…`) looked at
    the throw's own block only.
