# An argument of an `asm` is typed by the return type of the function around it

**Severity:** S3 — what an `asm` accepts, and the type of an operand written as a literal, depend on the enclosing
function

Found 2026-12-25 beside the computed templates. Reproduced with the released v0.2.93.

```yo
pragma(Pragma.AllowUnsafe);

f :: (fn() -> u64)(unsafe(asm("mov {1}, {0}", in(reg, 5), out(reg, u64))));
g :: (fn() -> unit)({
  (mut(v) : u64) = u64(0);
  unsafe(asm("mov {1}, {0}", in(reg, 5), out(reg, v)));
});
main :: (fn(io : Io) -> unit)({
  _x := f();
  g();
});
export(main);
```

`f` is accepted, with `5` typed as `u64` from the function's result. The same operand in `g` is refused:

```text
error: asm in() value type is not valid for inline assembly. Must be a primitive numeric, pointer, or bool type.
```

The same leak refuses a computed template in a function that returns a value:

```yo ignore
a :: (fn() -> i32)(unsafe(asm("movl $3, {0}" + " # x", out(reg, i32))));
```

```text
error[E0601]: Cannot unify incompatible types: "comptime_str" and "i32"
```

## Cause

`evaluate_asm` (`src/evaluator/builtins/asm.yo`) evaluates the templates, the constraints, the clobbers and the operand
values with the expected type of the `asm` expression still set in `EvalContext.expected_type`.

## Fix

Clear `ctx.expected_type` while the arguments are evaluated. It needs a rule for an untyped literal as an operand
(`in(reg, 5)`), which the leak types today in a function that returns an integer: refuse it everywhere, or give it
`i32`.
