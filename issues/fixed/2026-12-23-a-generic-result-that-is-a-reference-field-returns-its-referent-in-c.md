# A generic function whose result is a reference field returns the referent in C

**Severity:** S2 — a valid program passes `yo check` and its C does not compile.

**Status:** FIXED in v0.2.99.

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

## Root cause

At `T = &i32` the evaluator reads `x.v` as the reference (`reference_read_wanted`: the result position expects one) and marks the node `is_reference_read`. The C of such a node is the place it refers to, `(*p)`, and each consumer takes the address: a `:=` initializer (`_reference_read_init_code`), a store (`_note_reference_value_store`), a call argument (`check_if_function_parameter_matches_argument` sets the converted type). The function result has no such step, so the body returns `*p`.

## The fix asked for

The result needs the same step at each of its leaves: the body's last expression, a `return(...)` argument, and the arms of a `cond` or `match` there. Test: the three forms above, compiled and run, in `tests/generic-ref-instance-param.test.yo`.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a result that is a field typed by the type parameter".
