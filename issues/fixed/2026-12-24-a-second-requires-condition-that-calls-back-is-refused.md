# A second `requires` condition whose function calls back is refused when it writes an alias of `bool` or is a member of a later impl

**Severity:** S3. A valid program that v0.2.92 compiled is refused. It needs a `requires` with two or more
arguments, of which one after the first calls a function defined later that calls the contracted function
back, and that function either writes a result other than the name `bool` or is a member of another impl
that stands later. Stating that condition first avoids both.
Found while `requires(cond, msg)` was built (`VERDICTS-112.requires-message`, v0.2.93).

## Reproducer

```yo
{ println } :: import("std/fmt");
Answer :: bool;
f :: (fn(n : i32, requires(n >= i32(0), ok(n))) -> i32)(cond((n == i32(0)) => i32(0), true => (n - i32(1))));
ok :: (fn(n : i32) -> Answer)(cond((n <= i32(0)) => true, true => (f(n - i32(1)) >= i32(0))));
main :: (fn() -> unit)(println(f(i32(2))));
export(main);
```

v0.2.92 prints `1`. Since `requires(cond, msg)`:

```text
cyclic definition: f (line 3) → ok (line 4) → f — a definition's value depends on itself. Function definitions may reference each other (their signatures bind before their bodies evaluate); a constant or type definition may not name itself. Anonymous `->`/`=>` function literals have no separately evaluated signature: write the recursive function as `(fn(...) -> R)(body)`.
  note: `ok` (line 4) was evaluated here because it is referenced before its definition in the source
```

The second shape, a member of a later impl of another type:

```yo
{ println } :: import("std/fmt");
Rng :: struct(lo : i32, hi : i32);
Two :: struct(inner : Rng);
impl(Two, len : (fn(self : &Self, requires(self.inner.lo >= i32(0), self.inner.ok())) -> i32)(self.inner.hi - self.inner.lo));
impl(Rng, ok : (fn(self : &Self) -> bool)(cond((self.lo == i32(0)) => true, true => (Two(inner : Rng(lo : i32(0), hi : self.hi)).len() > i32(0)))));
main :: (fn() -> unit)(println(Two(inner : Rng(lo : i32(1), hi : i32(4))).len()));
export(main);
```

v0.2.92 accepts it. Since `requires(cond, msg)`:

```text
error[E0610]: No method "ok" on Rng: the type has no field or method with that name.
Receiver slot types probed: Rng, &Rng, &mut Rng, &&Rng.
```

## Root cause

An argument of `requires` after a condition is a message when its type is `&str`. `_classify_clause_argument`
(`src/evaluator/clause-message.yo`) reads that type in a trial while the signature is read, before the
function itself is bound. The trial forces the definition of a function it calls, body included, and a body
that calls the contracted function finds it unbound.

`_calls_unforced_condition` skips the trial for a function that nothing has forced yet and that is written
`-> bool`, called by its name or as a member of the impl being read. It does not recognise an alias of
`bool`, a member of another impl, or a receiver that is not a plain name.

## Fix

A `requires` states one condition, and its second argument is the message by position, so nothing has to
be classified: `_classify_clause_argument` and `_calls_unforced_condition` are deleted
(`VERDICTS-112.one-item-per-clause`). The message's type is judged where the guard is evaluated, with the
function's name bound. Both programs are written with a `requires` for each condition.

Tests: `tests/spec/contracts-phase0.test.yo` (the alias of `bool`) and
`tests/cli-cases/a-requires-reports-its-message` (the alias, and the member of a later impl).
