# A `mut` binding made by a pattern has no live range, so a join into it holds nothing

**Severity:** S1 — `yo check` accepts a write to a place while a reference stored into a pattern's `mut(h)` binding still points into it: a heap-use-after-free in safe code.

**Found:** 2026-12-22, by lane `v92-lookahead`, while auditing the readers of the block stack that fixed `issues/fixed/2026-12-21-a-binding-more-than-64-armed-statements-back-loses-its-look-ahead.md`. Reproduces with a develop stage 1 (`9b0d753442`'s checker), and with that fix.

## Reproducer

`issues/repros/2026-12-22-a-mutable-pattern-binding-has-no-live-range-so-a-join-into-it-holds-nothing.yo` holds four functions. Each is accepted, and each, run alone under `--sanitize address`, is a heap-use-after-free:

```yo ignore
// payload_reference (payload_holder is the same with an `Option(&i32)` payload)
o := Option(&i32).Some(xs.index(usize(0)));
match(o, .Some(mut(r)) => {
  r = ys.index(usize(0));
  grow(&mut ys);
  println(r);
}, .None => ());

// tuple_element
(mut(h), k) := (Option(&i32).Some(xs.index(usize(0))), i32(1));
h = .Some(ys.index(usize(0)));
grow(&mut ys);
match(h, .Some(v) => println(v), .None => ());

// reborrow_through_a_payload
o := Option(&mut ArrayList(i32)).Some(&mut ys);
match(o, .Some(a) => {
  mut(h) := Option(&i32).None;
  h = .Some(a.index(usize(0)));
  grow(&mut a.*);
  match(h, .Some(v) => println(v), .None => ());
}, .None => ());
```

With `mut(h) := …` in place of the pattern, all of them are E0911.

## Root cause

`_lb_binding_site_of` (`src/evaluator/utils.yo`) finds a variable's binding by its declaring token among the `name := …`, `mut(name) := …` and `(name : T) = …` statements of the blocks being evaluated. A name bound by a `match` arm's pattern or by a tuple destructuring has no such statement, so it returns `.None`, and each reader treats that as "nothing to do":

- `bind_join_roots_for` falls back to `LocalBorrowRange(last_use : <binding token>, end : <join token>)`: the entry is dead at once, so nothing holds `ys` (the first three functions);
- `_pin_reference_handle` returns without a pin, so the `&mut` handle `a` stays usable while a reborrow through it is stored (the fourth);
- the scope check of `bind_join_roots_for`, `_lb_join_root_end`, `lb_holder_moved` and the loop logs (`lb_loop_note_join_sink`, `lb_loop_note_repoint`) skip the variable.

## Fix direction

Give every binding form a site: a tuple destructuring's names have their statement's block and index; a pattern's payload names have the arm's body (its statements, from index 0, and its last token as the scope's end). A variable with no site at all (a parameter) then is the only `.None` left, and `bind_join_roots_for` should treat it as live to the end of the body, not as dead at the join.

## Test

The four functions become rows of `tests/origins/unsound/` (`// expect: E0911`), each with a `-pos` twin that reads before the write.
