# A struct DAG hangs `yo check` once the program has a borrow capture

**Severity:** S2 — a valid program whose structs share field types many levels deep never finishes checking; v0.2.92 takes seconds

**Status: FIXED** (v0.2.93). Found 2026-12-24 while `yo fix --unsafe-wraps` ran over `tests/cli-cases`. Not in v0.2.92; in develop since 32667547e0.

## Reproducer

```yo
apply :: (fn(f : Impl(Fn(x : i32) -> i32), x : i32) -> i32)(f(x));
with_borrow :: (fn(y : i32) -> i32)(apply({ r : &y }(x : i32) => (x + r.*), i32(1)));
S0 :: struct(x : i32);
S1 :: struct(a : S0, b : S0);
S2 :: struct(a : S1, b : S1);
```

and so on to `S64 :: struct(a : S63, b : S63);` (the structs of `tests/cli-cases/deep-struct-dag-defines-fast`). `yo check` with v0.2.92 answers in 6 s; the current compiler does not answer in 40 s. Without the closure it does. Any imported module with a borrow capture is enough: `yo check a.yo tests/cli-cases/deep-struct-dag-defines-fast/fixture/main.yo`, where `a.yo` imports `std/fmt`, hangs too.

## Root cause

`_pointee_second_class_inner` (`src/types/utils.yo`) visits a type once per path, not once per type. `type_pointee_second_class` skips it until the program has a borrow capture, and `struct(...)` calls it for every field. Its depth bound was 8, which hid the 2^depth cost; 32667547e0 raised it to `TYPE_WALK_MAX_DEPTH` (1024) without giving it the `seen` set that `_holds_scoped_inner` has.

Three more field walks whose bound went up with it had the same shape: `_collect_type_borrows_inner` (every caller of `collect_type_borrows` and `type_is_second_class`), `_holds_dyn_by_value_inner`, and `_gens_held_by` (`src/evaluator/builtins/gen.yo`). `_opaque_result_ids` walks type arguments and tuple fields, once per path too.

A fifth cause is old: v0.2.92 hangs as well when the DAG holds a type with a recursive component (`S0 :: struct(x : Option(JoinHandle(i32)))`; depth 20 takes 16 s, depth 22 over 30 s). The type universe's walk (`_universe_of`, `src/types/hierarchy.yo`) memoizes each type, except when its cycle guard fired below it, and that flag went up to every type above the cycle. The guard also compared names, and the type under definition and every anonymous type (a generic struct's instance) are named "", so it fired where there was no cycle. None of the DAG was memoized.

## Fix

`first_type_visit` (`src/types/utils.yo`): the walks keep the type objects they have met, sorted by address, and enter each once. The key is the type object, not its nominal id, because instances of one generic type can share an id and each must be entered. The universe's walk now knows a struct or an enum by its id, and records where on the path the guard cut: a cut inside a type's own subtree does not depend on the path to the type, so its result is memoized.

Tests: `tests/cli-cases/deep-struct-dag-with-borrows-checks-fast` (a borrow capture, an origin, a future, an opaque result), and `tests/origins/unsound/inst2-origin-second-instance-*` (the borrow is in the second instance of a generic struct only).
