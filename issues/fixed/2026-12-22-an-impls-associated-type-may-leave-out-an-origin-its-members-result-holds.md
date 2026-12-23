# An impl's associated type may leave out an origin its member's result holds, and a generic caller trusts it (use after free in safe code)

**Severity:** S1 — a safe program is accepted by `yo check` and reads freed memory: a generic function typed by the associated type (`Option(I.Item)`) returns a borrow the caller sees as `static`.

- Filed: 2026-12-22, found while fixing GitHub #2404.
- Status: fixed for v0.2.93. Present in v0.2.91 and on develop `5d68fa0a3f`.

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

The same program shapes read freed memory with no generic caller and with no associated type (ASan, seed v0.2.91; each is a row of `tests/origins/unsound/`):

- a concrete impl reached through a `Dyn(Iterator(Item := &(i32, static)))` (`o7-assoc-item-concrete-dyn.yo`), with `Item` written before or after `next`;
- a trait whose own result spells `static`, implemented by a member that lends `self` (`o7-static-result-dyn.yo`);
- a member whose parameter, or whose receiver, is `&(T, static)` where the trait lends any `&T` (`o7-static-param-dyn.yo`, `o7-static-self-dyn.yo`);
- a function value in a slot whose type spells `static` (`fn-value-static-result-at-slot.yo`, `fn-value-static-param-at-slot.yo`).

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

The rule is O7-c of `plans/backlog/REFERENCES_AND_ORIGINS.md` (`plans/verdicts/VERDICTS-131-what-an-impl-member-may-return.md`): an associated type and a trait argument belong to the impl's header, so a member's result may not put a per-call origin there. `_impl_member_header_origin_check` (`src/evaluator/values/impl.yo`) is called for every function member on both impl paths, beside the older check:

- `_eval_entry_associated_types` evaluates a trait entry's associated types before its other members, so the order the impl writes them in does not matter.
- `_type_origin_excess` walks the impl member's result and the trait member's in parallel. The trait's side is read as declared: `Self` and an associated type are replaced on the way, and a name found inside one is an origin of the impl, never a parameter of the trait's signature.
- An origin compares by what it means: an origin of the impl's scope by name, a parameter's place and a member's own `generic(q : Origin)` by the parameter positions that spell it. `self`'s own place and an origin inside `self`'s type are therefore two origins, except where the trait itself spells `self` (O7: such a result may point where `self`'s references do).
- An elided reference in a trait argument (`Tr(&i32)`) is a fresh origin of the header (`_trait_with_rigid_arguments`); one in an associated type stands for the origins `Self` and the trait arguments carry, `static` when there are none. Neither ever names `self`'s place.
- A reference the trait's member writes itself (`-> &Self.Output`) lends a place in the receiver, so an elided origin below it in the member's result is what the receiver's type carries. This holds only when the receiver is the one parameter with an origin, and below a `&mut` only when the header has at most one (`o7c-item-under-the-traits-*.yo`).
- An associated type is read from the trait entry being checked, not from the first impl the registry finds, so a sub-trait and a supertrait that share a label do not read each other's.
- A supertrait's associated type is read from that trait's impl over the same type constructor, its origins mapped to this impl's by position (`_abstract_associated_type`, `_with_origins_mapped`): a registry match binds no origin and hands back the names the other impl wrote. An elided origin there is what `Self` carries, never an argument of the sub-trait (`o7c-supertrait-*.yo`).
- `static` names nothing, so any origin the impl's result holds there is refused. Below a `&mut` pointee or an `UnsafeCell` neither side may name an origin the other leaves out.
- A parameter of the member that takes only `static`, or only an origin the impl fixes, must admit every origin the trait's callers may pass.
- Two types of different shapes have no positions in common; the impl's may then hold no origin.

The older check (`fn_result_origin_wider`) stays: it is the rule for function values too, where `fn_static_origin_excess` adds the positions one side of which spells `static`.

A parameter of a generic impl's member that repeats an associated type over an origin of `Self` (`put : fn(self : &mut Self, v : &(i32, q))` under `Item : &(i32, q)`) is still refused by `fn_param_origins_narrower`, which compares against the unread associated type. That is stricter than needed and not changed here.

The bound a trait puts on an associated type is a separate hole: `issues/fixed/2026-12-22-an-impls-associated-type-is-not-checked-against-the-traits-bound-on-it.md`.

## Same gap, found from the call side

An impl that lends its receiver's own field as an elided associated type or trait argument (`Item : &i32`, `Pull(&i32)`) is the same hole: `o7-own-field-as-item-stored.yo` and `o7-own-field-as-item-extended.yo` (std's `extend` over such an iterator) were accepted by v0.2.91. All `o7-own-field-as-*` rows are now E0923 at the member.

## Test

`tests/origins/unsound/o7-assoc-*.yo`, `o7-supertrait-assoc-*.yo`, `o7-static-*.yo`, `o7-swapped-tuple-positions.yo`, `o7-param-static-under-assoc.yo`, `o7-renamed-signature-pos.yo`, `o7-own-field-as-*.yo`, `o7c-*.yo` and `fn-value-static-*.yo`; the reproducer is `o7-assoc-item-leaves-out-origin.yo`.
