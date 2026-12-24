# A generic function whose result is a reference field returns the referent in C

**Severity:** S1 — a valid program passes `yo check`, and where the C compiler only warns, the result is the referent's value used as an address.

Found 2026-12-23 by lane `v93-ref-instance-param`, on `v0293/ref-instance-param` and on its parent `f163c648c7`.

## Reproducer

```yo
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
get :: (fn(generic(T : Type), x : H(T), where(T <: Copy)) -> T)(x.v);
main :: (fn() -> unit)({
  a := i32(7);
  h := H(&i32)(v : &a);
  r := get(h);
  _ := r.*;
});
export(main);
```

`yo check` accepts it. The C compiler:

```text
error: incompatible integer to pointer conversion initializing 'const int32_t *' (aka 'const int *') with an expression of type 'int32_t'
```

A method `get : (fn(self : &Self) -> T)(self.v)` and a parameter `x : &H(T)` fail the same way (`return (*((int32_t*)(*x).v));`). The body `{ y := x.v; y }` compiles.

With the clang of the repository's nix shell the conversion is a warning, so the program links. v0.2.92 on the by-value form, printing `r.*`, under ASan: `SEGV on unknown address 0x000000000008`, where 8 is the integer's value (2026-12-24).

## Root cause

At `T = &i32` the evaluator reads `x.v` as the reference (`reference_read_wanted`: the result position expects one) and marks the node `is_reference_read`. The C of such a node is the place it refers to, `(*p)`, and each consumer takes the address: a `:=` initializer (`_reference_read_init_code`), a store (`_note_reference_value_store`), a call argument (`check_if_function_parameter_matches_argument` sets the converted type). The function result has no such step, so the body returns `*p`.

## Fix

Open. The result needs the same step at each of its leaves: the body's last expression, a `return(...)` argument, and the arms of a `cond` or `match` there. Test: the three forms above, compiled and run, in `tests/generic-ref-instance-param.test.yo`.
