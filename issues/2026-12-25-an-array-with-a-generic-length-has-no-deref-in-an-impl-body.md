# In an impl body, `Array(i32, N)` with a generic `N` implements no trait of `Array(T, N)`

**Severity:** S3 — a valid program is refused at compile time, with a message about something else. There is a
workaround: a generic function (its body is checked at the call), or a generic element type beside the length.

**Status:** OPEN. Found 2026-12-25 while declaring `Index`'s bound (PROOF_KERNEL K-D14). The v0.2.93 seed has it too.

## Reproducer

`issues/repros/2026-12-25-an-array-with-a-generic-length-has-no-deref-in-an-impl-body.yo`:

```yo
{ println } :: import("std/fmt");
impl(
  generic(N : usize),
  Array(i32, N),
  item_count : (fn(self : &Self) -> usize)((self.*.*).len())
);
main :: (fn() -> unit)({
  arr := [i32(1), i32(2), i32(3),];
  println(arr.item_count());
});
export(main);
```

```text
error[E0920]: `self` is a `&` borrow: a borrow reads as its value, and `.*` does not apply to a borrow.
```

Expected: `3`. The same body in a free function `fn(generic(N : usize), a : &Array(i32, N))` compiles and runs, and so
does the impl over `Array(T, N)` with `T` generic. A bound says it directly: passing `self` to a parameter with
`where(X <: Deref)` in that body is E0602, "Type Array(i32, N) does not implement required trait Deref".

## Cause

`_synthesize_types_impl`'s array case (`src/evaluator/types/synthesizer.yo`) binds the pattern's length variable only
when the given length is a number. Where the impl's body is checked, the given length is the variable `N` itself, so the
pattern's `N` stays unbound, `try_match_generic_impl` finds a binder without a value, and no impl of `Array(T, N)`
matches. `self.*.*` then finds no `Deref` and falls to E0920, whose message is about another mistake.
