# A constant of a generic type's own beside a trait's constant of that name is refused

**Severity:** S2: a valid program is refused, with a wrong reason.

**Status:** OPEN. Found 2027-01-02. v0.2.98 has it too.

```yo
{ println } :: import("std/fmt");
Say :: trait(C : i32);
Cat :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T));
impl(generic(T : Type), Cat(T), Say(C : i32(1)));
impl(generic(T : Type), Cat(T), C : i32(5));
main :: (fn() -> unit)(println(`${Cat(u8).C}`));
export(main);
```

```text
error[E0610]: No method "to_string" on (Cat(u8).C): the type has no field or method with that name.
```

It should print 5, as it does for a type without parameters: on a type, `T.C` is the type's own constant before a trait's (`TRAIT_COHERENCE.two-bounds`).

A second form, with the two constants: in a third member of the impl, `OWN : Self.C` is accepted and a read of `Cat(u8).OWN` at run time is E1301.

**Workaround:** `(Cat(u8) <: Say).C` for the trait's; another name for the type's own.

## Cause

`_evaluate_property_access_node` (`src/evaluator/exprs/property-access.yo`) takes a member of a generic impl when there is one candidate. Two are left to the call, which picks by the arguments; a constant has no call.
