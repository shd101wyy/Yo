# A method call typed `never` is rejected in a match arm

**Severity:** S2 — a valid program is rejected. `match(r, .Some(v) => v, .None => w.stop())` fails `yo check` with E0601 "never" and "i32" when `stop` is a method that returns `never`, although the arm never produces a value.

**Fixed (2026-12-31):** the reproducer compiles and runs with yo-b1b; the repairing commit was not identified. Pinned in `tests/never-payload.test.yo`.

Filed 2026-12-25 by lane `ll-writer` (LLVM_BACKEND), whose writer refused a misuse through a method. The seed v0.2.93 and a develop build of `29e52ed805` both reject it.

## Reproducer

`issues/repros/2026-12-25-a-method-call-typed-never-is-rejected-in-a-match-arm.yo`:

```yo
{ panic } :: import("std/assert");
W :: struct(n : i32);
impl(
  W,
  stop : (fn(self : &Self) -> never)({ panic("stop") })
);
a :: (fn(w : &W, r : Option(i32)) -> i32)(match(r, .Some(v) => v, .None => w.stop()));
main :: (fn() -> unit)({
  w := W(n : i32(1));
  _ := a(&w, .Some(i32(3)));
});
export(main);
```

```
error[E0601]: Cannot unify incompatible types: "never" and "i32"
  --> issues/repros/2026-12-25-a-method-call-typed-never-is-rejected-in-a-match-arm.yo:7:77
  |
7 | a :: (fn(w : &W, r : Option(i32)) -> i32)(match(r, .Some(v) => v, .None => w.stop()));
  |                                                                             ^
help: run `yo explain E0601` for more information
```

A free function with the same body is accepted: `stop :: (fn(w : &W) -> never)({ panic("stop") })` and `.None => stop(w)`.

## Root cause (to confirm)

Not looked for. Two records have the same symptom at other call shapes: a `never` call inside `unsafe(...)`
(`issues/fixed/2026-12-08-a-never-call-inside-unsafe-is-rejected-in-a-match-arm.md`) and a call through a function value
(`issues/fixed/2026-11-27-a-call-through-a-function-value-typed-never-does-not-coerce-to-the-expected-type.md`). The
coercion of `never` seems to be done only where a named function is called.

## Workaround

Call a free function. `_refuse` in `src/codegen/llvm/writer.yo` is one for this reason.
