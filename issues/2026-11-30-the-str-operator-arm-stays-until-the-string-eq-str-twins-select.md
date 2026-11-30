# The `str` operator arm stays until the `String`/`&str` `Eq` twins select

**Severity:** S3 — `string == "lit"` compares through a compiler arm that picks `str`'s overloads for a `&str`
operand instead of through two std impls, and `string == s` for a `s : &str` binding is E0926 (spelled
`string == s.*`), where Rust accepts `string == s`

Filed 2026-11-30 by S3b-`str` PR B (lane s3b-b), per V0282-VERDICTS Q-A2 (c) and VERDICTS-62 decision 7.

## What stays

The Q-B operator arm (VERDICTS-62 decision 5) in `src/evaluator/calls/function.yo`: after gap 1 declines, an infix
operator's `&str` operand (a literal, a `&str` binding or field read as the reference) takes part in overload
selection as `str`, and the reference value fills the `&Self` / `&Rhs` slot (`_qb_str_operand_selects_as` and the
receiver rewrite before `get_receiver_methods_by_name_from_env(env, op_name, …, true)`). With it,
`string == "lit"` is `Eq(str)` on `String` and `"lit" == string` is `Eq(String)` on `str`. PR B deleted the arm's
receiver half (a method call on a `&str` value selecting `str`'s methods): the ordinary reference-receiver probe
answers those calls.

## Why it is not deleted

VERDICTS-62 decision 7 makes `impl(String, Eq(&str))` and `impl(&str, Eq(String))` (Rust's `PartialEq<&str> for
String` and its mirror) the final design and deletes the arm when they select. Measured on the PR B stage 1
(`tmp/` probes; std copy with the twin added to `std/string/string.yo`):

```yo ignore
impl(
  String,
  Eq(&str)(
    (==) : (fn(lhs : &Self, rhs : & &str) -> bool)(lhs.*.len() == rhs.*.len()),
    (!=) : (fn(lhs : &Self, rhs : & &str) -> bool)(lhs.*.len() != rhs.*.len())
  )
);
f :: (fn(s : &str, t : &String) -> bool)(t.* == s);
```

The impl is accepted, but the comparison does not select it:

```text
error[E0926]: `s` is a reference (`&str`): reading the value it refers to is spelled `s.*`
```

The same E0926 is what develop and the v0.2.81 seed report without the twin; `t.* == s.*` checks (the arm, `Eq(str)`
on `String`). A literal operand is a reference temporary, which has no storage for the `& &str` slot either
(`issues/2026-11-13-an-operator-operand-that-is-a-reference-field-or-a-reference-temporary-does-not-select-an-impl-over-the-reference.md`).

## Fix

Make a reference-binding operand and a reference temporary select an impl whose operand slot is over the
reference (the 2026-11-13 issue), add the two impls to `std/string/string.yo`, and delete the arm with
`_qb_str_operand_selects_as`. No source text changes when the arm goes: every comparison it serves is one the
twins serve.
