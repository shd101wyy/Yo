# A future that nothing awaits reads, when it is dropped, a reference that has ended

**Severity:** S1 (memory safety): a program without `unsafe` that both borrow checkers accept reads
freed memory.

Found 2026-12-29; v0.2.96 has it as a known issue. v0.2.95 refused the program with E0909, before
such a future could be bound and returned.

## Reproducer

`tests/origins/unsound/future-drop-reads.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
D :: struct(v : &str);
impl(D, Drop(drop : (fn(self : &mut Self) -> unit)(println(self.v))));
mk :: (fn(s : &String, io : Io) -> Impl(Future(usize)))({
  d := D(v : s.as_str());
  io.async({ d }(_io : Io) => d.v.len())
});
main :: (fn(io : Io) -> unit)({
  mut(s) := String.from("hello heap string");
  f := mk(&s, io);
  s = String.from("other");
  println(&s);
});
export(main);
```

`yo check` accepted it, with `YO_BORROW_FACTS=pass` and with `off`. AddressSanitizer:
`heap-use-after-free`, from `D`'s `drop` at the end of `main`, which drops `f`. With
`io.await(f)` after the write both checkers refuse the program: the loan is known, and only the
drop was not a use of it.

## Root cause

The end of a value's life is a use of the places its type's origins name when its drop runs a
destructor that can read them (`type_reaches_user_drop`, `src/types/utils.yo`; both checkers ask
it). The walk goes through the type. An `io.async` future's type is an opaque type with no
hidden type behind it: the evaluator records which instance it is, and the frame is laid out by
codegen. The walk read "no hidden type" as "reads nothing".

A generator had the same question and an answer: its frame's types are asked when its type is
made (`note_gen_drop_uses_roots`). A closure's hidden type is its capture record, which the walk
enters.

## Fix

`io.async` records what its future captured (`note_future_captures`), and the walk asks that record:
a future counts exactly when a captured value has such a destructor. One that captures a plain
`&T`, or an owned value with a `Drop`, is as free as before. An opaque type that carries an origin
and has neither a hidden type nor a record counts as reading what it borrows.

The captures are all that the drop of such a future drops. A future that a scope drops has not
started: `io.await` takes the one it starts, a scoped task is joined on every path (E0938), and a
future that borrows cannot be spawned (E0909). So a value that the body makes when it runs, even one
it would keep over an `io.await`, does not count
(`tests/origins/unsound/future-drop-reads-kept-local-pos.yo`).

## How wide it was

One program for each shape, made by a function that takes `&s`, then a write of `s`. "D" captures a
value whose `Drop` reads the reference, "plain" captures the reference itself.

| The value dropped at the end of the block | D, before | D, now | plain, now |
| --- | --- | --- | --- |
| a future: of a function, of a generic one, of one declared later, passed on by another function, over a closure value, in a tuple, captured by a second future | accepted, use after free | E0911 | accepted, clean |
| a closure, a generator, a coroutine, an iterator adapter over a closure, an `Impl(Trait)` | E0911 | E0911 | accepted, clean |
| `BoxFuture`, an `Option`, a list or a struct of a future, a struct of a closure, `Box(Dyn(Fn))` | E0909 | E0909 | E0909: the holder itself is refused |
| `io.spawn(f)` | E0909 | E0909 | E0909 |
| `h := io.spawn_scoped(f)`, not joined | E0938 | E0938 | E0938 |

A future with such a capture that is awaited inside a branch is right, whether the other branch drops
it or awaits it too, and the loan-facts pass accepts it. The tree checker, which has to accept too
until it is deleted, now refuses a later write of `s` (E0911), as it does for any holder with such a
`Drop` that moves in a branch (`future-drop-reads-one-branch-pos` in `tests/origins/BOTH-REFUSE.tsv`).
v0.2.96 accepted both. Until it is repaired, make and await the future in a block of its own, which
ends before the write.
