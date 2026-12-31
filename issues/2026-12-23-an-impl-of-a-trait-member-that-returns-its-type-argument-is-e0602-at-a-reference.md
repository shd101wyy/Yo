# An impl of a trait member that returns the trait's type argument is E0602 when the argument is a reference

**Severity:** S2: a valid program is refused, and no spelling of the impl is accepted.

- Filed: 2026-12-23, found while probing `Dyn` types over a trait with an argument. Status: open. Run on a build of develop 839773d6e6.

## Reproducer

`issues/repros/2026-12-23-an-impl-of-a-trait-member-that-returns-its-type-argument-is-e0602-at-a-reference.yo`:

```yo
{ println } :: import("std/fmt");
Src :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(get : (fn(self : &Self) -> T)));
C :: struct(n : i32);
impl(C, Src(&(str, static))(get : (fn(self : &Self) -> &(str, static))("kept")));
main :: (fn() -> unit)({
  c := C(n : i32(1));
  println(c.get());
});
export(main);
```

```text
error[E0602]: Type "C" does not implement required trait "(get : fn(self : &Self) -> &str)" as written: member "get" has type fn(self : &C) -> (&str), but the trait requires fn(self : &C) -> &str
```

| Variant | Result |
| --- | --- |
| `-> (&(str, static))` in the impl | the same error |
| an associated type instead of an argument, `-> Self.Item` with `Item : &(str, static)` | the same error |
| `Src(i32)` | accepted |
| `-> Option(T)` with the same argument | accepted |

## Root cause

Not looked into. The message shows that the two results differ in their slot: the trait's `T`, with the argument put in, is read as a projection (`-> &str`), and the impl's result as a reference that is returned as a value (`-> (&str)`).
