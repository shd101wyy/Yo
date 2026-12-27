# The origins of an array's element type are named nowhere

**Severity:** S1 — a store of an array element of origin `q` into storage declared over `p` is accepted: a stack-use-after-scope in safe code.

**Status:** OPEN on develop (checked 2026-12-24 with a compiler that has #2723: accepted, and AddressSanitizer reports the read). The parked branch `v0292/deref-store-root` refuses it; the loan-facts pass (`plans/backlog/LOAN_FACTS_PASS.md`, v0.2.96) replaces this checker and is to judge it.

**Found:** 2026-12-22, by lane `deref-store-root`, while probing the shapes a parameter's reference can be read out of.

## Reproducer

`issues/repros/2026-12-22-the-origins-of-an-arrays-element-type-are-named-nowhere.yo`, in short:

```yo ignore
_put :: (fn(generic(p : Origin, q : Origin), a : &mut&(T, p), xs : &Array(&(T, q), usize(1))) -> unit)({
  a.* = xs(usize(0));
});
_mk :: (fn(generic(E : Type), e : E) -> Array(E, usize(1)))(Array(E, usize(1))(e));
```

`main` calls it with an `o` that outlives a block and an array holding a reference to a list of that block, then reads `o`. `yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. The generic `_mk` builds the array, because the direct constructor over a reference type does not compile (`issues/fixed/2026-11-12-an-array-constructor-over-a-reference-element-type-emits-invalid-c.md`).

The same function over `xs : &ArrayList(&(T, q))` is E0923 on the parked branch. A by-value `xs : Array(&(i32, q), usize(2))` is accepted as well.

## Root cause

The walks that name a type's origins go into references, a nominal's type arguments and tuples, and have no arm for `Array(element, …)` or for a slice: `origin_param_names_of`, `_pos_origin_names_into`, `_rigidify_elided_origins` and `_type_has_elided_origin` in `src/evaluator/utils.yo`, `_spelled_origins_into` and `_type_spells_origin_at` in `src/types/definitions.yo`. (`type_carries_origin` has both arms.) The parameter `xs` names no origin, so the element read holds nothing.

From the code, not probed: a result `-> Array(&(T, p), 1)` then counts as a result with elided origins, which admits every parameter's.

## Fix direction

An arm for `Array` and for the slice type in each of these walks. Every check that names an array holder's origins then starts to work, so the corpora, `src` and `std` have to be swept for new rejections. The parked branch refuses every store of such an element instead, the right one over `p` included.

## More shapes (2026-12-27)

Each is accepted by the tree of the v0.2.95 cut and by v0.2.94, and each is a stack-use-after-scope under ASan.

The element needs no reference to the array: with `xs : Array(&(T, q), usize(1))` by value, `a.* = xs(usize(0))`,
`v := xs(usize(0)); a.* = v;` and the same `v` captured by an `io.async` body are all accepted.

The wrong program needs no second origin. This signature is right, and it is the caller that is accepted: nothing
relates the argument's elements to `p`.

```yo
{ println } :: import("std/fmt");
_mk :: (fn(generic(E : Type), e : E) -> Array(E, usize(1)))(Array(E, usize(1))(e));
_put :: (fn(generic(p : Origin), a : &mut&(i32, p), xs : &[&(i32, p)]) -> unit)({
  a.* = xs(usize(0));
});
main :: (fn() -> unit)({
  x := i32(1);
  mut(o) := &x;
  {
    y := i32(2);
    arr := _mk(&y);
    _put(&mut o, &arr(usize(0) .. usize(1)));
  };
  println(o);
});
export(main);
```

The same with `xs : &Array(&(i32, p), usize(1))` and `&arr` as the argument. The `ArrayList` form of this caller is
E0911.

