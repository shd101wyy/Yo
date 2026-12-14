# A `coro` clause's non-`Copy` `old(...)` of the argument is dropped uninitialized at a resume

**Severity:** S1. A program that type-checks writes through an indeterminate pointer: AddressSanitizer reports a SEGV at the second resume. COROUTINES §6 says an `old(...)` of the resume's argument holds a `Copy` value, but nothing enforced it.

Found by the second reader of `v0289/coro3` and confirmed by the coordinator on the union stage 1 (2026-12-15).

## Reproducer

`issues/repros/2026-12-15-a-coro-clauses-non-copy-old-snapshot.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
names :: (fn(ensures(yields(c, (a, v) => (v == old(a.clone()).len())))) -> (c : Impl(Coroutine(String)(Yield := usize, Return := unit))))(
  coro((first : String) => {
    mut(n) := first.len();
    while(true, {
      s := yield(n);
      n = s.len();
    });
  })
);
main :: (fn() -> unit)({
  mut(c) := names();
  _a := c.resume(String.from("ab"));
  _b := c.resume(String.from("abc"));
  _d := c.resume(String.from("abcd"));
  println("done");
});
export(main);
```

`yo compile … --sanitize address --allocator system` with the stage 1 of `b397455c9`:

```text
s1a-pre.c:3074:136: warning: variable '__yo_cv_oarg' is uninitialized when passed as a const pointer argument here [-Wuninitialized-const-pointer]
s1a-pre.c:3076:128: warning: variable '__yo_cv_o1' is uninitialized when passed as a const pointer argument here [-Wuninitialized-const-pointer]
==3365473==ERROR: AddressSanitizer: SEGV on unknown address 0x55555569e887 (pc 0x55555558829a bp 0x000000000001 sp 0x7bfff3ffdab0 T1)
SUMMARY: AddressSanitizer: SEGV
```

## Root cause

CV-1a binds the argument (`__yo_cv_oarg`) and each `old(...)` of it (`__yo_cv_o<k>`) as C locals of the step function, declared at the body's start and set again by `name = value` where each later resume enters (`_splice_coro_checks`, `src/evaluator/builtins/gen.yo`). A step that enters at a resume label jumps past the declaration, so the slot holds nothing in that step. The re-set went through `evaluate_assignment`'s reassignment path: an old-value temp, which codegen fills from the slot by bytes and drops. For a `String` snapshot the drop freed an indeterminate pointer. Each step's own snapshot was never dropped either, because no later step owns it.

## Fix

- A snapshot's value is `Copy`. When `evaluate_yield` evaluates the work a `yield` carries to the next resume, `_snapshot_not_copy` finds any `old(...)` of the argument whose type is not `Copy` (an open type parameter counts as `Copy` only under a `T <: Copy` bound). That is E0948: "This `old(...)` of the resume's argument is a `String`, which is not `Copy`: …".
- An assignment to an entry slot (a `CORO_ARG_SNAPSHOT_PREFIX` name) has no old value: `evaluate_assignment` attaches no temp, so codegen saves and drops nothing. This also fixes the warning of `issues/fixed/2026-12-14-a-coro-clauses-argument-slot-is-saved-before-it-is-set-at-a-resume.md`.

## Tests

`tests/coroutines.test.yo`, "an old(...) of the resume's argument holds a Copy value (CV-1a, E0948)": before the fix the program compiles (and SEGVs under ASan); after it, the expected E0948. The coroutine tests that take a `Copy` snapshot (`old(a.len())`, `old(buf.len())`) still run.
