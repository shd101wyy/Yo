# A moved local that is given a new value in a `for` body is an internal compiler error

**Severity:** S2: `yo check` accepts the program and `yo compile` ends in E1301. The same with a `while` is E0907.

**Fixed:** v0.2.100, with `tests/move-only.test.yo`.

```yo ignore
mut(s) := String.from("two");
{
  moved := s;
};
for(&v, r => {
  s = String.from("eight");
});
```

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: a finding of rule V8
```

`while(true, { s = String.from("eight"); if(done, { break; }); })` was the same.

## Root cause

Yo has no drop flag, so at each point of the program a value is there or it is not. `check_loop_flow` (`src/evaluator/utils.yo`) judges a loop's body once, with the state before the loop. It compared the ways out with each other, and knew for the condition alone that a later iteration can find another state. A `for` has no condition that turns false: it leaves by a `break`, whose recorded state was the one of the first iteration.

## Fix

A value that is moved before the loop and that a way back to the loop's head leaves with a value is E0907, whatever the ways out are. An iteration that moves its new value again, or leaves the loop at once, stays right.
