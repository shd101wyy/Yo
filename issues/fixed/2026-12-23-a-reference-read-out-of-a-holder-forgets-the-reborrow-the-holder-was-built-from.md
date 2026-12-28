# A reference read out of a holder forgets the reborrow the holder was built from

**Severity:** S1: a safe program reads freed memory. `yo check` accepts it.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/reference-read-out-of-a-holder-of-a-reborrow.yo` (E0911).

- Filed: 2026-12-23, by lane `v0293/mut-reborrow`.

## Reproducer

`issues/repros/2026-12-23-a-reference-read-out-of-a-holder-forgets-the-reborrow-the-holder-was-built-from.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
S :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(m : &(ArrayList(i32), p)));
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  r := &mut xs;
  s := S(xs)(m : &r.*);
  e := s.m.index(usize(0));
  mut(i) := i32(0);
  while(i < i32(100), i = (i + i32(1)), {
    r.push(i);
  });
  println(e);
});
export(main);
```

`s` is built from a reborrow through `r`, so `r` is frozen while `s` lives. `e` is read through `s.m`, a copy of the same reference, and `s` is not used again: `r.push` is accepted while `e` lives. Compiled with `--sanitize address`:

```text
ERROR: AddressSanitizer: heap-use-after-free
```

| Program | Result |
| --- | --- |
| the reproducer | accepted, heap-use-after-free |
| `(c : &ArrayList(i32)) = s.m; e := c.index(usize(0));` in place of the read | accepted, heap-use-after-free |
| `s` itself used after the write | E0911, right |
| `s := Option(&ArrayList(i32)).Some(&r.*)`, read by a `match` | E0911, right |
| `s := S(b)(m : &h.b.v)` below a local holder's `&mut` field, `e` read the same way, `h.b.v` written | accepted, heap-use-after-free |

## Root cause

Read in the code, not confirmed by a fix. The value stored in `s.m` holds two places, `xs` and the path it was reborrowed through, `r`; both are registered for `s`. A field read (`_origin_field_into`, `src/evaluator/utils.yo`) takes the origin from the names the instance's type spells, `S(xs)`, and those say `xs` alone. The write goes through `r`, which `e` does not hold.

Rust has no such gap, as `'xs` in the holder's type is a region that includes the loan of `*r`; a Yo origin name is one place.

## Fix direction

A field read of a local holder also takes the holder's registered entries that its type's names do not list, or the construction checks that the reborrowed path is among the spelled origins. The first keeps programs accepted that are right.

## Test

The reproducer as an E0911 row in `tests/origins/unsound/`, with the second and fifth programs, and a twin whose write follows `e`'s last use.
