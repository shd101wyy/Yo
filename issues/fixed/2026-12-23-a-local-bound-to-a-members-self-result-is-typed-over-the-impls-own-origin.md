# A local bound to a member's `Self` result is typed over the impl's own origin, so a second assignment is E0923

**Status:** fixed (v0.2.95, #2773). Tests: `tests/origins/unsound/o7d-self-result-assigned-twice-pos.yo` and its refused twin.

**Severity:** S2: a right program is refused, in the declared form of a holder (`H(p)`).

- Filed: 2026-12-23, found while O7-d respelled `tests/origins/unsound/ref-place-method-store-pos.yo` in that form.
- Present in v0.2.92.
- An entry condition of O2-d (v0.2.94, `plans/verdicts/VERDICTS-135-a-type-definition-names-every-origin-it-holds.md` §6): it makes the declared form the only one. The elided twin (`H :: struct(v : &i32)`, `impl(H, …)`) is accepted today.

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

Not looked into. By the message, the type a member call gives its result keeps the impl's origin parameter where a free function's is replaced by the argument's.

## Test

The reproducer as an accept row in `tests/origins/unsound/`, with `x` over an inner block's local as its must-reject twin. Then `ref-place-method-store.yo` and its `-pos` twin can take back the trait impl, `impl(generic(q : Origin), &(Foo, q), Kp(…))`.
