# A callee that stores a lend of its own argument into it leaves the argument free

**Severity:** S1: safe code reads freed memory, and `yo check` accepts it.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/self-borrow-through-an-exclusive-lend.yo` (E0911), `tests/origins/unsound/k1-cell-payload-mut-escapes.yo` (E0912).

Found on 2026-12-26 by lane loans-solve, reading what the loans pass refuses in `unsound/k1-cell-payload-mut-escapes`
beside the refusal its row is about. The released v0.2.94 accepts the program, and so does the tree checker of
a8a5ce41d6. The loans pass refuses it (E0911, rule C1, at the write and at the read).

## Reproducer

`tests/origins/facts/review/self-borrow-through-an-exclusive-lend.yo`; its accepted twin has `-pos`, where the lend
elides its origin and the callee stores another argument.

```yo
{ println } :: import("std/fmt");
link :: (fn(generic(q : Origin), n : &mut(Tuple(Box(i32), Option(&(i32, q))), q)) -> unit)({
  n.1 = .Some(&n.0.*);
});
main :: (fn() -> unit)({
  mut(n) := (Box.new(i32(7)), Option(&i32).None);
  link(&mut n);
  n.0 = Box.new(i32(9));
  match(n.1, .Some(v) => println(&v.*), .None => ());
});
export(main);
```

Check it where it is: copied into `tmp/`, the written-spec rule (E0953) refuses it first. Compiled with
`--sanitize address --optimize 0 --cc clang` and run, v0.2.94 and a8a5ce41d6 both give:

```text
ERROR: AddressSanitizer: heap-use-after-free
```

## Root cause

`link` is right: `n` is lent for `q`, so a borrow of `n.0` may be stored where `q` is written. What follows from that
signature is the caller's part: after the call `n` holds a borrow of itself for as long as `n.1` is live, so nothing but
that borrow may reach `n` again (rustc: E0506 at the write, for `&'q mut (Box<i32>, Option<&'q i32>)`). At the call
`lend_through` (`src/evaluator/calls/function.yo`) joins into a `&mut` holder what the OTHER arguments may carry over
the same origin, and does not count the lend of the holder itself, whose own origin is `q` too.

`issues/fixed/2026-12-22-a-call-with-two-mut-holders-over-one-origin-makes-one-borrow-itself.md` is the reverse: there the
lend's origin is elided and the checker does count it.

## Fix direction

The loans pass relates the origin of the lend and the origin inside the pointee as the signature writes them, so B4
closes this. A fix in the tree checker would join the argument's own place into the holder exactly when the parameter's
outer origin is the one that its pointee names.
