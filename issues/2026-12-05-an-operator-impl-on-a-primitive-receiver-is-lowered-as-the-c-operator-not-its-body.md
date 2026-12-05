# An operator impl on a primitive receiver is lowered as the C operator, not its body

**Severity:** S1: a program prints a wrong result. A user `impl(i32, Sub(bool)(...))`
whose body computes something else is compiled as C's `-` on the two operands.

Found 2026-12-05 by GENERIC_CONTRACT_MODEL GCM-1b, while adding `Shl(u32)` and
`Shr(u32)` to every integer (the Fable ruling's risk 2, "operator bodies on
primitives never run"). It reproduces with the tree compiler at `188e6391d`.

## Reproducer

```yo
{ println } :: import("std/fmt");
impl(i32, Sub(bool)(Output : i32, (-) : ((lhs, rhs) -> cond(rhs => (lhs * i32(10)), true => lhs))));
main :: (fn() -> unit)({
  (b : bool) = true;
  w := (i32(3) - b);
  println(`${w}`); // the body says 30
});
export(main);
```

```text
$ yo compile tmp/fixme.yo -o t && ./t
2
```

The run prints `2`, which is `3 - 1` in C; the impl's body gives `30`. With a
struct operand the C does not compile:

```yo
{ println } :: import("std/fmt");
V :: struct(x : i32, y : i32);
impl(i32, Mul(V)(Output : V, (*) : ((lhs, rhs) -> V(x : (lhs * rhs.x), y : (lhs * rhs.y)))));
main :: (fn() -> unit)({
  v := V(x : i32(1), y : i32(2));
  w := (i32(3) * v);
  println(`${w.x} ${w.y}`);
});
export(main);
```

```text
tmp/primop.c:2511:78: error: invalid operands to binary expression ('int' and '__yo_t_17314900370240983554' (aka 'struct __yo_t_17314900370240983554_struct'))
 2511 |   __yo_t_17314900370240983554 _file____home_temp_54651258052601539500 = ((3) * (__yo_v_v));
yo: error: compile: C compiler failed (exit 1) on tmp/primop.c
```

## Cause

`_is_primitive_infix_operator` (`src/codegen/exprs/generation.yo`) sends an
infix call to the builtin-inline path (`_generate_inline_call`) when the
operator symbol has an `__yo_op_*` lowering and the LEFT operand's type is
primitive. It never looks at the right operand or at the impl the evaluator
selected. Its comment assumes that "the std numeric/bool/bitwise impls all
lower to these", which is true of the prelude's impls and false of any other
impl whose receiver is a primitive. The same holds for the unary path
(`_is_primitive_unary_operator`).

The prelude's own bodies are therefore never what runs either: a prelude
operator body that did more than call its `__yo_op_*` builtin (a narrowing
`i8(rhs)` in a `Shl(u32)` body, say) would be ignored. GCM-1b's `Shl(u32)` and
`Shr(u32)` bodies call the builtin directly, so they agree with the lowering.

## Fix direction

Take the inline path only when the selected impl's method body is the
`__yo_op_*` builtin call, by reading the evaluator's resolved callee for the
call, not the operand type. Every other impl goes through the trait-method
call. The test is the two reproducers above, in `tests/`, printing `30` and
`3 6`.
