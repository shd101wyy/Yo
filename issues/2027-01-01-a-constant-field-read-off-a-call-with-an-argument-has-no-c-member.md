# A constant field read off a call that has an argument is no C member

**Severity:** S2: a program that `yo check` accepts does not compile.

**Status: OPEN.** Found 2027-01-01 by lane s2-generics, beside `issues/fixed/2027-01-01-a-compile-time-field-lent-at-run-time-has-no-c-member.md`. v0.2.98 has it too.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: struct(n :: i32(7), k : i32);
make :: (fn(c : i32) -> H)(H(k : c));
main :: (fn() -> unit)({
  x := make(i32(1)).n;
  println(`${x}`);
});
export(main);
```

```
error: no member named '__yo_v_n' in 'struct __yo_t_7016071932745026521_struct'
```

Through `--backend llvm`: E1510, `the field n of H has no storage`.

## What is known

- With no argument, `make().n` with `make :: (fn() -> H)(...)`, it compiles and prints 7. So does `h := make(i32(1)); h.n`.
- What the argument is does not matter: a literal, a local, `&mut made`, the `self` of a method, in parentheses or not.
- `lower_path` (`src/evaluator/yir-build/places.yo`) gives the constant of a compile-time field where the evaluator knows its value. It does not here: the node reaches the lowering without the value that `declared_field_value` gives it in `src/evaluator/exprs/property-access.yo`. What takes it away, or which other path evaluates the node, is not found.
