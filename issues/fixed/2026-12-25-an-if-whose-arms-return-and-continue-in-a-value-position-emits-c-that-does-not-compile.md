# An `if` whose arms `return` and `continue`, in a value position, emits C that does not compile

**Severity:** S2. `yo check` accepts the program and the C compiler refuses the C.
**Status:** fixed (v0.2.96)

```yo
ends :: (fn(xs : &ArrayList(Option(i32)), stop : bool) -> Option(i32))({
  (mut(sum) : i32) = i32(0);
  (mut(i) : usize) = usize(0);
  while(i < xs.len(), i = (i + usize(1)), {
    n := match(
      xs(i),
      .Some(x) => x,
      .None => if(stop, return(.None), {
        continue;
      })
    );
    sum = (sum + n);
  });
  .Some(sum)
});
```

```
error: assigning to 'int32_t' (aka 'int') from incompatible type '__yo_t_3277316323944706399'
```

The arm's `if` completes in no arm. Its value is assigned to the match's result all the same, and the temporary has the type of
the `return`'s value (`Option(i32)`), not the arm's. With `{ return(.None); }` and the `continue` as statements of a block the C
compiles.

## Fix (2026-12-27)

Fixed before this record was taken up. The reproducer fails to compile with v0.2.93 (the error above) and compiles and
runs right, also under AddressSanitizer, with a compiler of `develop` `f032039a79`: the arm that completes nowhere is
no longer assigned to the match's result.

Test: `tests/diverging-arm-value.test.yo`, "an if that returns or continues is an arm with no value".
