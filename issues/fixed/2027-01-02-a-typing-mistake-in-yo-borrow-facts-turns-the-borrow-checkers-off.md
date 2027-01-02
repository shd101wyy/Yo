# A typing mistake in `YO_BORROW_FACTS` turns both borrow checkers off

**Severity:** S2 (a wrong program is accepted without a message; only with this variable of the compiler's developers set, v0.2.99 has it)

## Reproducer

```yo
main :: (fn() -> unit)({
  (r : &Box(i32)) = {
    b := Box.new(i32(1));
    &b
  };
  _x := r.*.*;
});
export(main);
```

`yo check wrong.yo` is E0911. `YO_BORROW_FACTS= yo check wrong.yo`, and the same with `tree`, was `1/1 file(s) passed`.

## Cause

`YO_BORROW_FACTS=1` prints what the loans pass says of each body and raises no error, which the scripts that measure the pass need. Every value but `pass` was read as this one, an empty one too.

## Fix

`src/evaluator/loans/verdicts.yo`: `1` is the report, `pass` the pass alone, and any other value is as if the variable were not set. A command that runs with the report says so on stderr. Test: `tests/cli-cases/a-typing-mistake-in-a-knob-turns-no-check-off`. The 4 values `''`, `0`, `1` and `off` of every other variable that the compiler reads were tried on three wrong programs (a dead reference, a value used after its move, a raw read without `unsafe`): 110 variables, and `YO_BORROW_FACTS` is the only one with which a wrong program was accepted.
