# A check is reported `proved` over a destructor that keeps the address of a local, and it fails at run time

**Severity:** S1 (a false "proved"). No program changes today, because a proved check still runs. From
PROOF_KERNEL's step KE it would be erased.

**Found:** 2026-12-30, on the first batch of v0.2.98, while asking why `ArrayList.try_push` is not proved for an element
type with a destructor.

## Reproducer

```yo
{ println } :: import("std/fmt");
(mut(kept_at) : ?*u32) = .None;
D :: struct(n : u32);
impl(
  D,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      kept_at = .Some(unsafe(addr_of(self.n)));
    })
  )
);
poke :: (fn() -> unit)(
  match(
    kept_at,
    .Some(p) => unsafe({
      p.* = u32(99);
    }),
    .None => ()
  )
);
dropped :: (fn(ensures(same)) -> (same : bool))({
  mut(x) := D(n : u32(1));
  consume(x);
  x = D(n : u32(2));
  poke();
  x.n == u32(2)
});
main :: (fn() -> unit)(println(`${dropped()}`));
export(main);
```

`yo check <file> --report` says `dropped: ensures: proved`, and the compiled program ends with
`ensures failed: same`.

## Root cause

`_note_lends` in `src/verifier/yir/gen.yo` finds the locals whose address was ever available. It looked for the statements that
make a reference or an address. A `drop` statement makes neither, but the destructor it runs is handed a `&mut` of the value. So a write
through the kept address left the local's value as it was. The same happens when the local is dropped on one way only, when the
value with the destructor is a part of the dropped one, in the body of a callee that is walked, and in a loop.

## Fix

`_note_lends` had a list of statements that make an address, and the destructor was not on it. It is now a `match` over every kind of
statement, rvalue and callee with no arm for the rest, so a new kind does not compile until it is decided, and what cannot be told
counts as lent ([`PROOF_KERNEL`](../../plans/backlog/PROOF_KERNEL.md) §11.3, "Who has the address of a local"). A drop with
glue lends the local, unless only drops lie between it and the end of the local's storage.

**Tests:** `tests/prove-yir/destructors.yo`: five programs that fail at run time and that were all reported `proved`, and one
that is right and stays proved. `tests/prove-yir/escapes.yo`: 81 programs, nine ways out for an address, each kept in three
places and on three kinds of path; all fail at run time, and six of them, the destructor's, were reported `proved`. Both are judged by Z3 in
`tests/internal/prove-yir.test.yo`.

The published v0.2.97 reports the reproducer `proved` too.
