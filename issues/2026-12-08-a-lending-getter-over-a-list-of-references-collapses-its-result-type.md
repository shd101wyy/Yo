# A lending getter over a list of references collapses `&T` to `T` (`ArrayList(&(str, static)).get`)

**Severity:** S2 — `xs.get(i)` on a collection whose element is itself a reference is rejected; `xs(i)` is the workaround.

Found 2026-12-08 by lane v86-p1p4 while sweeping STD_RUST_ALIGNMENT P-1 (the getters lend: `get -> Option(&T)`).
Seen on the v0.2.84 seed and on a develop binary (b9ce676e7) with the P-1 std.

## Reproducer

`issues/repros/2026-12-08-get-on-a-list-of-references.yo` (needs the P-1 std, where `ArrayList.get` returns `Option(&T)`):

```yo
{ ArrayList } :: import("std/collections/array-list");
f :: (fn(values : &ArrayList(&(str, static))) -> bool)({
  v := match(values.get(usize(0)), .Some(s) => s.*, .None => "none");
  v == "a"
});
main :: (fn() -> unit)({
  mut(values) := ArrayList(&(str, static)).new();
  values.push("a");
  b := f(&values);
});
export(main);
```

```
error[E0601]: Incompatible types for field "value":
- Expected: &&str
- Given  : &str
    --> issues/repros/2026-12-08-get-on-a-list-of-references.yo:3:20
```

## What does and does not fail

| Variant | Result |
| --- | --- |
| `get`'s body `.Some(&self(index))`, `.Some(&_ptr.add(index).*)` or `.Some(self.index(index))` | the same E0601 |
| a non-generic `g :: (fn(x : &(&(str, static))) -> Option(&(&(str, static))))(.Some(x))` | checks |
| `values(i)` (the `Index` read of the element) | checks |

## Root cause (not located)

The declared result `Option(&T)` is instantiated at `T := &(str, static)` as `Option(&&str)`, but the value the
generic body builds is typed `Option(&str)`: in the specialized body the `&T` the body produces collapses one
layer (`&` of a place whose type is a reference reborrows it, and the specialized `&T` of the `.Some` payload
seems to follow the same rule), while the signature keeps both. The non-generic spelling keeps both layers, so
the collapse is in the generic instantiation of a reference to a type variable bound to a reference. Related:
`issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md` (the prelude
spells `Item := _RefTo(A)` to avoid a similar collapse).

## Workaround in the tree

`src/expr.yo`'s two lists of `&(str, static)` read `values(i)` (the loop bound already holds).

## Test

The fix adds the reproducer as a test row in `tests/collections/getters-lend.test.yo`.
