# YIR: the string in a constant tuple or struct is lent as a copy in the frame

**Severity:** S3 — the lowering is off by default and the validator accepts the body; the loan facts of it are wrong.

`YO_YIR=dump yo check` on

```yo
_TUP :: ("ab", i32(1));
size :: (fn(s : &str) -> usize)(s.len());
main :: (fn(io : Io) -> unit)({
  _n := size(_TUP.0);
});
export(main);
```

lowers the argument to

```text
_1 temp : str    s0  _1 = use(const str "ab")
_2 temp : &str   s1  _2 = ref(&, _1)
                 s2  call size(copy _2)
```

`_1` is a local of the unsized type `str`, and `_2` holds a loan of the frame where the program passes the address of static bytes. A result that keeps the reference would be refused as a loan of a local that ends (N2).

The same holds for a field of a constant struct (`size(_PAIR.name)`) and for a receiver (`_TUP.0.len()`). A string field of a constant record, a binding (`s := _TUP.0`), a returned one and one put in an `Option` are right: each is `static "ab"`.

## Cause

A field that is a reference is typed as what it refers to when it is read (`_reference_field_read_place` in `src/evaluator/exprs/property-access.yo`), so the node of `_TUP.0` has the type `str` and the known value `"ab"`. In `_lower_ref_arg` (`src/evaluator/yir-build/calls.yo`) it is then neither a reference nor a `comptime_str`, and the last case takes its place, which copies the constant into a temporary.

## Fix

`_run_time_type` in `src/evaluator/yir-build/roots.yo` gives a node of type `str` whose value is a known string literal the type `&(str, static)`, and `_lower_ref_arg` takes such an argument as text (`_text_at`), so the operand is `static "ab"`. Test: the function `part` of the program `constants` in `tests/internal/yir-build-calls.test.yo`.
