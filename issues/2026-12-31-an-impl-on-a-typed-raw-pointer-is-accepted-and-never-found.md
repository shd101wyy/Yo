# An `impl` on `*(i32)` is accepted and never found

**Severity:** S2

```yo
{ println } :: import("std/fmt");
P :: trait(p : (fn(self : &Self) -> i32));
impl(*i32, P(p : (self -> i32(5))));
main :: (fn() -> unit)({
  (mut(x) : i32) = i32(7);
  q := unsafe(addr_of(x));
  println(`${q.p()}`);
});
export(main);
```

```
error[E0610]: No method "p" on *(i32): the type has no field or method with that name.
Receiver slot types probed: *(i32), &*(i32), &mut *(i32), &&*(i32).
```

The `impl` itself gives no error. A bound and a `Dyn` do not find it either
(`where(T <: P)` at `T := *(i32)` is E0602, `dyn(Box.new(q))` says that `*(i32)` does
not implement `P`). The method is not found on `*(bool)` and `*(void)` either. `impl(generic(T : Type), *(T), P(...))` is found.

With the two of them, `impl(*(i32), P(...))` and `impl(generic(T : Type), *(T), P(...))`,
the program prints what the second one returns. Two such impls on `i32` and `T`, or on
`&i32` and `&T`, are E0612 ("A type implements a trait at most once"), so the first one
is not in the table that this check reads.

Seen with a compiler of `try/v99-b1`; not looked into further. The registration of an
`impl` on a type that is no nominal, and the pointer arm of the method lookup in
`src/env.yo` (`is_pointer_type(&receiver_type)`), are the places to start.
