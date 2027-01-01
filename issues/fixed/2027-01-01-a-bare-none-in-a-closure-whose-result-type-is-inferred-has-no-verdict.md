# A bare `.None` in a closure whose result type is being inferred has no verdict

**Severity:** S2: a right program does not compile, with a message about the compiler. In v0.2.96 as well, where it failed in codegen ("no C type name found for enum Option(B)").

**Status: FIXED** in v0.2.100 (2027-01-01). Found 2027-01-01 by lane s2-accepts while testing `find_map` (`issues/fixed/2027-01-01-a-match-on-the-call-of-a-generic-closure-with-an-owning-result-is-refused.md`).

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(2));
  found := xs.iter().find_map(a => if(a.* == i32(2), Option(i32).Some(i32(1)), .None));
  println(found.is_some());
});
export(main);
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on this body (pass=skip:refused)
```

Where a body without a verdict is no error (v0.2.99, and `YO_BORROW_FACTS=off`), the same program ends in code generation, with E1301 "there is no C for the function …: unlowered: refused": no program is built.

`cond` in the place of `if` does the same. With `Option(i32).None` it compiles and prints `true`.

## Root cause

`find_map` takes `Fn(a : Item) -> Option(B)`, and `B` is solved from the closure's body. The first branch gives `Option(i32)`. The bare `.None` is evaluated against its slot, `Option(B)`, while `B` is open, so its type stays `Option(B)`, and nothing typed it again when `B` was known. With the bare `.None` in the first branch, or before the other arm of a `match`, the branches joined at `Option(B)` and the call was E0613.

## Fix

- The evaluator of a closure literal (src/evaluator/values/anonymous-function.yo) evaluates the body once more, against the result that it solved, when a part of it still has a type of the slot's open variables. The moves of the first evaluation are taken back (`save_move_states`).
- A branch that says what the branches before it left open gives a `cond` and a `match` their type (`arm_solves_slot`).
- A `match` took the type of its slot where only the slot's outermost type is no variable, `Option(B)`, so the call was E0613 even with `Option(i32)` written in every arm. It asks for the parts too, as `cond` does (`_arm_result_type`).

A closure that says the type nowhere, such as `a => .Some(a)`, is E0613 as before.

Tests: `tests/closure.test.yo`, "a bare variant in a closure whose result type is inferred".
