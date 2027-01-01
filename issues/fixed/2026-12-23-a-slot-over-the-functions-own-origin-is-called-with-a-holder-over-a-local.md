# A function slot over the enclosing function's origin is called with a holder over a local

**Severity:** S2: a body is accepted that does not keep what its signature says. No unsound program was found: both ends read the origin as the call's own.

- Filed: 2026-12-23, from the probes for VERDICTS-135. Status: fixed in v0.2.100; the same on develop 29e52ed805 (2026-12-25). Run on a build of develop 839773d6e6 with the S1 fix of `issues/fixed/2026-12-23-a-field-of-a-second-generic-instance-names-the-first-ones-origin.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
World :: struct(tick : u64, load : i64);
Watcher :: (fn(comptime(o) : Origin) -> comptime(Type))(struct(w : &(World, o)));
each :: (fn(generic(q : Origin), f : Impl(Fn(h : Watcher(q)) -> i64)) -> i64)({
  a := World(tick : u64(0), load : i64(1));
  f(Watcher(a)(w : &a))
});
main :: (fn() -> unit)({
  n := each(h => h.w.load);
  println(&n);
});
export(main);
```

`q` is `each`'s own origin parameter, so its caller chooses it, and a local of `each` is never within it. The call `f(Watcher(a)(w : &a))` is accepted. The same argument beside `out : &mut Option(Watcher(q))` is E0923, because `out` fixes `q`.

What was tried to make a callee keep the holder:

| The function given to the slot | Result |
| --- | --- |
| a closure that stores `h` through a capture `k : &mut keep` | E0923: `q` is an origin of the literal's per-call parameter |
| a closure whose own copy of a captured local takes `h` | accepted, and the copy ends with the closure |
| a function that keeps its argument, `fn(h : &(i32, static))`, for `Impl(Fn(...))` or a `fn` type, with `q` in another argument too | E0923: the slot lets its callers pass any origin |
| a function `fn(generic(q : Origin), h : Watcher(q), o : &mut Option(Watcher(q)))` called with `each`'s `out` | E0923 at the call in `each` |

So the slot means `Impl(Fn(generic(z : Origin), h : Watcher(z)) -> i64)`, whatever origin it names, and the name `q` in it says nothing.

## Root cause

Not looked into. `lend_through` fixes an origin parameter from a `&mut` argument only, and the slot's `q` is compared with nothing.

## Fix

Either the call is E0923, or a slot that names an origin of the enclosing function is refused with the per-call spelling as its help.

## Fix

The loan-facts pass compares the value with the declared origin and refuses it. The tree borrow checker, which accepted it, is deleted in v0.2.100.

Test: `tests/origins/unsound/slot-over-own-origin-given-a-local.yo` (E0912).
