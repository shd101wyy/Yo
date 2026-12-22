# An impl's associated type may leave out an origin its member's result holds, and a generic caller trusts it (use after free in safe code)

**Severity:** S1 — a safe program is accepted by `yo check` and reads freed memory: a generic function typed by the associated type (`Option(I.Item)`) returns a borrow the caller sees as `static`.

- Filed: 2026-12-22, found while fixing GitHub #2404.
- Status: open. Present in v0.2.91 and on develop `5d68fa0a3f`.

## Reproducer

`issues/repros/2026-12-22-an-impls-associated-type-may-leave-out-an-origin-its-members-result-holds.yo`:

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(xs : &(i32, p), at : usize));
impl(
  generic(p : Origin),
  W(p),
  Iterator(
    Item : &(i32, static),
    next : (fn(self : &mut Self) -> Option(&(i32, p)))({
      if(self.at > usize(0), {
        return(.None);
      });
      self.at = usize(1);
      .Some(self.xs)
    })
  )
);
first :: (fn(generic(I : Type), it : &mut I, where(I <: Iterator)) -> Option(I.Item))(it.next());
main :: (fn() -> unit)({
  (mut(slot) : Option(&(i32, static))) = .None;
  {
    xs := Box.new(i32(7));
    mut(w) := W(xs)(xs : &xs.*, at : usize(0));
    slot = first(&mut w);
  };
  match(slot, .Some(r) => println(&r.*), .None => ());
});
export(main);
```

`yo check` exits 0. Compiled with `--sanitize address` (seed v0.2.91), it reports:

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff63e0010
READ of size 4 at 0x7c1ff63e0010 thread T1
```

`next` returns `Option(&(i32, p))`, and the impl declares `Item : &(i32, static)`. The trait's `next` returns `Option(Self.Item)`, so the impl does not implement the trait: `p` is not `static`.

The same call written on the concrete type (`slot = w.next()`) is E0923, because a method call on a concrete type reads the impl's own signature. Only a caller that goes through the associated type is misled.

## Root cause

`_impl_member_origin_checks` (`src/evaluator/values/impl.yo`) compares a member's result origin with its trait member's. For a generic impl (`_c2_eval_inner_field`) the expected type still spells the associated type by name. `YO_DEBUG_IMPL_ORIGINS=1` prints, for every generic iterator impl of std:

```text
[impl-origins] next: actual=fn(self : &mut Windows(T, origin(p))) -> Option(&Slice(T)) expected=fn(self : &mut Windows(T, origin(p))) -> Option(Item)
```

`fn_result_origin_wider` reads no origin in `Option(Item)` and answers "not wider". The concrete-impl path substitutes the associated types that precede the member (`_substitute_assoc_in_method_ty`), which does not cover one written after it.

Two more facts matter to the fix:

- `_result_origin_roots` answers `.None` for a by-value result whose only origin is `static`, and `fn_result_origin_wider` then compares nothing.
- It identifies an origin by the parameter whose slot or pointee spells it, so `self`'s own place and an origin inside `self`'s pointee are one root.

## Fix

Once a trait entry's members are all evaluated (both impl paths), substitute the impl's associated types into each trait member's result and compare it with the impl member's result position by position, with the trait's origin names mapped to the impl's through the parameters that spell them. An origin of the impl's result that the trait's position does not name is E0923 at the member.

A trait member that is a constructor over `Origin` (`Self.Item(p)`, GitHub #2404) needs the same comparison with the constructor applied to the mapped argument: `issues/2026-12-11-an-origin-argument-to-a-trait-member-type-constructor-is-move-checked-as-a-value.md`.

## Test

The reproducer as a must-reject row in `tests/origins/unsound/` (`// expect: E0923`), with an accept control whose `Item` is `&(i32, p)`, for a generic and a concrete impl and with `Item` written after `next`.
