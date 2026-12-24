# A constructor field, a typed binding and a typed tuple slot take a value that their spelled origin does not name

**Severity:** S1: safe code reads freed memory. A type that says `&(str, x)` holds a reference into `y`, and every later read trusts the type.

**Found:** 2026-12-24, by lane `named-origins`, while testing `issues/fixed/2026-12-24-a-reference-read-out-of-a-list-by-index-holds-no-loan.md`. v0.2.92 accepts it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
main :: (fn() -> unit)({
  x := String.from("x, long enough to be on the heap");
  mut(out) := x.as_str();
  {
    y := String.from("y, long enough to be on the heap");
    slot := H(&(str, x))(v : y.as_str());
    out = slot.v;
  };
  println(out);
});
export(main);
```

`yo check` accepts it. Built with `--sanitize address`, it ends with `AddressSanitizer: heap-use-after-free` on v0.2.92. `yo check` also accepts:

```yo ignore
V :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : &(str, p)));
a := V(x)(v : y.as_str());
```

```yo ignore
(slot : Tuple(&(str, x), i32)) = (y.as_str(), i32(1));
```

The same store written as an assignment, `slot.v = y.as_str()`, is refused with E0923.

## Root cause

An assignment compares the places that a value holds with the origins that the holder's type spells (`_bind_join_subset_check` and `place_write_join`, `src/evaluator/utils.yo`). A slot that is filled where its holder is made has no such check: the constructor compares the argument with the field by type alone, and two references that differ in origin only are the same type (E0923 is raised by the flow checks, not by the type check). A read of `slot.v` then takes its loan from the field's type, which names `x`.

`issues/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md` is the same missing comparison for a value that has no place in the function at all: what `b.*` holds is the caller's, so the set of places is empty, and an empty set is taken for a value that borrows nothing.

## Fix direction

One rule for every slot that a value fills, wherever the slot is (a constructor's field, a variant's payload, a typed binding, a tuple or array slot, a store, a result): when the slot's type spells its origins, each place the value holds, and each origin that the value's own type spells, must be among them.
