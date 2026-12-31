# An explicit type argument rebinds a member's binder that has the name of the impl's: `A` is `bool` in the body while `self` is `&W(i64)`

**Severity:** S1 — a program that type-checks computes a wrong value (`size_of(A)`), with no Yo diagnostic.

**Status:** FIXED 2026-12-25 on `v0295/member-binder-shadow` (E0412, E0601). Regression tests: the cli cases
`a-type-parameter-that-takes-a-name-in-scope-is-e0412` and `a-written-type-argument-is-never-dropped`.

- Filed: 2026-12-25, found by rule V4 of the lowered bodies' validator (`src/yir/validate.yo`) over `tests/higher-kinded-types.test.yo`.
- Affects: develop `ca5ff5db39` (run). 

## Reproducer

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(A : Type),
  W(A),
  sizes : (fn(generic(A : Type, B : Type), self : &W(A), f : (fn(a : &A) -> B)) -> (r : usize))({
    self;
    f;
    (size_of(A) * usize(100)) + size_of(B)
  })
);
main :: (fn() -> unit)({
  w := W(i64)(v : i64(1));
  println(`${w.sizes((fn(a : &i64) -> bool)(a.* > i64(0)))}`);
  println(`${w.sizes(generic(bool), (fn(a : &i64) -> bool)(a.* > i64(0)))}`);
});
export(main);
```

It prints `801` and then `101`. Both calls have `self : &W(i64)`, so `size_of(A)` is 8 in both.

Written type arguments pair with the binders by position. For a member, what the receiver fixes was then written over
the pair without a word, unless the binder had the impl's name:

| Call | Result until v0.2.94 |
| --- | --- |
| the member above, `w.sizes(generic(bool), f)` | `A := bool`, no diagnostic |
| `other : fn(generic(C, B), self : &W(C), b : B)`, `w.other(generic(u8, bool), true)` | `C := i64`, the `u8` dropped |
| a free function, `free(generic(u8, bool), &w, true)` | E0601 |
| `free(generic(i64, bool, u8), &w, true)`, a third argument for two binders | the `u8` dropped |
| `plain(generic(bool), i32(1))`, a function with no binder | the `bool` dropped |
| `free(generic(w), &w, true)`, a value where a type stands | dropped |
| `nv : fn(generic(N : usize), a : &[i32 ; N])`, `nv(generic(usize(5)), &arr)` with two elements | `N := 5`, no diagnostic: the body reads past the array |

## Root cause

`try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`) binds each written argument in the callee's
environment (Step 6) and evaluates the receiver and the arguments after it. A binder that the receiver's type mentions
is bound again from there, last binding wins, and nothing compared the two. A member's binder with the name of the
impl's does not occur in the instance's parameter types: the impl's `A` is replaced in them by name, so nothing bound
the member's `A` again and the written argument stayed. The free-function path (`_funcval_bind_foralls`) compared types,
but not array lengths, and neither path counted the arguments.

## Fix

- Written arguments pair by position, for a member as for a function, and `_` infers one. `evaluate_written_type_args`
  evaluates them for both paths: one too many is E0603, a value where a type stands E0605. A written argument that
  disagrees with the binder's final type or length is E0601, and the help writes the call with `_` in its place.
- A `generic(...)` binder with the name of a type parameter in scope is E0412 (`check_type_binder_names`,
  `src/expr-traversal.yo`), judged on the module's syntax.

`tests/higher-kinded-types.test.yo` wrote `x.fmap(generic(bool), ...)` for the second binder; it now writes
`generic(_, bool)`.
