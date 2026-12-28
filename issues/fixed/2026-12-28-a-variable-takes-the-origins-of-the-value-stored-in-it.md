# A variable takes the origins of the value stored in it, and a reference to a local is put behind a `Dyn`

**Severity:** S1

A safe program puts a reference to a local into a `Box(Dyn(Say))` that outlives the local. Both borrow
checkers accepted it (found 2026-12-28, develop 164ec72da7; the same before #2857).

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
none :: (fn() -> Option(&(String, static)))(.None);
Say :: trait(say : (fn(self : &Self) -> unit));
impl(Option(&(String, static)), Say(say : (fn(self : &Self) -> unit)(match(self.*, .Some(v) => println(v), .None => ()))));
er :: (fn(generic(T : Type), v : T, where(T <: Say)) -> Box(Dyn(Say)))(dyn(Box.new(v)));
mk :: (fn(c : bool) -> Box(Dyn(Say)))({
  x := String.from("a string long enough for the heap, quite long");
  mut(t) := Option(&String).Some(&x);
  if(!c, {
    t = none();
  });
  er(t)
});
main :: (fn() -> unit)({
  b := mk(true);
  b.*.say();
});
export(main);
```

`yo check` accepted it. Built with `--sanitize address` and run:

```
ERROR: AddressSanitizer: stack-use-after-scope
```

## Root cause

Two faults, and the hole needs both.

1. `evaluate_assignment` (`src/evaluator/exprs/assignment.yo`) gave the variable the type of the VALUE after each
   store, with the value's origins. So `t` became `Option(&(String, static))` for all that follows, although it may
   hold `x`; and an annotation lost what it says (`(slot : Box(&(i32, x))) = Box.new(&x)` had no origin left where
   the type of the call named none, which is why an earlier `Box(&i32)` in the program changed the verdict:
   the constructor's memo spells the value's type).
2. The instance `er` at `T := Option(&(String, static))` is judged with `T`'s position `static`
   (`_note_static_slots`, `src/evaluator/yir-build/walk.yo`), which is what lets it erase `v`. The loan-facts
   pass left that `static` out at the CALL, on purpose: "the variable's binding is inferred, and no store was
   judged by it". So the callee relied on what no caller was asked for. The capture record of a literal had the
   same gap.

The first is not the only way to such a type: `t = .Some(&x)` and the second arm of a `match` are typed by what is
expected of them. So the second is what makes it sound.

## Fix

- The pass (`_slot` and `_fill_slot`, `src/evaluator/loans/derive.yo`): what a parameter is given at a position of a
  type variable that is `static` in the instance has to be `static`, and so has what a literal captures at a position
  that the record's type says is `static`.
- For that the call has to say `static` where the instance does. It read `T` from what the method captured, and an impl's
  method is found by types compared without their origins: after a call at `V(static)`, one at `V(n)` had `T :=
  V(static)`. `T` is now read off the instance's own type where the two differ in `static` (`_as_the_instance_has`,
  `src/evaluator/yir-build/calls.yo`). And a call of a trait's method was read with the trait's signature, `->
  Option(&(str, self))`, also where the impl returns `Option(&(str, static))`; the impl's is read there.
- The evaluator (`_type_after_store`): a variable whose type the program wrote, a parameter and a module-level place
  keep their origins; another variable is `static` where all that was stored in it is.

## Each place that takes a type from a value

`tests/origins/facts/review/claims-static-*`; "before" is what the pass said without the fix.

| Place | Before | Now | Program |
| --- | --- | --- | --- |
| an assignment of a `static` value | accepted | E0912 | `reassigned-to-a-static-value` |
| an assignment of a local, typed by what is expected | accepted | E0909 | `static-value-then-a-local` |
| a loop variable read before it is bound again | accepted | E0912 | `on-the-loops-second-turn` |
| the join of `match` arms | accepted | E0912 | `joined-by-a-match` |
| the join of `cond` arms | accepted | E0912 | `joined-by-a-cond` |
| a join that is the argument | accepted | E0912 | `joined-by-a-match-in-the-argument` |
| an argument lent as `&T` | accepted | E0909 | `lent-to-the-callee` |
| a store by a callee through `&mut` | accepted | E0912 | `stored-through-a-mut-lend` |
| a capture's type | accepted | E0912 | `captured-by-a-closure` |
| a capture made inside the callee | accepted | E0909 | `in-a-future` |
| `T` inferred from two arguments, one `static` | E0909 | E0909 | `two-arguments-of-one-type` |
| a destructuring | E0912 | E0912 | `destructured` |
| a field store, `h.v = e` | accepted | E0912 | `field-of-an-inferred-holder` |
| a field store, then a method of the holder | accepted | E0912 | `method-of-an-inferred-holder` |
| the receiver of an impl for the type over `static` | accepted | E0912 | `impl-of-a-static-type` |
| an element pushed into a list of an inferred type | accepted | E0912 | `a-list-of-an-inferred-type` |
| an annotation that names a place | accepted | E0923 | `annotation-of-a-value-with-its-own-type` |
| an annotation over `static` | accepted | E0912 | `static-annotation-of-a-value-with-its-own-type` |
| an annotated variable, right | E0912, a false refusal (new with #2857) | accept | `annotated-variable-given-a-static-value-pos` |
| an annotation with two places, right | E0923, a false refusal | accept | `annotated-variable-given-another-of-its-places-pos` |

`Rc(T)` and `Arc(T)` hold no reference to a local: their `V <: Escapable` is E0909 at a type that is not `static`, and
the pass refuses the value where the type claims to be (`Rc.new(t)` with the `t` above is E0911 or E0912).
