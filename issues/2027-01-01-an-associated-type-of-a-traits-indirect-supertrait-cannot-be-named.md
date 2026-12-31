# `Self.Item` of a trait two `where` steps up cannot be named

**Severity:** S3 — a right program is refused with a message about the evaluator, and a direct bound is the way around it.

**Status:** open. Found 2027-01-01 beside
[the same name one step up](fixed/a-trait-method-returning-option-of-self-item-under-a-where-clause-emits-an-undeclared-call.md).
v0.2.96 refuses it the same way.

## Reproducer

```yo
{ println } :: import("std/fmt");
Source :: trait(Item : Type, first : (fn(self : &Self) -> Self.Item));
Mid :: trait(mid : (fn(self : &Self) -> i32), where(Self <: Source));
Peek :: trait(peek : (fn(self : &Self) -> Option(Self.Item)), where(Self <: Mid));
One :: struct(n : i32);
impl(One, Source(Item : i32, first : (self -> self.n)));
impl(One, Mid(mid : (self -> self.n)));
impl(One, Peek(peek : (self -> .Some(self.n))));
main :: (fn() -> unit)(println(One(n : i32(7)).peek().unwrap_or(i32(0))));
export(main);
```

```text
error: evaluate_function_call: arg not evaluated
  |
4 | Peek :: trait(peek : (fn(self : &Self) -> Option(Self.Item)), where(Self <: Mid));
  |                                                      ^
```

Expected: `7`. A type with an impl of `Mid` has one of `Source`, so `Self.Item` has one meaning.

## Way around

Write the bound that has the name: `where(Self <: (Mid, Source))`.

## Direction

While a trait is defined, a member of `Self` is looked up in the bounds that the trait writes, and not in the bounds of those traits (`src/evaluator/exprs/property-access.yo`). `_supertrait_associated_type` (`src/evaluator/values/impl.yo`), which reads the type at an impl, already walks further up. When nothing has the name, the message should say so and not name the evaluator's step.
