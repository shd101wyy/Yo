# An element read out of a list is taken for a static value

**Severity:** S1: `yo check` accepts `h = l(usize(0))` for `h : Option(&(T, static))` when the list holds a local's reference. The value outlives the local in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/element-lent-as-a-static-holder.yo` (E0912).

**Found:** 2026-12-23, by lane `array-origins`, while closing `issues/fixed/2026-12-23-a-reference-to-a-holder-over-static-accepts-a-holder-of-local-references.md`. v0.2.92 accepts it.

## Reproducer

```yo ignore
// in main, `h : Option(&(T, static))`
{
  xs := T(n : i32(7), m : i32(0));
  mut(l) := ArrayList(Option(&T)).new();
  l.push(.Some(&xs));
  h = l(usize(0));
};
match(h, .Some(v) => _see(v), .None => ());
```

Passing `l(usize(0))` to a by-value parameter `s : Option(&(T, static))`, and lending it (`&l(usize(0))` at `s : &Option(&(T, static))`), were accepted as well.

## Root cause

`_static_value_roots` (`src/evaluator/utils.yo`) asks `origin_of` for what a value holds. For a subscript that gave no root, and no root meant static. `projection_call_mode_of` leaves a subscript out, so the lent form had none either.

## Fix

Half of it: `issues/fixed/2026-12-24-a-reference-read-out-of-a-list-by-index-holds-no-loan.md` lets a subscript hold what the indexed place holds, so the store and the by-value argument are refused. The lent form (`&l(usize(0))` at `s : &Option(&(T, static))`) is still accepted. Its fix is on `v0293/static-in-holder`, planned for v0.2.94.

## State on 2026-12-27: the lent form is still open

On the tree of the v0.2.95 cut the store and the by-value argument are E0923. The lent form is accepted, by v0.2.94 too,
and is a stack-use-after-scope under ASan:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
T :: struct(n : i32, m : i32);
keep :: (fn(out : &mut Option(&(T, static)), s : &Option(&(T, static))) -> unit)({
  out.* = s.*;
});
main :: (fn() -> unit)({
  (mut(h) : Option(&(T, static))) = .None;
  {
    xs := T(n : i32(7), m : i32(0));
    mut(l) := ArrayList(Option(&T)).new();
    l.push(.Some(&xs));
    keep(&mut h, &l(usize(0)));
  };
  match(h, .Some(v) => println(&v.n), .None => ());
});
export(main);
```

