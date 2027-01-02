# A reference out of an `Option(&T)` is a function's result only through a written `match`

**Severity:** S3 (a sound program is refused; the `match` is accepted)

**Status: OPEN** (2026-12-24). It belongs to the origin classes that the loan-facts pass decides
(`plans/backlog/LOAN_FACTS_PASS.md`). `by_local` is accepted since the tree walk is gone
(v0.2.100, `tests/origins/accepted/a-reference-out-of-a-local-option-is-the-result.yo`). `by_unwrap` is still refused,
and so is a name that holds the reference a generic call gave: `q := hand_back(s); q` with
`hand_back :: (fn(generic(T : Type), v : T) -> T)(v)` in a function of result `&i32`.

## Reproducer

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
by_match :: (fn(xs : &ArrayList(String), i : usize, d : &String) -> &String)(match(xs.get(i), .Some(s) => s, .None => d));
by_unwrap :: (fn(xs : &ArrayList(String), i : usize) -> &String)(xs.get(i).unwrap());
by_local :: (fn(xs : &ArrayList(String), i : usize, d : &String) -> &String)({
  o := xs.get(i);
  match(o, .Some(s) => s, .None => d)
});
```

`by_match` is accepted. `by_unwrap`:

```text
error: This function returns `&String`, a projection: its result is a reference: a place of type `String` written `&place`, or a reference binding (`x` for `x : &String`), and this body has type `&String`.
```

`by_local`, until v0.2.99:

```text
error[E0912]: A projection yields a place reached from one of its `&`/`&mut` parameters, and `s` binds a reference out of `o`, which borrows none of them: its storage ends with the call.
```

A chain that binds a reference has the same limit: `x := cond(c => try(xs.get(i)), true => d);` is E0926 at the
last `d`.

## Cause

A projection's body is rewritten before it is evaluated (`_projection_tail`, `src/expr.yo`): each result position
becomes the address of the place written there. A method call gives a reference *value*, which is no place, and is
left as it is. The payload of a local `Option(&T)` is judged by the storage of the local, not by the
origin its type carries.
