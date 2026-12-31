# A union field of a struct, tuple or array type is rejected as "not a runtime type"

**Severity:** S3. A valid program is refused with a message that is not true.

- Filed: 2026-12-25 by the LLVM layout lane. Status: open.

## Reproducer

```yo ignore
P :: struct(a : u8, b : u8);
U :: union(i : i32, p : P);
```

```text
error: Union type fields must be runtime types.
  --> repro.yo:2:20
  |
2 | U :: union(i : i32, p : P);
  |                       ^
```

`union(i : i32, xs : Array(u8, 9))` and a tuple field fail the same way.

## Root cause

`evaluate_union_type` (`src/evaluator/types/union.yo`) asks `type_implements_runtime` (`src/types/utils.yo`), which
knows the scalar tags only and answers `false` for every type it leaves undecided ("Phase 3 will consult the `Runtime`
trait in `env`"). The environment-aware answer exists for struct and enum fields.

## Note for the fix

Once a union can hold an aggregate, its size is its largest member rounded up to its alignment
(`union(i : i64, xs : Array(u8, 9))` is 16 bytes in C). `get_size_of_type`'s `.Union` arm (`src/types/utils.yo`) returns
the largest member unrounded, which no accepted union can show today. `src/layout/layout.yo` rounds, and
`YO_LAYOUT_CHECK` asserts the evaluator's number beside it.
