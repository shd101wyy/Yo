# A consumed `Box` that is given a new value in a guard is an internal compiler error

**Severity:** S3: a program ends in E1301; the same program over the enum itself compiles and is right.

```yo ignore
N :: enum(A(n : usize), O(b : Box(i32)));
main :: (fn() -> unit)({
  mut(e) := Box.new(N.O(Box.new(i32(7))));
  k := match(e,
    Box(.A(_)) => i32(0),
    (Box(.O(_)) && { e = Box.new(N.A(usize(5))); false }) => i32(1),
    Box(.O(b)) => b.*
  );
  println(&k);
});
```

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: a finding of rule V8
```

`yo check` accepts it, and `yo compile` stops. The assignment in the guard is what it takes: with a guard that writes another local, or with the assignment in the arm's body, the program compiles.

## Root cause

Not known. V8 says that a value is not dropped exactly once on some path. The `match` has taken `e`, and the assignment in the guard gives `e` a new value, so both are there when the guard fails.

## To do

Find which value has no drop, in the body that `yo compile` refuses, and repair the lowering.
