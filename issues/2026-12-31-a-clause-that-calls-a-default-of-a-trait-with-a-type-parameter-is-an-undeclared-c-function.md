# A clause that calls a default member of a trait with a type parameter emits a call of an undeclared C function

**Severity:** S2: a valid program type-checks, and its C does not compile.

**Found:** 2026-12-31, by an attack on the prover's rule for members whose impl is not finished (`_function_of`, PROOF_KERNEL KY). Seen with the released v0.2.96 and with v0.2.98's second batch (`6f7b0bf8b7`), so the YIR printer did not bring it.

## Reproducer

`issues/repros/2026-12-31-a-clause-that-calls-a-default-of-a-trait-with-a-type-parameter-is-an-undeclared-c-function.yo`:

```yo
{ println } :: import("std/fmt");
Lim :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    lim : (fn(self : &Self) -> Idx),
    (ok : (fn(self : &Self, idx : &Idx) -> bool)) ?= ((self, idx) -> (self.lim() == idx.*)),
    get : (fn(self : &Self, idx : Idx, requires(self.ok(&idx), "no")) -> bool),
    where(Idx <: (Copy, Eq(Idx)))
  )
);
S :: struct(a : usize);
impl(
  S,
  Lim(u32)(
    get : (fn(self : &Self, _idx : u32) -> bool)(true),
    lim : (fn(self : &Self) -> u32)(u32(5))
  )
);
main :: (fn() -> unit)({
  s := S(a : usize(1));
  println(`${s.get(u32(5))}`);
});
export(main);
```

`yo compile` (v0.2.96):

```text
two.c:3046:55: error: call to undeclared function 'fn_yo_id_5542875447816678386000000'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
```

Expected: the program prints `true`.

## What matters

- The trait has a type parameter (`Idx`), and the default speaks of it.
- The impl leaves `ok` out. With the same body written in the impl, the program compiles.
- The order of `get` and `lim` in the impl does not matter.
- A default of a trait without a type parameter works (`tests/prove-yir/defaults.yo`), and so does `Index`'s `has_index`, whose default is `true`.

## Cause, as far as it is known

The clause of `get` is evaluated while the impl is not finished. There `self.ok(&idx)` is recorded without a function (`call: a method with no resolved function`), and the C printers look the member up in the finished type's table. The entry they find names the default itself, before it is specialized: no C function is made for that id. `yo check --report` says the same in its way: what `ok` does is not at hand.

Not looked at: whether the evaluator should specialize the default when it registers it for the impl (`_register_concrete_trait_default`, `src/evaluator/values/impl.yo`), or when the clause asks for it.
