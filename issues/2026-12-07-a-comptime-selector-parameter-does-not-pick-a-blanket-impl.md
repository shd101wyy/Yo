# A comptime selector parameter does not pick a blanket impl

**Severity:** S2 — a trait whose method takes its type argument as a defaulted comptime parameter (`Into`'s
`into(self, (comptime(_To) : Type) = To)` shape) cannot dispatch to a blanket impl of it: E0610, "Value mismatch for
parameter". It is why STD_RUST_ALIGNMENT's `Borrow(Q)` was built as `Equivalent(K)`.

- Filed: 2026-12-07 by lane v86-p2 (STD_RUST_ALIGNMENT P-2, the `Borrow` group), with the v0.2.84 seed and with a
  stage 1 of develop `d52db8f1b` plus the regex group (same result).
- Status: open.

## Reproducer

```yo
{ String } :: import("std/string");
{ assert } :: import("std/assert");
Bw :: (fn(comptime(Borrowed) : ?Sized) -> comptime(Trait))(
  trait(bw : (fn(self : &Self, (comptime(_B) : ?Sized) = Borrowed) -> &Borrowed))
);
impl(generic(T : ?Sized), T, Bw(T)(bw : ((self, _) -> self)));
impl(String, Bw(str)(bw : ((self, _) -> &self.as_str())));
main :: (fn() -> unit)({
  s := String.from("abc");
  x := s.bw(str);
  assert(x == "abc", "the concrete impl is picked");
  y := s.bw(String);
  assert(y.* == `abc`, "the blanket identity impl is picked");
});
export(main);
```

```
error[E0610]: No matching call found: every overload candidate was rejected, and the closest one failed with:
Value mismatch for parameter "_B"
String
  --> s.bw(String)
```

`s.bw(str)` (the concrete impl) is accepted; `s.bw(String)` (the blanket's instantiation at `T := String`) is not.
Without the selector, `K.bw(&k)` in a generic body bound by `where(K <: Bw(Q))` takes the first impl of `Bw` on `K`
(the identity) instead of the bound's `Bw(Q)`, and at `K := String, Q := str` it is E0601 ("&String is not &str").

## Root cause

Not traced. The candidate's default for `_B` is the blanket's unsubstituted binder `T`, and the selector value
`String` is compared against it before `T` is bound from the receiver.

## Fix sketch

Bind the blanket's binders from the receiver before comparing a comptime parameter's value with its default. A test:
the reproducer above. With it, `Borrow(Q)` (Rust's `K: Borrow<Q>` lookups) can be written as Rust has it.
