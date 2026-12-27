# A generic `Clone` of any struct refuses the clone of a global `String`

**Severity:** S2 (a right program is rejected). Fixed in v0.2.95; v0.2.94 has it.

```yo ignore
{ String } :: import("std/string");
Tag :: (fn(comptime(T) : Type) -> comptime(Type))(struct(id : i32));
impl(generic(T : Type), Tag(T), Clone(clone : (fn(self : &Self) -> Self)(Self(id : self.id))));
(mut(g) : String) = String.from("a");
set :: (fn() -> unit)({
  g = String.from("b");
});
get :: (fn() -> String)(g.clone());   // E0916
```

It also refused a file that `yo check` read after another file with such an impl:
`yo check tests/copy-trait.test.yo tests/package-tree-hash.test.yo`.

## Cause

`G.clone()` on a `mut` global is allowed when it runs no `Clone` a user wrote.
`type_has_user_clone_impl` (`src/evaluator/values/impl.yo`) asked each
hand-written generic `Clone` whether the root shape of its receiver could match.
That test is a prefilter for impl lookup, where "could match" is the safe answer:
a struct returned by a type function has no name, so it could match any type.

## Fix

`_receiver_could_be`: a struct pattern names only an instance of its own type
function, an enum pattern only one of its declaration.

Test: `tests/global-clone-beside-a-generic-clone.test.yo`; the refusals stay in
`tests/global-lend.test.yo`.
