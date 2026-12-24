# What a function value gives out at a type parameter counts as a lend of every argument

**Severity:** S3: a right program is refused (E0911, E0923). Taking the value out in the caller compiles.

**Found:** 2026-12-24, by lane `deref-store-root`, with rule O3-tv (`plans/backlog/REFERENCES_AND_ORIGINS.md`).

## Reproducer

`tests/origins/unsound/variable-result-through-a-closure.yo`, in short:

```yo ignore
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B));
apply :: (fn(generic(T : Type), t : &Pair(i32, T), f : Impl(Fn(x : &Pair(i32, T)) -> Option(T))) -> Option(T))(f(t));
{
  h := Pair(i32, &i32)(a : i32(7), b : &n);
  keep = apply(&h, x => .Some(x.b));
};
```

`apply` returns the reference that `h.b` holds, which outlives `h`. The caller reads its result as one that may point into `h` itself.

## Root cause

A caller reads a result written `Option(T)` as holding what `T` holds and nothing of the call. That is true only when the body that gave the value was held to `T`. A named function's body is (E0923 for a place of a parameter there). A closure literal's is not: it adopts the slot's signature with `T` already replaced by `&i32`, where a borrow of `x` has the right type. The same goes for a named function `fn(x : &Pair(i32, &i32)) -> Option(&i32)` passed for the slot: its result elides an origin, which is the union of its parameters.

So the result of a function value, and that of a function which takes one that gives out the result's variable and borrows a parameter, is read as a lend of every reference argument (`_call_result_is_open`, `_callable_may_lend_result` in `src/evaluator/utils.yo`).

## Fix direction

Check the value against the slot as its definition writes it, before the type arguments are put in (VERDICTS-131 §4's `Fn`-slot paragraph, VERDICTS-135 §5):

- a closure literal's body: a place of one of its parameters at a position the slot writes as a type variable is E0923;
- a named function: a result that elides an origin does not fit such a position; one that writes it (`generic(p : Origin), x : &Pair(i32, &(i32, p))) -> Option(&(i32, p))`) does, which is E0923 today.

Then the two predicates above go, and the row becomes `accept`.

## What to write until then

Read the value in the caller (`keep = .Some(h.b)`), or let the function take the part it gives out by value (`f : Impl(Fn(v : T) -> Option(T))`).
