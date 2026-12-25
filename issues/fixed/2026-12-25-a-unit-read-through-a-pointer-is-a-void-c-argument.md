# A `unit` moved out of a pointer is passed as a `void` C argument

**Severity:** S2 — a program that passes `yo check` fails in the C compiler, on generated code. `xs.drain(r)`,
`xs.truncate(n)` and `xs.split_off(n)` on an `ArrayList(unit)` are such programs.

**Status:** fixed.

**Found by:** lane emitter-s1 (2026-12-25), writing `tests/zero-sized-pointee.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
take :: (fn(_u : unit) -> unit)(());
main :: (fn() -> unit)({
  x := i32(5);
  p := (*unit)(unsafe(addr_of(x)));
  take(unsafe(__yo_ptr_read(p)));
  println("ok");
});
export(main);
```

## Observed

`yo compile` of a develop build (0.2.94-dev), Linux x86-64:

```text
error: variable has incomplete type 'void'
```

and in `ArrayList(unit).drain`:

```text
error: passing 'void' to parameter of incompatible type 'uint8_t' (aka 'unsigned char')
```

## Cause

`__yo_ptr_read(p)` over a `*unit` emits `((void)(p))`, which has no value, and a `unit` parameter is a `uint8_t` in C (C
has no `void` parameter). A plain read (`take(unsafe(p.*))`) passes the placeholder byte instead and compiles.

A `unit` read through a call that returns a reference, `take(part(&s).*)`, is the place `(*part(&s))`, a `void`
expression too. A method's arguments are generated apart from a function's, so `r.take(part(&s).*)` needs the same rule.

## Fix

`__yo_ptr_read` and `__yo_ptr_write` of a `unit` run their operands as statements and emit no expression, like every
other unit expression (`_run_for_effects`, `src/codegen/exprs/inline-fns.yo`). A `unit` operand that a call names runs
the call as a statement (`run_unit_place`) in `sequence_operand`, which every operand loop calls: the operands before it
have run by then, and the operand is the placeholder. Test: `tests/unit-as-value-type.test.yo`.
