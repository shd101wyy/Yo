# A trait's default body is not compared with its declared result type

**Severity:** S1 (a program with a type error runs with a wrong value); the two
aborts below are S2.
**Found:** 2026-12-31, by a generator of traits with defaults. In v0.2.97 and
before.
**Fixed:** 2026-12-31 (v0.2.99).

## The wrong value

```yo ignore
{ println } :: import("std/fmt");
Truth :: trait((truth : (fn(self : &Self) -> bool)) ?= (self -> i32(300)));
impl(i32, Truth());
main :: (fn() -> unit)(println(i32(1).truth()));
export(main);
```

`yo check` and `yo compile` accept it, and it prints `true`. With `-> i32` and
the body `true` it prints `1`. With `-> &(str, static)` and the body
`i32(300)` the C compiler refuses the output. The same body as a member of the
`impl` is E0604, and so is one of a generic function.

Cause: the check at the definition leaves a signature that names `Self` to the
types that take the default, as `Self` has no type there. The copy that an
`impl` takes was evaluated under its own signature, and nothing compared what
it yields with the result type.

Fix: `check_specialized_result` (`src/evaluator/utils.yo`), the check of a
generic function's body, is now applied to the copy too
(`_materialize_default_body`, `src/evaluator/values/impl.yo`).

## An error after `self.m()` aborts the compiler

```yo ignore
Named :: trait(
  (base : (fn(self : &Self) -> i32)),
  (next : (fn(self : &Self) -> i32)) ?= (self -> { a := self.base(); nosuch(a) })
);
```

```text
ensures failed: env.frames_len() == old(env.frames_len()) (at src/evaluator/types/trait.yo:1330:30)
```

The body's own frames were still on the environment when its evaluation ended
in an error, and `_check_defaults_as_bounded` removed one frame. It removes
all that were added now, and the error is reported.

## `Self.s()` after `self.m()` aborts the compiler

```yo ignore
Shape :: trait(
  (width : (fn(self : &Self) -> i32)),
  (sides : (fn() -> i32)),
  (total : (fn(self : &Self) -> i32)) ?= (self -> { a := self.width(); a * Self.sides() })
);
```

```text
requires failed: is_some_type(type_param) (at src/env.yo:4706:14)
```

In the check of a default over any `Self`, the call of a member through
`self : &Self` bound the name `Self` to the reference `&Self`. A reference to
the same type variable now reads as the variable
(`src/evaluator/exprs/identifer-and-operator.yo`).

## Test

`tests/trait-default-result-type.test.yo`
