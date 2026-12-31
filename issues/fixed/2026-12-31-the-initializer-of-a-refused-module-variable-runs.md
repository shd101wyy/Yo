# The initializer of a refused module variable runs

**Severity:** S2: a program runs code that the compiler refused. Only the argument of a `comptime_expect_error` can have it, so tests and examples.

**Status:** FIXED. v0.2.96 has the fault.

```yo
{ println } :: import("std/fmt");
loud :: (fn(n : i32) -> i32)({
  println("the initializer of refused code runs");
  n
});
main :: (fn() -> unit)({
  comptime_expect_error(
    impl({
      b := loud(i32(13));
      export(b);
    })
  );
  println("main");
});
export(main);
```

```text
the initializer of refused code runs
main
```

With the C from the lowered bodies the program did not compile, `the function the
initializer of __yo_v_b is not printed from its lowered body: object: b has no
variable` (`tests/module.test.yo` has such arguments).

## Root cause

An expected error takes back what the argument registered. For a module variable that
was its name alone (`rollback_module_level_globals_to`, `src/expr-info.yo`). The list
of initializers that codegen writes into the program kept the entry.

The rollback also took too much: the names of a module that the argument was the first
to import (`comptime_expect_error({ bump } := import("./other.yo"))`), although the
module stays loaded. Its variables were then written without the module's suffix, and
the lowered bodies had no variable for them.

## Fixed

The mark counts the initializers too, and the rollback drops the ones recorded since.
What another module declared stays, names and initializers, when that module is loaded.
Tests in `tests/module.test.yo`: "the initializer of a refused module variable does not
run" and "a module that a refused argument imports first keeps its variables".
