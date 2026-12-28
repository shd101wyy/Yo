# An element behind a `&mut` field of a by-value holder with a `Drop` is returned

**Severity:** S1. `yo check` accepts it, and it is a heap-use-after-free in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/element-behind-a-mut-field-of-a-dropped-holder.yo` (E0911).

**Found:** 2026-12-24, by lane `mut-reborrow`, while probing the destructor rule (VERDICTS-41 Q2, Rust's E0713). It is older than that lane: a compiler of 2026-12-23 without the change accepts it too.

## Reproducer

`issues/repros/2026-12-24-an-element-behind-a-mut-field-of-a-by-value-holder-with-a-drop-is-returned.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
D :: (fn(comptime(q) : Origin) -> comptime(Type))(struct(r : &mut(ArrayList(i32), q)));
impl(
  generic(q : Origin),
  D(q),
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.r.* = ArrayList(i32).new();
    })
  )
);
take :: (fn(generic(q : Origin), h : D(q)) -> &(i32, q))(&h.r.*.index(usize(0)).*);
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  r := take(D(xs)(r : &mut xs));
  println(r);
});
export(main);
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: heap-use-after-free`. The holder's `Drop` replaces the list as `take` ends, while the result points into the old one.

| result of `take` | verdict |
| --- | --- |
| `&mut h.r.*.f` (a field below the reference) | E0911, right |
| `&h.r.*.index(usize(0)).*` | accepted, this bug |
| `&mut h.r.*` as `&mut(ArrayList(i32), q)` | accepted; Rust refuses it (E0713), no invalid read seen |
| `W(q)(m : &mut h.r.*)` | E0912, refused for another reason |

## Root cause

`_return_check_drop_param` (`src/evaluator/utils.yo`) judges a result's lends by path, and `_place_path_segments` gives no path for an index or a call, so such a lend is skipped. For `h.r.*` the evaluator rewrites the node to `h.r`; my reading, not traced, is that the path then ends at the field, and `_check_drop_param_yield` looks for a step taken through the reference and finds none.

## Fix direction

Ask the rule of the reference the lend crosses (`_lend_crossed_reference`) and the holder's prefix (`_place_path_drops`), not of a path of names.

## Test

The reproducer and the whole-field form become rows of `tests/origins/unsound/` (`// expect: E0911`), each with a twin whose holder has no `Drop`.
