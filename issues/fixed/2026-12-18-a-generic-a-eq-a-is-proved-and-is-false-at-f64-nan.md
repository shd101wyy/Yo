# A generic `a == a` is proved, and is false at an `f64` NaN

**Severity:** S1: `yo verify` reports `ok` for a function whose `ensures` fails at run time. The walk encodes `==` on two values of an opaque type parameter as SMT `=`, so `a == a` is proved for every `T`, and at `T = f64` a NaN makes it false.

Found on 2026-12-18 while auditing `DEFAULT_ON_VERIFICATION.D18` (lane v91-d18, the frame of a call), with the v0.2.90 seed on develop `bee4c4dcbe`.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.VerifyOrAssert);
{ println } :: import("std/fmt");

refl :: (fn(generic(T : Type), a : T, where(T <: Eq(T)), ensures(r)) -> (r : bool))(a == a);

main :: (fn() -> unit)({
  z := f64(0.0);
  println(refl(z / z).to_string());
});
export(main);
```

```text
$ yo compile tmp/fixme.yo -o fixme && ./fixme
  ok       fn@tmp/fixme.yo:4 [verify+] — 1 obligation(s) proved
ensures failed: r (at tmp/fixme.yo:4:66)
rc=134
```

The run-time assert still stands here, so the binary aborts instead of printing a wrong value. The report's `ok` is the false claim, and it is S1 because a proof is what lets a build erase the check: `--proved-checks erase` removes a proved `ensures` assert whose proof rests on nothing unchecked, and under S6a's default every module is proved.

## Root cause

`src/verifier/vc.yo`, the binop path of `_expr_term` and `_untyped_opaque_term`: a type parameter is an uninterpreted sort ("equality and pass-through only", V6 task 2), and `==`/`!=` on two of its values is `(= a b)`/`(not (= a b))`. That is equality of the *terms*. The program's `==` calls the instance's `Eq`, and the encoding gives that `Eq` three properties it may lack:

- reflexivity: `f64`'s `==` is IEEE equality, so a NaN differs from itself;
- being a function of the value alone: an `Eq` that reads a cell (`Rc(RefCell(i64))` behind a struct) answers differently once a callee bumps the cell through another handle, and the term does not change;
- agreement with every other observation: two unequal terms may be `==`, so `!(a == b)` does not follow from distinct terms. Today this only weakens what can be proved.

The concrete twin is a value enum whose payload has no sort. `E :: enum(A(x : f64), B)` with `derive(E, Eq(E))` is a datatype whose `x` field is a stand-in `Int`, and `e == e` was `(= e e)`: `refl_e(e : E, ensures(r)) -> (r : bool)` was `ok` too, and false at `E.A(NaN)`.

The second property is what the call-site frame used to hide: the open-frame havoc rebound every value of an uninterpreted sort at a call. `DEFAULT_ON_VERIFICATION.D18` (the frame of a call is its `&mut` arguments) removes that havoc, which makes the same encoding a false proof across a call (`same(a, b)` with `requires(a == b)`, `ensures(r)`, body `quiet(); a == b`).

## Fix

DEFAULT_ON_VERIFICATION.D18's amendment (Fable, 2026-12-18): a value of a type parameter is passed through and never compared. In `src/verifier/vc.yo`, `==` and `!=` whose operand is, or holds, a value whose `Eq` the walk does not model are a subset error, in a body and in every clause, erased ones included (`_type_eq_unmodeled`; `_sort_holds_opaque` for an operand with no type information). Such an operand is a type parameter's value, a trait object, a fixed array, tuple or struct holding one, or a value enum one of whose payloads is such a value or has no sort (an `f64`, an `Rc`, a struct). Integers, `bool`, strings and lists of integers compare by value as before. A callee clause that holds such an `==` makes a call at a generic call site a subset error; a concrete call site evaluates the clause at its own types and proves through it as before.

`refl`, `same` and the concrete twin `refl_e` are `subset-error` now, and their `ensures` is asserted at run time (S6a names the outcome `runtime-checked`).

## Test

- `tests/spec/fixtures/valid/generic-eq-is-runtime-checked.yo` (`refl`, `same`, `refl_e`), loaded by `tests/internal/verifier-list-len.test.yo`.
- `tests/cli-cases/a-generic-eq-at-nan-fires-its-ensures-at-run-time`: `refl(z / z)` built with `--proved-checks erase` stops at `ensures failed`.
