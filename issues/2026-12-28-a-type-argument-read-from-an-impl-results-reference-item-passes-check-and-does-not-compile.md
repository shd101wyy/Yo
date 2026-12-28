# A type argument read from the reference `Item` of an `Impl(...)` argument passes `check` and does not compile

**Severity:** S2 — a right program is accepted by `yo check` and refused by the C compiler, with a message about a swallowed error.

`_first` takes its `A` from the bound `I <: W(Item := A)`. With an argument of a written type (`R(x)(at : &x)`) it compiles and runs. With the same value behind `Impl(W(Item := &(i32, p)))` the instance of `_first` has no body:

```yo
W :: trait(Item : Type, next : (fn(self : &mut Self) -> Option(Self.Item)));
R :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(at : &(i32, p)));
impl(generic(p : Origin), R(p), W(Item : &(i32, p), next : (fn(self : &mut Self) -> Option(&(i32, p)))(.Some(self.at))));
_mk :: (fn(generic(p : Origin), n : &(i32, p)) -> Impl(W(Item := &(i32, p))))(R(p)(at : n));
_first :: (fn(generic(I : Type, A : Type), v : I, where(I <: W(Item := A))) -> A)({
  mut(iter) := v;
  iter.next().unwrap()
});
main :: (fn() -> unit)({
  x := i32(9);
  kept := _first(_mk(&x));
  if(kept.* != i32(9), {
    __yo_panic("nine");
  });
});
export(main);
```

`yo check` accepts it. `yo compile` ends in clang (the id is shortened here):

```
error: call to 'yo_id_…_Impl_W…_ret_0tv0' declared with 'error' attribute: yo: the body of yo_id_…_Impl_W…_ret_0tv0 failed to transpile — its definition-time evaluation failed and was swallowed (run yo check with YO_DEBUG_SWALLOW=1); this call would abort at runtime
```

Published v0.2.93 and develop with batch 8 do the same, so the borrow checker's switch is not the cause. The root cause is not found: `YO_DEBUG_SWALLOW=1` prints `Destructuring assignment not supported for the right-hand type: Item` for this program and for the one that compiles, so that line does not explain it.

`tests/origins/facts/review/opaque-result-moved-into-a-local-holder-pos.yo` has the same call. Its verdict (`accept`) is checked with `yo check`; it cannot be run until this is fixed.
