# After E-4d a seed-built compiler accepts invalid programs: 18 of its checks are compiled out

**Severity:** S1 — a stage-1 compiler built from E-4d's tree accepts programs the base rejects: a
write through a `&` borrow (E0908), a closure that captures a `ctl`-typed value, and 16 more
checks listed below. Their code is not generated, so nothing in the compiler runs them. The
cause is pinned: E-4d's conversion spells each of those checks as the unit-typed argument of
`.Ok(...)` (`.Ok(try(f(...)))`), and the codegen of every current compiler — the v0.2.84 seed
and the tree's own — does not generate a unit-typed enum-constructor argument
(`issues/fixed/2026-12-07-a-unit-typed-enum-constructor-argument-is-not-generated.md`). It is not a
dropped `.Err`: the check never starts.

- Filed: 2026-12-07 by lane v85-e4d (ERRORS_AS_VALUES E-4d), while running the language files
  with the stage 1 built from E-4d's tree.
- **Status: FIXED (2026-12-07)** by lane v85-e4d-final (branch `v0285/e4d-final`, E-4d merged onto
  round B of v0.2.85): the tree spells no `unit`-typed enum-constructor argument, so a seed-built
  stage 1 runs every check (`## Fix`). A complete scan found 38 sites, not 18. The codegen defect
  itself is fixed in the tree as well
  (`issues/fixed/2026-12-07-a-unit-typed-enum-constructor-argument-is-not-generated.md`).
