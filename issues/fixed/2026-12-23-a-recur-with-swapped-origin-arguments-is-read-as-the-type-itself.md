# A `recur` with other origin arguments than the constructor's own is read as the type itself

**Severity:** S1: `yo check` accepts a program that returns a reference of one origin under another one's name.

- Filed: 2026-12-23, found by lane `loans-relate`. Fixed 2026-12-25 (E0958).

## Reproducer

`issues/repros/2026-12-23-a-recur-with-swapped-origin-arguments-is-read-as-the-type-itself.yo`, in short:

```yo ignore
Nd :: (fn(comptime(p) : Origin, comptime(q) : Origin) -> comptime(Type))(
  struct(a : &(String, p), b : &(String, q), next : Option(Box(recur(q, p))))
);
next_a :: (fn(generic(p : Origin, q : Origin), n : &Nd(p, q), d : &(String, p)) -> &(String, p))(
  match(&n.*.next, .Some(m) => &m.*.*.a.*, .None => d)
);
```

The next node is an `Nd(q, p)`, so its `a` points into `q`, and `next_a` says `p`. `yo check` exits 0. The C it emits does not compile, so nothing was run.

## Root cause

While a constructor evaluates its body, a call of itself is served the type in progress, whose self shell carries no type arguments. The memo compares arguments without their origins, so `recur(q, p)` is the same type as `recur(p, q)`, and the swap is written nowhere.

## Fix

A type that holds itself, by `recur` or by name, gives itself its own origin parameters, each at its own place; anything else is E0958 at the call (`_recursive_origin_changed` in `src/evaluator/calls/comptime-fn.yo`). The check stands where the type in progress is served. A call that comes back through a second constructor (`Nd(p, q)` holds a `Bk(q, p)`, and `Bk(r, s)` an `Nd(r, s)`) is read back to the first one's names. `recur` in a type constructor that runs while a function body is validated took a short cut that answered with an unknown type; it now takes the path of the constructor's own name (`evaluate_recur`), so the check sees it there too. A link over other type arguments than the constructor's own, `recur(Option(T))`, keeps the short cut: it is another type, and may have no end. A type that swaps its origins from node to node is refused, not described: the shell has no place for its arguments.

## Test

`tests/origins/unsound/recursive-origins-{swapped,same-twice,union,static,mutual}.yo` are E0958. `recursive-origins-{own,own-read,own-name,static-argument,type-argument,mutual}-pos.yo` are accepted.
