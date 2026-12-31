# `size_of(Array(T, 0))` is 0 on the MSVC ABI, where the C object has 4 bytes

**Severity:** S1 on Windows, none elsewhere. A block for a value that holds an `Array(T, 0)` alone is allocated for 0
bytes and written with 4.

- Filed and fixed: 2026-12-25 by the LLVM layout lane, found while writing the layout engine (`src/layout/`).
- Regression test: `tests/internal/layout.test.yo`, "a zero-length array takes no room, and 4 bytes on the MSVC ABI",
  and `tests/layout/corpus.yo` compiled with `YO_LAYOUT_CHECK`, which asserts the evaluator's number in C. The Windows
  leg is where the second one can fail.

## Root cause

`Array(T, 0)` is emitted as `typedef struct { T data[0]; } …;`. An aggregate whose members take no room is 0 bytes on
the GNU ABIs and 4 on the MSVC ABI, with its alignment kept: clang 21 gives `struct { int64_t data[0]; }` size 4 and
alignment 8 for `x86_64-pc-windows-msvc`. The same rule was found for the empty union
(`issues/fixed/empty-enum-data-union-is-4-bytes-on-msvc.md`); a zero-length array still multiplied the element's size by
0.

## Fix

`get_size_of_type` (`src/types/utils.yo`) answers 4 bytes for `Array(T, 0)` on the MSVC ABI, and the layout engine has
the rule for every aggregate (`ScalarTable.empty_aggregate`).

## Known limit

An array OF such arrays (`Array(Array(i64, 0), 3)`) does not compile on the MSVC ABI: "size of array element (4 bytes)
isn't a multiple of its alignment (8 bytes)".