- This doc was first written the same morning as an S2 ("a `comptime_expect_error` trial no
  longer observes an error raised in a function body's definition-time evaluation"). That was a
  guess from the two red test files, and it was wrong; the diagnosis below replaced it. The
  file keeps its name so earlier references resolve.

## Reproducers (plain programs; `yo check <file> --std-path ./std`)

The base is the stage-1 binary of `b2210dac9` (its `src/` is the base commit's). The head is
the stage-1 binary of E-4d's tree at `5fe902812`, whose `src/` is the pushed tip's. The seed
is the published yo 0.2.84. Below, `<file>` is the reproducer's name.

| Reproducer (`issues/repros/…`)                                                                         | Base | Head | Seed |
| ------------------------------------------------------------------------------------------------------ | ---- | ---- | ---- |
| `2026-12-07-after-e-4d-a-write-through-a-read-only-projection-binding-is-accepted.yo`                   | rc 1 | rc 0 | rc 1 |
| `2026-12-07-after-e-4d-a-closure-that-captures-a-ctl-typed-value-is-accepted.yo`                        | rc 1 | rc 0 | rc 1 |

The seed rejects both, so what is broken is a compiler built FROM THIS TREE, not what the
published compiler does to these two programs.

### 1. A write through a `&` projection binding

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

Trio :: struct(a : i32, b : i32, c : i32);
impl(
  Trio,
  Index(usize)(
    Output : i32,
    index : (fn(self : &Self, idx : usize) -> &Self.Output)(
      cond(
        (idx == usize(0)) => &self.a,
        (idx == usize(1)) => &self.b,
        true => &self.c
      )
    )
  )
);
bad :: (fn() -> unit)({
  t := Trio(a : i32(5), b : i32(6), c : i32(7));
  r := t.index(usize(0));
  r.* = i32(1);
});
main :: (fn() -> unit)({
  println(String.from("ok"));
});
export(main);
```

The base rejects it:

```text
error[E0908]: Cannot assign to `r`: `r` is a `&` borrow, which is read-only.
   --> <file>:25:3
   |
25 |   r.* = i32(1);
   |   ^
help: declare it `r := &mut ...` to write through it, or copy the value into a local (`v := r;`) and write the copy
help: run `yo explain E0908` for more information

note: `r` is declared `r := &...` here:
   --> <file>:24:3
   |
24 |   r := t.index(usize(0));
   |   ^
yo: error: check: 1 file(s) failed evaluator coverage
```

The head answers `check: … — evaluator OK`, rc 0. Variants (`r := &t.a; r.* = i32(1);`, the same
inside `main`, a read `x := r.*;` before the write, the body alone with `r` a parameter) split
the same way: every write through a local `&` binding is accepted by the head, and only the
parameter form `bad :: (fn(r : &i32) -> unit)({ r.* = i32(1); });` is still rejected (it never
reaches the lost check).

### 2. A closure that captures a `ctl`-typed value

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

Raise :: (ctl(msg : &String) -> i32);
apply :: (fn(generic(T : Type), f : &Impl(Fn() -> T)) -> T)(f());
bad :: (fn() -> i32)({
  (raise : Raise) = (
    msg -> {
      unwind(i32(0));
    }
  );
  return(apply(() => raise(`captured`)));
});
main :: (fn() -> unit)({
  println(&i32(0));
});
export(main);
```

The base rejects it:

```text
error: Closures cannot capture a value of control-bound type. The captured value `raise` has type `ctl(msg : &String) -> i32` which transitively contains a `ctl(...) -> ret` function. Closures can escape their enclosing frame, taking the captured control function with them — which would unwind to a dead install frame.

Pass `raise` as a regular function parameter instead of capturing it in a closure.
   --> <file>:16:22
   |
16 |   return(apply(() => raise(`captured`)));
   |                      ^^^^^
yo: error: check: 1 file(s) failed evaluator coverage
```

The head answers rc 0.

## The tests that cover both

- `tests/index.test.yo`, "V2b: a projection yields another projection's result" (the
  `comptime_expect_error` at line 1131): the batch does not compile under the head —
  `error: "is a `&` borrow, which is read-only"`, which is the builtin's report when its trial
  saw no error. 0 of 85 tests run; the base passes 85.
- `tests/algebraic-effects.test.yo`, "ctl rule 4: closure cannot capture a ctl-typed value":
  `error: Expected compile error, but the expression was evaluated successfully`. 0 of 89 run;
  the base passes 89.

These were the only two red files of the 15 language files run with the head.

## Cause (pinned, 2026-12-07 14:35-14:41)

The base spells the two checks as a statement in unit position; E-4d's conversion wraps the
tail in `.Ok(...)`:

```yo ignore
// base (utils.yo, local_borrow_require_writable)
    .Some(info) => if(root_read_only, {
      …
      raise_flow_violation(with_code(…), ctx, exn);
    }),
    .None => ()
// head
    .Some(info) => .Ok(
      if(root_read_only, {
        …
        try(raise_flow_violation(with_code(…), ctx));
      })
    ),
    .None => .Ok(())
```

```yo ignore
// base (anonymous-function.yo)
_raise_capture_rejection :: (fn(ctx : &EvalContext, exn : Exception, capture_tok : &Token, msg : &String) -> unit)(raise_flow_violation(format_error_message(capture_tok, msg), ctx, exn));
// head
_raise_capture_rejection :: (fn(ctx : &EvalContext, capture_tok : &Token, msg : &String) -> Result(unit, AnyError))(.Ok(try(raise_flow_violation(format_error_message(capture_tok, msg), ctx))));
```

The argument of `.Ok(...)` has type `unit`, and `_generate_runtime_enum_construct`
(`src/codegen/exprs/other-fn-call.yo:1663-1664`) does not generate it. The C of the head's
stage-1 build shows both functions without their check. `_raise_capture_rejection`, whole:

```c
static inline __yo_t_3003872069015257015 yo_id_2163390821819138272000000(__yo_t_263094291668069733 __yo_v_ctx, __yo_t_8093538855584437715 __yo_v_capture_tok, __yo_t_7501528665501035026 __yo_v_msg) {
  __yo_t_3003872069015257015 _file____home_temp_102389952999530073390 = (__yo_t_3003872069015257015){ .tag = __YO_T_3003872069015257015_OK };
  return _file____home_temp_102389952999530073390;
}
```

and `local_borrow_require_writable`'s `.Some(info)` arm: `info` is bound, `.Ok` is built, the
fields of `info` are dropped, the arm returns — no `if(root_read_only, …)` and no call to
`raise_flow_violation`.

How reproducer 1 reaches that function was traced under gdb on the head before the cause was
found, and it is as in the base: `r := t.index(usize(0))` runs `_bind_projection_result`; the
outer `evaluate_assignment` rewrites `r.* = i32(1)` into `r = i32(1)` and evaluates it raw; the
nested `evaluate_assignment` finds `r` is a reference binding, and at
`src/evaluator/exprs/assignment.yo:3328` calls `local_borrow_require_writable(&lb_target,
local_borrow_root_is_shared_reference(&lb_target, &env), …)`, the site that raised the base's
message. In the head that function cannot raise, whatever its arguments.

The seed alone shows the same on a program without the compiler: the reproducer of the
codegen issue prints `side` once where it should three times, and `.Ok(try(boom()))` with
`boom :: (fn() -> Result(unit, i32))(.Err(i32(1)))` yields `.Ok`.

## The 18 sites (as filed; the complete list of 38 is under `## Fix`)

Each `.Ok(…)` below has an argument of type `unit` in `src/` at the pushed tip, found by
resolving the callee's declaration by name (a method with several declarations could hide
one):

| File (under `src/evaluator/`)                | Line | The call that is the argument          |
| -------------------------------------------- | ---- | -------------------------------------- |
| `utils.yo`                                   | 2082 | `_bare_callable_into_dyn_fn(…)`        |
| `utils.yo`                                   | 2173 | `raise_flow_violation(…)`              |
| `utils.yo`                                   | 2768 | `capture_freeze_access(…)`             |
| `utils.yo`                                   | 2848 | `capture_freeze_access_at(…)`          |
| `utils.yo`                                   | 2852 | `raise_capture_freeze_conflict(…)`     |
| `utils.yo`                                   | 9175 | `local_borrow_note_await(…)`           |
| `utils.yo`                                   | 9176 | `local_borrow_note_call(…)`            |
| `utils.yo`                                   | 13567 | `raise_flow_violation(…)`             |
| `utils/closure.yo`                           | 175  | `raise_flow_violation(…)`              |
| `exprs/assignment.yo`                        | 446  | `raise_flow_violation(…)`              |
| `values/anonymous-function.yo`               | 345  | `_reject_old_closure_param_list(…)`    |
| `values/anonymous-function.yo`               | 348  | `_reject_old_closure_param(…)`        |
| `values/anonymous-function.yo`               | 781  | `raise_flow_violation(…)`              |
| `values/anonymous-function.yo`               | 966  | `_raise_capture_rejection(…)`          |
| `calls/function.yo`                          | 978  | `_reject_explicit_ref_receiver_slot_of(…)` |
| `types/function.yo`                          | 2348 | `reject_old_mode_spelling(…)`          |
| `utils.yo` (`local_borrow_require_writable`) | 8210 | `.Ok(if(root_read_only, { … }))`       |
| `types/function.yo` (`reject_annotation_naming_its_binding`) | 1370 | `.Ok(if(…, try(…)))` |

Not every one was traced to an accepted program: the first reproducer is the line-8210 site
and the second the line-781 site (the capture check calls `_raise_capture_rejection` directly);
the other 16 are lost by the same rule and were not each run.

## Own-frame throw check (the constraint the coordinator set for E-4d, 2026-12-07 13:08)

Clean. 271 `.yo` files under `src/` were scanned with comments and string literals removed: no
`Exception(…)`, `Exn(…)` or `ResumableException(…)` construction, no `throw :` field, no
`.throw(` in code (the two textual hits are prose inside a multi-line string in
`src/main.yo`), and `spec_trap` does not exist in this tree. Nothing in the converted tree
binds a handler or throws, so no site answers by a throw to a handler bound in its own frame.

## Fix

The tree must be right under the v0.2.84 seed, which builds v0.2.85's stage 1 and still has the
codegen defect, so no `.Ok(…)` or `.Some(…)` in `src/` takes an argument of type `unit`:

- `.Ok(try(f(…)))` where `f` returns `Result(unit, AnyError)` (the enclosing function's result type)
  is `f(…)`: the same value, and no enum is built.
- `.Ok(if(c, { … }))` is `{ if(c, { … }); .Ok(()) }`: the `if` runs as a statement.

The filed table's two scans (callees resolved on one line; `grep '\.Ok\(\s*if\('`) missed 20 sites: four
calls and every `.Ok(` whose `if(` starts on the next line. The complete scan reads every `.Ok(`/`Some(`
argument in `src/` with comments and strings blanked, resolves each callee's result type over its
whole (multi-line) header, and lists every argument that is an `if`/`cond`/`match`/`while`/`for`/block
or an assignment for review. 38 sites:

| File (under `src/`) | Definition | Respelling |
| --- | --- | --- |
| `evaluator/async/await-analysis.yo` | `reject_fn_pointer_future_result` | `.Ok(try(raise_erased_future_result(…)))` → `raise_erased_future_result(…)` |
| `evaluator/calls/function.yo` | `_reject_explicit_ref_receiver_slot` | `.Ok(try(_reject_explicit_ref_receiver_slot_of(…)))` → `_reject_explicit_ref_receiver_slot_of(…)` |
| `evaluator/calls/function.yo` | `_reject_lent_place_conflict` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/calls/function.yo` | `_check_lent_place_untouched_after` | `.Ok(try(_check_lent_place_struct_untouched_after(…)))` → `_check_lent_place_struct_untouched_after(…)` |
| `evaluator/calls/function.yo` | `_reject_value_loan_access` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/calls/function.yo` | `_reject_cell_lend_to_future` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/exprs/assignment.yo` | `reject_write_through_shared_borrow_param` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/types/dyn.yo` | `_reject_dyn_future_result` | `.Ok(try(raise_erased_future_result(…)))` → `raise_erased_future_result(…)` |
| `evaluator/types/function.yo` | `_reject_old_param_mode` | `.Ok(try(reject_old_mode_spelling(…)))` → `reject_old_mode_spelling(…)` |
| `evaluator/utils.yo` | `reject_closure_literal_into_dyn_fn` | `.Ok(try(_bare_callable_into_dyn_fn(…)))` → `_bare_callable_into_dyn_fn(…)` |
| `evaluator/utils.yo` | `reject_scoped_handle_escape` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/utils.yo` | `check_capture_freeze_access` | `.Ok(try(capture_freeze_access(…)))` → `capture_freeze_access(…)` |
| `evaluator/utils.yo` | `capture_freeze_access` | `.Ok(try(capture_freeze_access_at(…)))` → `capture_freeze_access_at(…)` |
| `evaluator/utils.yo` | `capture_freeze_access_at` | `.Ok(try(raise_capture_freeze_conflict(…)))` → `raise_capture_freeze_conflict(…)` |
| `evaluator/utils.yo` | `local_borrow_note_runtime_call` | `.Ok(try(local_borrow_note_await(…)))` → `local_borrow_note_await(…)` |
| `evaluator/utils.yo` | `local_borrow_note_runtime_call` | `.Ok(try(local_borrow_note_call(…)))` → `local_borrow_note_call(…)` |
| `evaluator/utils.yo` | `_raise_capture_state_local` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/utils/closure.yo` | `_raise_capture_trait_violation` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/values/anonymous-function.yo` | `_reject_old_closure_params` | `.Ok(try(_reject_old_closure_param_list(…)))` → `_reject_old_closure_param_list(…)` |
| `evaluator/values/anonymous-function.yo` | `_reject_old_closure_params` | `.Ok(try(_reject_old_closure_param(…)))` → `_reject_old_closure_param(…)` |
| `evaluator/values/anonymous-function.yo` | `_raise_capture_rejection` | `.Ok(try(raise_flow_violation(…)))` → `raise_flow_violation(…)` |
| `evaluator/values/anonymous-function.yo` | `_cap_list_error` | `.Ok(try(_raise_capture_rejection(…)))` → `_raise_capture_rejection(…)` |
| `evaluator/calls/function.yo` | `_reject_origin_carrying_value` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/exprs/assignment.yo` | `_join_through_mut_self_lend` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/exprs/begin.yo` | `_drop_unused_old_value_now` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/exprs/begin.yo` | `_reject_brace_block_for_struct` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/exprs/dispatch.yo` | `_check_evaluator_deadline` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/exprs/property-access.yo` | `_reject_origin_carrying_unit_variant` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/trait-checking.yo` | `validate_type_availability` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/types/function.yo` | `reject_annotation_naming_its_binding` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/utils.yo` | `access_move` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/utils.yo` | `access_expr` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/utils.yo` | `reject_malformed_mut_marker` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/utils.yo` | `local_borrow_access_expr` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/utils.yo` | `local_borrow_require_writable` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `evaluator/utils.yo` | `local_borrow_write_expr` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `parser.yo` | `reject_double_borrow_sigil` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |
| `types/utils.yo` | `reject_origin_carrying_signature` | `.Ok(if(…))` → `{ if(…); .Ok(()) }` |

After: 0 calls to a `-> unit` / `-> Result(unit, _)` function as a constructor argument, 0 `.Ok(if(`
on one line or two; the 98 remaining `if`/`cond`/`match` arguments each yield a value (93 are in the
base, 5 were read). `.github/instructions/yo-design.instructions.md` states the rule until a seed
carries the codegen fix.

## Verification

Stage 1 built from `50cf6fed4` (the respelled tree on round B) by the v0.2.84 seed:

- The two reproducers: `yo check <file> --std-path ./std` rc 1 with the expected diagnostic (E0908; the
  `ctl`-capture rejection), as with the base's stage 1 and the seed; the stage 1 of `5fe902812` gave rc 0.
- `tests/index.test.yo` 85 passed, `tests/algebraic-effects.test.yo` 89 passed (0 of 85 and 0 of 89 ran
  with the stage 1 of `5fe902812`), `tests/unit-value-side-effects.test.yo` 14 passed.
- 51 language files, one `yo test <file> --parallel 1` each, all rc 0 (2017 tests), among them the files
  whose expected errors come from the respelled checks (`borrow-spelling`, `closure-capture-list`,
  `deref-explicit`, `fn-mut`, `local-borrows`, `parameter-modes`, `shared-borrow-write`, `async-await`,
  `async/box-future`, `origins/*`, `generators/model-corpus`); 54 cli cases with evaluator or parser
  diagnostics (`compile-timeout`, which needs the deadline check, among them): 54 PASS.
- The scan above: 0 sites left.
