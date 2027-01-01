# A reborrow bound in an `io.async` trait default is E0911 at the borrow that made it

**Severity:** S3 — a valid provided method is rejected; binding the reborrow is avoidable by passing the expression
straight to the call, which is what `std/io`'s `Read.read_to_end` and `read_exact` do.

- Filed: 2026-12-16, by lane v91-p4r13 (STD_RUST_ALIGNMENT row 13), on `integ/v0290` `06323fc7f` (its stage-1
  binary) and on the v0.2.89 seed.
- Status: fixed in v0.2.100.

## Reproducer

`tests/origins/accepted/a-reborrow-bound-in-an-async-trait-default-is-e0911-at-its-own-borrow.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Tr :: trait(
  rd : (fn(self : &Self, bs : &mut [u8], io : Io) -> Impl(Future(usize))),
  (tail : (fn(self : &Self, buf : &mut ArrayList(u8), io : Io) -> Impl(Future(usize)))) ?=
    (
      (self, buf, io) ->
        io.async({ self : &self.*, buf : &mut buf.* }(io : Io) => {
          halves := buf.*.*.split_at_mut(usize(1));
          io.await(self.rd(halves.1, io))
        })
    )
);
Z :: struct(_x : i32);
impl(
  Z,
  Tr(
    rd : (fn(self : &Self, bs : &mut [u8], io : Io) -> Impl(Future(usize)))(io.async({ bs : &mut bs.* }(io : Io) => bs.len()))
  )
);
main :: (fn(io : Io) -> unit)({
  mut(v) := ArrayList(u8).new();
  v.push(u8(1));
  v.push(u8(2));
  v.push(u8(3));
  z := Z(_x : i32(0));
  println(&io.await(z.tail(&mut v, io)));
});
export(main);
```

```text
error[E0911]: Cannot read `buf.deref` here: `halves` borrows `((buf.deref_mut))()` with `&mut` and is still live, and a `&mut` borrow is exclusive: while it is live, `((buf.deref_mut))()`, the places inside it and the places containing it are reached only through `halves`.
   --> ...:9:27
 9 |           halves := buf.*.*.split_at_mut(usize(1));
   |                           ^^^^^
note: and is used again here, so it is live at the access:
   --> ...:10:28
10 |           io.await(self.rd(halves.1, io))
note: in `(z.tail)`, instantiated here
```

The access the error names is inside the expression that creates `halves`: the read of `buf.*` that the
`deref_mut` of `buf.*.*` goes through.

| Variant | Result |
| --- | --- |
| the reproducer (an `io.async` trait default, the reborrow bound to a name, a trait call on `self`) | E0911 |
| `(_, tail) := buf.*.*.split_at_mut(usize(1));` in place of `halves` | E0911 |
| `io.await(self.rd(buf.*.*.split_at_mut(usize(1)).1, io))`, nothing bound | compiles, prints `2` |
| the same body in a generic free function with `where(R <: Tr)` calling `r.rd(halves.1, io)` | compiles and runs |
| the same trait default without `io.async` (a synchronous `rd`) | compiles and runs |

## Root cause (not located)

Only the combination fails: a trait default (its body is checked per implementor, "instantiated here"), an
`io.async` body, and a binding that holds the reborrow while a method of the abstract `Self` takes it. The loan
of `halves` is live at its own creation, so the checker sees the binding's loan before the expression that makes
it, which points at the order in which the instantiated async body's statements are walked (the loan recorded by
a previous walk of the same statement, or the state-machine split's copy of it). The next step is to compare the
loans recorded at the statement for the reproducer and for the free-function variant.

## Fix and test

Fix the walk so a binding's loan starts after its initializer. Test: the reproducer as a case in
`tests/local-borrows.test.yo` that compiles and prints `2`; then
`std/io/index.yo`'s `read_to_end` and `read_exact` may bind the tail before the call again.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-reborrow-bound-in-an-async-trait-default-is-e0911-at-its-own-borrow.yo` (`scripts/origins-unsound.sh`).
