# A by-value holder's reference field, reborrowed whole, cannot be returned

**Severity:** S2: a valid program is refused.

**Status:** open. The tree borrow checker decides too (v0.2.100), and it refuses the program; the loan-facts pass alone accepts it. Program: `tests/origins/accepted/a-by-value-holders-reference-field-reborrowed-whole-is-returned.yo`, a row of `tests/origins/BOTH-REFUSE.tsv`.

- Filed: 2026-12-23, by lane `v0293/mut-reborrow`, on a build of develop `2f247cc007`.

## Reproducer

```yo ignore
W :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(m : &mut(ArrayList(i32), p)));
into :: (fn(generic(q : Origin), x : W(q)) -> W(q))(W(q)(m : &mut x.m.*));
```

```text
error[E0912]: Cannot return a value holding `x.m`: the origin names the by-value parameter `x`, whose place is the callee's own frame, which the call ends, so no reference into it outlives the call.
```

The reborrow points where `x.m` points, into the caller's storage for `q`. A place below it, `&mut x.m.*.f` or `&mut x.m.f`, is accepted (`tests/origins/unsound/outer-borrow-by-value-holder-pos.yo`). As a reference result, `-> &mut(ArrayList(i32), q)` with the body `&mut x.m.*`, it is E0923 with the field's own parameter name `p` in the message.

## Root cause

The evaluator rewrites `x.m.*` to the node `x.m`, and `_origin_push_lend` (`src/evaluator/utils.yo`) pushes the place of that node as if the value pointed into `x`. The form below it crosses a reference node and marks the place `path_only`: frozen, not pointed into.

## Fix direction

Mark the place `path_only` here too when the node reads a reference field as the place it refers to. VERDICTS-130 holds back what widens the checker until its step B3.
