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

## Cause

`where(Idx <: (Copy, Eq(Idx)))` in the trait made a type variable `Idx` that stood before the argument `u32` in the members' signatures, so the default was never a function of known types (`issues/fixed/2026-12-31-a-traits-where-on-its-type-parameter-hides-the-argument.md`, S1). Without the `where`, or with it at the function's parameter, the program compiled.

## Repair

The name keeps the type that the argument gave it. Test: `tests/trait-where-on-a-parameter.test.yo`, "a clause calls a default member".
