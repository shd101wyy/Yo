# A check is reported `proved` over a global that is written through its address, or by its name behind a reference

**Severity:** S1 (a false "proved"). No program changes today, because a proved check still runs. From
PROOF_KERNEL's step KE it would be erased.

**Found:** 2026-12-30, by asking of every kind of place who can have its address, after
[the destructor's S1](./2026-12-30-a-check-is-proved-over-a-destructor-that-keeps-the-address-of-a-local.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
(mut(kept_at) : ?*u32) = .None;
(fixed : u32) = u32(5);
(mut(counter) : u32) = u32(5);
poke :: (fn() -> unit)(
  match(
    kept_at,
    .Some(p) => unsafe({
      p.* = u32(99);
    }),
    .None => ()
  )
);
unchanged :: (fn(ensures(same)) -> (same : bool))({
  before := fixed;
  poke();
  fixed == before
});
own :: (fn(p : &mut u32, ensures(r == u32(4))) -> (r : u32))({
  p.* = u32(4);
  counter = u32(9);
  p.*
});
main :: (fn() -> unit)({
  kept_at = .Some(unsafe(addr_of(fixed)));
  println(`${unchanged()}`);
  at := unsafe(addr_of(counter));
  println(`${unsafe(own(&mut at.*))}`);
});
export(main);
```

`yo check <file> --report` says `proved` for both `ensures`. `unchanged` fails its own at run time, and without that call `own` does.

## Root cause

Two places in `src/verifier/yir/gen.yo` took a global for a local of the body.

1. An immutable global counted as lent only when the body itself took its address. Any function can take it.
2. A write to a `mut` global by its name was no write to what a parameter points at: "nobody had its address when the body
   began" is true of a local alone. A callee that writes one by name did not count as a writer either (`_may_write_raw`).

## Fix

A global and a capture record count as lent from the start and as places that a parameter may name
([`PROOF_KERNEL`](../../plans/backlog/PROOF_KERNEL.md) §11.3, "Who has the address of a local").

**Tests:** `tests/prove-yir/globals.yo`: eleven programs that fail at run time, ten of them reported `proved` before (judged by Z3 in
`tests/internal/prove-yir.test.yo`).
