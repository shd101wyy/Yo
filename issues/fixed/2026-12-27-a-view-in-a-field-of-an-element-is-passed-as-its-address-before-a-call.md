# A view in a field of an element is passed as its address before a call

**Severity:** S2: a right program does not compile (an error of the C compiler). Not in a release: it came with the
operand order of v0295/join3 (1fb92bb962), and v0.2.94 compiles the program.

**Status:** FIXED (v0.2.95). Test: `tests/operand-order.test.yo`, "a view in a field of an element is the operand
before a call".

Found on 2026-12-27 by lane loans-solve: `tests/internal/yir-validator.test.yo` did not compile on the merge with join3.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
Case :: struct(name : &(str, static), n : i32);
named :: (fn(n : i32) -> &(str, static))(if(n > i32(0), "one", "two"));
main :: (fn() -> unit)({
  mut(cases) := ArrayList(Case).new();
  cases.push(Case(name : "one", n : i32(1)));
  println(cases(usize(0)).name == named(i32(1)));
});
export(main);
```

```text
error: used type '__yo_str' where arithmetic or pointer type is required
```

## Root cause

`cases(i).name` runs a call, so its place is computed before `named` runs and held in a `__yo_seq_<n>` local
(`_address_before_later_operands`, `src/codegen/exprs/other-fn-call.yo`). The held place came back as `(*p)`, which a
slot of type `&str` takes as a lend of `p`: it passed the address of the pair. A pair read through a thin pointer is
spelled `((*p))` (`thin_deref_code`), and the function wrote that only where the place's own code began with `((*`,
which the field of an element (`(*index(…)).name`) does not.

## Fix

The type decides: a place that holds a `&str` or a `&[T]` is read as `((*p))` whatever its code is.
