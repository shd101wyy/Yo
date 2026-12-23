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

## Fix

Every binding form has a site now. The stack of scopes being evaluated (`g_lb_blocks`) holds the `match` arms beside the begin blocks: `evaluate_match` pushes each arm before its pattern (`local_borrow_arm_begin`) and pops it on every path out, an error included.

- `_lb_binding_site_of` finds a name in a begin block by the statement that binds it, a destructuring's pattern included (`_lb_stmt_binds`, `_lb_pattern_binds`), and in an arm by its pattern. An arm's statements are its guard and then its body's, so a store in the guard is live into the body, and the arm's last token is the scope's end.
- A site is the statements after the binding, not the binding statement, so one function (`_lb_range_after`) computes the range for a block's binding and for an arm's.
- A holder that still has no site and is no parameter is taken to be live to the end of the body, where it was dead at once (`_lb_unsited_end`); a `&mut` handle without a site is pinned to there, where it was not pinned.

What a pattern's name *holds* had the same gap: a read of it answered with what the scrutinee held at the `match` and stopped there, or, where the name was matched again or passed to a call, with nothing.

- The held set the pattern gives (`g_ref_payload_held`) is a definition like a store: it records its place in the flow (`PayloadHeld`), a later store on every path replaces it (`local_borrow_joins_clear`), and a store on one path joins it.
- Every read of the name's holdings takes both parts (`_holder_roots_into`, `variable_holder_roots`, `_ref_payload_held_of`). So `g := h` after `h = .Some(ys.index(0))` holds `ys`, and `match(h, .Some(v) => …)` or `g := idh(h)` holds what the payload held, with or without a store. The last two were a use after free without any `mut`.

Each reader of a site gains the pattern names with it: the join's live range, the scope check of a stored root (a name a pattern bound inside a block may not be stored in a holder that outlives the block), the rule-P pin of a `&mut` handle, the shortening of a moved holder's range, and the loop logs. With the scope's end, a payload whose type reaches a `Drop` keeps what it holds borrowed to the end of its arm.

## Verification

Rows: `tests/origins/unsound/pattern-binding-*.yo`, 66 programs, and in `tests/local-borrows.test.yo` two rejections and a test.

- Before (stage 1 of the look-ahead fix, `b43122fb14`'s checker): 25 of the 30 negatives are accepted. 22 of them are a use after free that ASan reports, `in-a-generic-body` prints freed memory without a report, `tuple-root-escapes` aborts, and `drop-payload-write-under` ran clean. The 5 that were rejected already (`copied`, `wrapped`, `captured`, `destructured-copy`, `repointed-on-one-path-old`) guard shapes that worked. One control, `copy-after-replace-pos`, was a false E0911: the checker held the list that the store had replaced.
- After (stage 1 of `efabf2bc9d`): all 66 match, and the controls run clean under ASan.
