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

## Fix (2026-12-05)

**Status:** FIXED on `fix/primitive-operator-impl-body`.

The unary gate had the same defect: `impl(u8, Neg(Output : u8, neg : (self ->
(u8(100) - self))))` made `-(x)` print `251` (C's `-5`), and
`LogicalNot`/`BitNot` impls on `i32`/`bool` were C's `!`/`~`. A user
`Shl(u32)` on `i32` whose body prints is the binary case: its body never ran.

Both gates (`_is_primitive_infix_operator`, `_is_primitive_unary_operator`)
now also require `_operator_call_runs_builtin`. That predicate reads the
method the evaluator resolved for the call, which is stamped on the callee
node, and lowers the call to the C operator only when that method lowers to
the same `__yo_op_*` builtin (`_operator_method_builtin`). The method lowers to
it when its body is the builtin applied to its parameters
(`is_function_value_with_only_builtin_yo_inline_function_call`), or when its
body forwards its parameters, in order, to a method that does. The forwarded
call's method is the evaluator's `lookup_method_callee_value`. This is the
unary case: the operator module's `neg` candidate is `{ return(self.neg()); }`.
A block whose one statement is `return(e);` parses with the unit `()` that the
`;` leaves after it, so the look-through also strips a `begin(return(e), ())`;
without that (found 2026-12-06, when the last commit was first built),
`-(a)` on `i32` itself went to the trait-method path.

Every other call takes the trait-method path and runs the impl's body. The prelude's own operator impls
are all builtin-shaped (a scan of `std/prelude.yo` at this fix: 156 `impl(` blocks on a primitive
receiver over the thirteen runtime operator traits, each with one member whose body is the builtin
applied to its parameters), so `i32 + i32` and the rest still emit the C operator with their
overflow and shift checks. `YO_DEBUG_OPERATOR_LOWERING=1` reports the verdict per call.

A second defect of this fix, found by its first full cli run on 2026-12-06 and fixed in the same
PR: the unary gate trusted the stamped method alone. In some specializations of a generic body
the stamp settles nothing, and the call took the trait-method path, which bails for a specialized
body, so two cli cases no longer compiled. Two shapes were measured: the specialization that a
call passing a comptime literal requests (`negate(true)` for
`negate :: (fn(generic(T : Type), b : bool) -> bool)(!b)`), and one minted inside the thread
runtime (`Mutex(bool)`'s unlock path under `Thread(T).spawn`). A call passing a runtime argument
stamps the method. The gate now also asks the operand's type (`_operand_type_runs_builtin`): the
method registered for it under the label the prelude's unary operator forwards to (`!`, `~`,
`neg`), when that method takes one parameter and its body is exactly the builtin. A user impl's
body is not the builtin call, so it still runs. An infix call gets no second opinion: a primitive
type can carry two methods of one label, picked by the right operand's type.

The defect reached through a generic body as well: with
`impl(u8, Neg(Output : u8, neg : (self -> (u8(100) - self))))`, a
`where(T <: Neg(Output := T))` function's `-(x)` printed `251` for `x : u8`,
and a user `LogicalNot` on `i32` printed C's `!`. The operand's type is the
binder `T` until a call gives it a primitive one, and the gate then read the
operand's type as it does anywhere else. These run their bodies now. A
non-primitive operand never reaches the gates: its operator call always took
the trait-method path.

Tests: `tests/primitive-operator-impl-body.test.yo` (binary impls with `bool`,
struct and other-integer right operands, unary `Neg`/`LogicalNot`/`BitNot`, a
guard over the prelude's own operators, the same impls through a generic
body, and a unary operator on a primitive parameter of a generic body called
with comptime literals) and the cli-case
`tests/cli-cases/primitive-operator-lowering` (the verdicts: `builtin
__yo_op_*` for the prelude's operators, `impl body` for the user's).
