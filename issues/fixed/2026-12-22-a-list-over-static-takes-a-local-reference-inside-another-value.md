# A list over `static` takes a local reference inside another value

**Severity:** S1 — `yo check` accepts a store of a local's reference into a container declared over the empty origin `static`, and the container's next read is a stack-use-after-scope in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/static-list-append-of-a-local.yo` (E0912), `tests/origins/facts/review/static-list-extend-from-slice-of-a-local.yo` (E0912).

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

`issues/repros/2026-12-22-a-list-over-static-takes-a-local-reference-inside-another-value.yo` (`append`) and `…-extend-from-slice.yo`. In short:

```yo ignore
(mut(h) : ArrayList(&(T, static))) = ArrayList(&(T, static)).new();
{
  xs := T(n : i32(7), m : i32(0));
  mut(z) := ArrayList(&T).new();
  z.push(&xs);
  h.append(&mut z);
};
match(h.get(h.len() - usize(1)), .Some(v) => _see(v.*), .None => ());
```

`yo check` exits 0 for both. Compiled with `--sanitize address --optimize 0 --cc clang` and run:

```text
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb36ff060 at pc 0x5555556774a5 bp 0x7bfff3ffec10 sp 0x7bfff3ffe3d0
READ of size 8 at 0x7bffb36ff060 thread T1
```

At `--optimize 1` the two programs run without a report.

## Root cause

A container over `static` holds nothing that borrows a place, so each argument its method may store is checked against that (`_static_type_argument_stores`, `src/evaluator/calls/function.yo`). An argument counts only when its own type, less a `&mut`, is one of the container's type arguments. `&T` is a type argument of `ArrayList(&(T, static))`. `&mut ArrayList(&T)` and `&[&T]` are not, so those arguments are not checked.

## Fix

Compare every part of the argument's type that carries a reference: the type itself, what it refers to, and their origin parts. A part behind the argument's own reference is judged by what the lent value holds, and a part the slot spells over `static` is compared too, because a specialization is shared between the `static` and the elided instance (`issues/2026-11-25-a-by-argument-method-specialization-shares-its-self-slot-across-the-static-and-elided-instances.md`). A fix of this shape was written on `v0293/array-origins-wall`, which never merged. Related: `issues/fixed/2026-12-22-a-method-over-a-type-parameter-does-not-relate-its-arguments-at-the-call.md`. Tests: the reproducers as rows of `tests/origins/unsound/` (E0923), each with an accepted twin.
