# A local bound to a member's `Self` result is typed over the impl's own origin, so a second assignment is E0923

**Severity:** S2: a right program is refused, in the declared form of a holder (`H(p)`).

- Filed: 2026-12-23, found while O7-d respelled `tests/origins/unsound/ref-place-method-store-pos.yo` in that form.
- Status: fixed in v0.2.93. In v0.2.92.
- An entry condition of O2-d (v0.2.94, VERDICTS-135 §6): it makes the declared form the only one. The elided twin (`H :: struct(v : &i32)`, `impl(H, …)`) was accepted.

## Reproducer

`issues/repros/2026-12-23-a-local-bound-to-a-members-self-result-is-typed-over-the-impls-own-origin.yo`:

```yo
H :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : &(i32, p)));
impl(generic(q : Origin), H(q), dup : (fn(self : &Self) -> Self)(H(q)(v : self.v)));
main :: (fn() -> unit)({
  a := i32(1);
  x := H(a)(v : &a);
  mut(w) := x.dup();
  w = x.dup();
  _ := w.v.*;
});
export(main);
```

```text
error[E0923]: Cannot assign a value holding origin `a` to `w`: its type is declared over `H(origin(q))`, whose origin does not name `a`, and a holder points only into the places its origin lists.
```

`q` is the impl's `generic(q : Origin)`. The caller has no such origin.

| Program | Result |
| --- | --- |
| an inherent member (above), the same through a trait, over `P(&(i32, q))` in place of `H(q)` | E0923 |
| one binding, `w := x.dup();`, never assigned again | accepted |
| `w` first bound to a constructor call, `P(&(i32, a))(v : &a)`, then assigned a member's result | accepted |
| a free function, `fn(generic(q : Origin, p : Origin), x : &(&(Foo, q), p)) -> W(&(Foo, q), p)`, assigned twice | accepted |
| `impl(generic(T : Type), P(T), …)` at `T := &(i32, a)`, assigned twice | accepted |

Nothing unsound was found beside it. With `x` over a local of an inner block, the assignment, the block's result and a `return` of `w` are all refused, and so is a write to `a` while `w` is live.

## Root cause

The type of a call's result may name origins of the callee: its parameters and its own `generic(q : Origin)` binders. `elide_callee_origin_names` (`src/evaluator/utils.yo`) elides them, so that the local's type is inferred from what the value holds. It read the names from the function's type. The origin parameters of an impl header stand in no function type of its members, so `q` stayed in the result's type, `H(q)`.

## Fix

`_impl_header_origin_names_into` adds the origins a method's parameter and result types name and the receiver's type does not. An origin the receiver's type names as well is the caller's: a type parameter of the impl brought it in.

## Test

`tests/origins/unsound/member-self-result-*.yo`, and `ref-place-method-store.yo` with its `-pos` twin, whose impl now names its origin: `impl(generic(q : Origin), &(Foo, q), Kp(…))`.
