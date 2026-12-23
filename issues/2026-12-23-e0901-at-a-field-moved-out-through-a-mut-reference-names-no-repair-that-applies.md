# E0901 at a field moved out through a `&mut` names no repair that applies

**Severity:** S3 — a misleading diagnostic, no wrong accept or reject: the message says "Move the whole value instead" where the whole value is behind a `&mut` and cannot be moved, and the help offers lending, moving the owner or `Arc`, none of which is the repair (`replace` or `take` from `std/mem`). An agent repairing from the message has nowhere to go.

**Status:** OPEN. Found 2026-12-23 (`plans/backlog/BLOOD_ADOPTION_CANDIDATES.md` §8 F1, probes `p7` and `p7b`). The verdict is right: Yo has no partial moves (`plans/backlog/HYLO_ADOPTION_CANDIDATES.md` H5 weighs accepting this; that is a separate question).

## Reproducer

`issues/repros/2026-12-23-e0901-at-a-field-moved-out-through-a-mut-reference-names-no-repair-that-applies.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");

Pair :: struct(a : String, b : String);

// Move a field out through a `&mut`, then refill it.
rotate :: (fn(p : &mut Pair) -> unit)({
  prev := p.a;
  p.a = `new`;
  println(`${prev.len()}`);
});

main :: (fn() -> unit)({
  mut(p) := Pair(a : `left`, b : `right`);
  rotate(&mut p);
  println(`${p.a.len()}`);
});
export(main);
```

## Output

A stage 1 of develop (reports `yo 0.2.92`), std of `825a73e626`, 2026-12-23:

```text
error[E0901]: use of moved value: cannot copy `p.a`, whose type `String` is move-only, and it cannot be moved either: it is a field of another value, and moving it out would leave that value partly moved (Yo has no partial moves). Move the whole value instead.
  --> issues/repros/2026-12-23-e0901-at-a-field-moved-out-through-a-mut-reference-names-no-repair-that-applies.yo:8:12
  |
8 |   prev := p.a;
  |            ^
help: `String` is move-only (`String` holds a move-only value in its field `_bytes` (`ArrayList(u8)`): `ArrayList(u8)` implements Drop): a value of it is moved, never copied. Lend it to a `&T` or `&mut T` parameter, move its whole owner, or share it: create it with `Arc.new(...)` and give each sharer its own `Arc.clone(...)` (`Rc.new`/`Rc.clone` within one thread; an `Rc(RefCell(...))` to write it).
help: run `yo explain E0901` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

Expected: the same error, with a help that names what works at this position. The program checks when line 8 calls `replace` from `std/mem` and line 9 is deleted (probe `p7b`, rc 0):

```yo ignore
prev := replace(&mut p.a, `new`);
```

`take(&mut p.a)` does the same for a type with a `Default`.

## Root cause

Read from the code, not instrumented. The `what` text is chosen in `src/evaluator/utils.yo` (the `cond` before the call of `_throw_explicit_copy_violation`, near line 3573) by the shape of the place alone: a field access gets "it is a field of another value … Move the whole value instead." It does not look at how the owner is reached. When the root of the place is a by-value local, moving the whole value is possible. When the root is a `&mut` parameter or a dereference, it is not: `q := p.*` is itself E0901. The help comes from `move_only_type_help`, which describes the type and never the position, so it has no branch for "the place is writable through a `&mut`".

Neither the pack nor `docs/en-US/OWNERSHIP_AND_BORROWING.md` names `replace` or `take` (grep), so the message is the only place a reader would meet them.

## Fix direction

In the field-of-another-value branch, when the place's root is reached through a `&mut` (a `&mut` parameter, a `&mut` local, or a `.*` of one):

- end the sentence with what holds there, not "Move the whole value instead";
- add a help: swap a new value in and take the old one out with `replace(&mut <place>, <new value>)` from `std/mem`, or `take(&mut <place>)` when the type has a `Default`.

Under FL-4's tiers (`plans/backlog/AGENT_ONLY_POSITION.md`) this is a `candidate` repair when the next statement assigns the same place (the repro's shape: the assigned value becomes `replace`'s second argument), and a `placeholder` otherwise. One line in the pack's ownership section would name the two functions.

## Test

Lands with the fix: a CLI case on the repro with the new help in its golden, and the `p7b` form as a passing program. The repro under `issues/repros/` is the failing case until then.
