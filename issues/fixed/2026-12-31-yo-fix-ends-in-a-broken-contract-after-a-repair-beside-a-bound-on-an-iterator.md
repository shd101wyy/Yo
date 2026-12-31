# `yo fix` ends in a broken contract after a repair in a file with closures over an iterator

**Severity:** S2

`yo fix` applies its first repair, evaluates the file again and ends with SIGABRT in some runs. The repairs after the first are not made. The language server and `check --watch` evaluate a module again in the same way.

## Reproducer

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  n := xs.iter().map(v => (v.* * i32(10))).filter(v => (v.* > i32(10))).count();
  assert(n == usize(0), "n");
});
probe_value :: i32(3);
probe_use :: (fn() -> i32)(probe_valeu);
export(main);
```

`yo fix main.yo`, in some runs (v0.2.97 too):

```
fix: main.yo:10:28: rename to "probe_value"
ensures failed: match(&sig, .Some(f) => is_function_type(f), .None => true) (at src/evaluator/values/impl.yo:2037:52)
```

## Root cause

`mm_invalidate_document` drops the types of the module's functions (`purge_function_value_tables`), and left the tables that lead from a capture struct to its closure (`g_closure_capture_info`, `g_closures_of_record`, `g_closure_capture_by_source`). `find_closure_fid_by_capture_struct_id` then answered with a closure of the dropped evaluation, and `get_func_type` gives `unit` for a function that has no type.

## Fix

`purge_function_value_tables` forgets the closure's capture struct with its type (`_forget_captures_of`, `src/function-value.yo`).

Test: `tests/cli-cases/fix-evaluates-closures-and-instances-again`.
