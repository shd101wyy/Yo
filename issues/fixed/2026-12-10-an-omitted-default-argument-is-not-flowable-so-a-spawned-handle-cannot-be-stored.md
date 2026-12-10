# An omitted default argument is not flowable, so a spawned handle cannot be stored

**Status:** FIXED 2026-12-10 (v0.2.87, `v0287/d2`), in the change that found it.

**Severity:** S2 — once the prelude declares `(alloc : Option(Allocator)) ?= .None` on `io.spawn`
(step D-2 of `issues/fixed/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`),
storing the handle of a spawn that leaves `alloc` out (`hs.push(io.spawn(f))`) is a false
use-after-free error, so the common fan-out shape does not compile.

**Found by:** `yo check ./src` with the v0.2.86 seed on the D-2 prelude (`src/resolver.yo`
`_resolve_round`, `src/build-runner.yo`'s batch), then reproduced alone.

## Reproducer

`tmp/fixme.yo`, checked against the D-2 prelude:

```yo
{ ArrayList } :: import("std/collections/array-list");
one :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(1)));
main :: (fn(io : Io) -> unit)({
  mut(hs) := ArrayList(JoinHandle(i32)).new();
  mut(i) := i32(0);
  while(i < i32(3), i = (i + i32(1)), {
    hs.push(io.spawn(one(io)));
  });
});
export(main);
```

```text
error: Passing '(io.spawn)(one(io))' (type 'JoinHandle(i32)') to a call that can store it through 'hs': the value carries a raw pointer in its representation, so it must be rooted in storage that outlives 'hs'. The argument is not flowable:
  (io.spawn)(one(io))

This would let the pointer outlive its backing storage through 'hs', a use-after-free.
```

## Root cause

`is_flowable_expr` (`src/types/flowability.yo`, rule R3) judges a call whose result carries a raw
pointer by its arguments: each parameter that can be a slice source (`Option(Allocator)` is one)
needs a flowable argument. It read the arguments as written, so a parameter the call leaves out had
no argument and the call was judged not flowable. Rule 3 of the default-parameter ruling says an
omitted argument is the call with the default written, and a default is a compile-time known value,
which is flowable. Writing the default did not help either: a variant written without a payload
(`alloc : .None`, a `.`/1 call) was judged as a constructor whose one argument is the variant's
name, an atom with no binding, so it was not flowable, while `Option(Allocator).None` passed.

## Fix

For a parameter with no written argument, R3 reads the call's bound argument
(`runtime_arg_exprs_in_order`, which carries the default) and judges that. A variant written
without a payload (`.None`) is flowable: its value is its tag, which carries no pointer.

The v0.2.86 seed, which builds the compiler, still has the old rules, so the two compiler sites that
store a spawned handle write `alloc : Option(Allocator).None` until `SEED_VERSION` carries the fix
(`plans/backlog/SEED_VERSION_AUTOMATION.md`, the D-2 entry).

## Verification

`tests/async/join-handle.test.yo`, "A spawn that leaves alloc out, or writes it, returns a handle a
collection may hold" (both spellings of `alloc`, and `alloc : .None`), fails to check before the fix
and passes after; the stored spawns in
`tests/async/combinators.test.yo` pass again.
