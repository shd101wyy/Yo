# A `Dyn` calls the member of another impl of the same generic trait

**Severity:** S1: a program without `unsafe` reads an `i32` as a `String`.

Found 2027-01-02 on `v02100/dyn-entry-origins`; v0.2.99 has it too.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Sink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(take : (fn(self : &Self, v : T) -> unit)));
Two :: struct(n : i32);
impl(Two, Sink(&(String, static))(take : ((self, v) -> println(`string ${v.len()} ${v.*}`))));
impl(generic(q : Origin), Two, Sink(&(i32, q))(take : ((self, v) -> println(`i32 ${v.*}`))));
feed :: (fn(generic(q : Origin), s : &Dyn(Sink(&(i32, q))), v : &(i32, q)) -> unit)(s.take(v));
main :: (fn() -> unit)({
  t := Two(i32(1));
  x := i32(3);
  feed(dyn(&t), &x);
});
export(main);
```

It is accepted, and the vtable of `Dyn(Sink(&(i32, q)))` holds the member of the impl for `&(String, static)`:

```text
ERROR: AddressSanitizer: stack-buffer-overflow
READ of size 24
```

`Two` has the trait for two arguments, by an impl with no binder and by one over an origin. The `Dyn` is over the second, and the wrapper calls the first, with a cast of the argument. Where the cast is no C (`Sink(i32)` beside `Sink(Option(&(i32, q)))`) the C compiler refuses the right program.

Two impls that both have an origin binder, and two that both have none, give the right member.

Not repaired: the place in the compiler that picks the member has not been looked for.
