# A reference matched out of a by-value enum holder cannot be returned

**Severity:** S2: a valid function is refused. The same holder written as a struct is accepted.

**Status:** open. The tree borrow checker decides too (v0.2.100), and it refuses the program; the loan-facts pass alone accepts it. Program: `tests/origins/accepted/a-reference-matched-out-of-a-by-value-enum-holder-is-returned.yo`, a row of `tests/origins/BOTH-REFUSE.tsv`.

**Found:** 2026-12-24, by lane `named-origins`, while testing methods of generic holders. v0.2.93's develop (d0efeab0b1) refuses it too, with and without a type parameter.

## Reproducer

```yo ignore
Ent :: (fn(comptime(p) : Origin) -> comptime(Type))(enum(Full(m : &(ArrayList(String), p)), Other(m : &(ArrayList(String), p))));
impl(
  generic(p : Origin),
  Ent(p),
  list : (fn(self : Self) -> &(ArrayList(String), p))(match(self, .Full(m) => &m.*, .Other(m) => &m.*))
);
```

```text
error[E0912]: A projection yields a place reached from one of its `&`/`&mut` parameters, and `m` binds a reference out of `self`, which borrows none of them: its storage ends with the call.
```

`m` is a `&(ArrayList(String), p)`, so what it refers to lies in `p`, which the result names, and does not end with the call.

## Root cause

`_ref_payload_root_error` (`src/evaluator/builtins/ptr-fns.yo`) judges a payload binding by the arguments that its scrutinee, read as a call, borrows. A name (`self`) is no call and has none, and none counts as an error. A reference field of a struct is judged by its own type (`_field_origin_error`), and a payload is not.

## Test

The program above belongs in `tests/origins/unsound/` as an `accept` row, with the same method returning under another origin beside it (E0923).
