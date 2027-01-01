# An impl over a number cannot give its trait a type that it makes of the number

**Severity:** S2 (a valid program is refused)

**Since:** v0.2.97 at the latest (the C does not compile there); older releases were not tried.

```yo
{ println } :: import("std/fmt");
First :: (fn(comptime(I) : Type) -> comptime(Trait))(trait(first : (fn(self : &Self) -> I)));
Tail :: (fn(comptime(N) : usize) -> comptime(Type))(struct(items : Array(u8, N)));
impl(generic(N : usize), Tail(N), First(Tail(N))(first : (self -> Tail(N)(items : self.items))));
main :: (fn() -> unit)({
  t := Tail(usize(3))(items : [u8(1), u8(2), u8(3)]);
  println(`${t.first().items(usize(2))}`);
});
export(main);
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on this body (pass=skip:refused)
```

It is the same for another constructor over `N`. `First(Array(u8, N))` is right. A default
member of such a trait that only takes `size_of(I)` read `0` up to v0.2.98; it ends with the
same code now.

## Cause

The instance's types come from a substitution, which does not enter a struct for the number
(`_without_len_vars`, `src/types/substitution.yo`): the instance of `Tail(N)` for `N := 3`
has to be made by its constructor.
