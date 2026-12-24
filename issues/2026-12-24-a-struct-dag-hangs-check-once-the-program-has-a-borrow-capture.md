# A struct DAG hangs `yo check` once the program has a borrow capture

**Severity:** S2 — a valid program whose structs share field types many levels deep never finishes checking; v0.2.92 takes seconds

**Status: OPEN.** Found 2026-12-24 while `yo fix --unsafe-wraps` ran over `tests/cli-cases`. Not in v0.2.92; in develop since 32667547e0.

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

## Fix

Pass a `seen` list of nominal ids, as the walks beside it do. Check the other walks whose bound went up in the same commit and that carry no `seen`: `_future_origin_names_inner`, `_collect_type_borrows_inner`, `_opaque_result_ids`. Test: `deep-struct-dag-defines-fast` with a borrow capture in the file.
