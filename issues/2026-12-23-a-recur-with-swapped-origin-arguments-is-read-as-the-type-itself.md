# A `recur` with other origin arguments than the constructor's own is read as the type itself

**Severity:** S1: `yo check` accepts a program that returns a reference of one origin under another one's name.

- Filed: 2026-12-23, found by lane `loans-relate`. Status: open.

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

## Fix direction

Planned: a wall that refuses a `recur` whose origin arguments are not the constructor's own parameters in order. The shell could carry the arguments later.

## Test

The reproducer as a must-reject row in `tests/origins/unsound/`, with `recur(p, q)` as its accepted twin.
