# A coroutine returned by a trait's default, or by a generic `impl`'s arrow member, cannot be resumed

**Status:** fixed (after v0.2.94, in v0.2.95; the commit was not pinned). Test: `tests/coroutines.test.yo`, "a coroutine of a trait default and of a generic impl's arrow member resumes".

**Severity:** S2: a valid program is refused, with a message about two unrelated types.

Found 2026-12-22 by lane v93-inherited-yields; the same on develop at `7d40b75293` and with the compiler of #2637.

## Reproducer

```yo
{ println } :: import("std/fmt");
T :: trait(
  tag : (fn(self : &Self) -> i32),
  (m : (fn(self : &Self, d : i32) -> (c : Impl(Coroutine(i32)(Yield := i32, Return := i32))))) ?= (
    (self, d) -> coro({ d }(a : i32) => {
      b := yield(d);
      b
    })
  )
);
S0 :: struct(a : i32);
impl(S0, T(tag : (fn(self : &Self) -> i32)(self.a)));
main :: (fn() -> unit)({
  x := S0(a : i32(1));
  mut(it) := x.m(i32(0));
  println(`${match(it.resume(i32(3)), .Yielded(z) => z, .Complete(z) => z)}`);
});
export(main);
```

```text
error: Cannot unify incompatible struct types: "S0" and "coro@fixme.yo:5:15"
  |   println(`${match(it.resume(i32(3)), .Yielded(z) => z, .Complete(z) => z)}`);
  |                    ^^
```

A `fn(...)` literal as the default does the same, and so does an arrow member of `impl(generic(U : Type), S0(U), …)`.
Right: the same members with `gen` and an `Iterator` result, and a `coro` member of an `impl` for a plain type.

## Root cause

Not traced. The error is at `it.resume`, not at the `impl`: resolving `resume` on the result unifies the coroutine
with the type the member belongs to, which is what `Self` was where the result type was evaluated.
