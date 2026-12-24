# A reference out of an `Option(&T)` is a function's result only through a written `match`

**Severity:** S3 (a sound program is refused; the `match` is accepted)

**Status: OPEN** (2026-12-24). It belongs to the origin classes that the loan-facts pass decides
(`plans/backlog/LOAN_FACTS_PASS.md`): no change to the tree walk is planned.

## Reproducer

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
by_match :: (fn(xs : &ArrayList(String), i : usize, d : &String) -> &String)(match(xs.get(i), .Some(s) => s, .None => d));
by_unwrap :: (fn(xs : &ArrayList(String), i : usize) -> &String)(xs.get(i).unwrap());
by_operator :: (fn(xs : &ArrayList(String), i : usize, d : &String) -> &String)(xs.get(i) ?? d);
by_local :: (fn(xs : &ArrayList(String), i : usize, d : &String) -> &String)({
  o := xs.get(i);
  match(o, .Some(s) => s, .None => d)
});
```

`by_match` is accepted. `by_unwrap` and `by_operator`:

```text
error: This function returns `&String`, a projection: its result is a reference: a place of type `String` written `&place`, or a reference binding (`x` for `x : &String`), and this body has type `&String`.
```

`by_local`:

```text
error[E0912]: A projection yields a place reached from one of its `&`/`&mut` parameters, and `s` binds a reference out of `o`, which borrows none of them: its storage ends with the call.
```

A chain that binds a reference has the same limit: `x := cond(c => (xs.get(i) ?? d), true => d);` is E0926 at the
last `d`, as `x := cond(c => try(xs.get(i)), true => d);` is.

## Cause

A projection's body is rewritten before it is evaluated (`_projection_tail`, `src/expr.yo`): each result position
becomes the address of the place written there. A method call and an operator give a reference *value*, which is no
place, and are left as they are. The payload of a local `Option(&T)` is judged by the storage of the local, not by the
origin its type carries. A `??` needs both: its lowering binds the left side to a hidden local.
