# A recursive generator function with a type parameter does not compile

**Severity:** S1: an internal compiler error (E1301), or C that does not compile, on valid input. `yo check` accepts both.

Found 2026-12-22 by lane v92-gen-instance-key; the same on develop at `7d40b75293` and after the instance-key fix.
The same functions without the type parameter work (`tests/generators.test.yo`).

## Reproducers

```yo
{ println } :: import("std/fmt");
walk :: (fn(generic(U : Type), t : U, n : i32) -> Impl(Iterator(Item := usize)))(
  gen({ n, t }() => {
    yield(size_of(U));
    if(n > i32(0), {
      for(Box.new(walk(t, n - i32(1))), v => {
        yield(v);
      });
    });
  })
);
main :: (fn() -> unit)({
  for(walk(u8(1), i32(1)), v => println(`${v}`));
});
export(main);
```

```text
error[E1301]: internal compiler error: a generator's next on a type whose frame was not laid out
```

With `comptime(U) : Type` in place of `generic(U : Type), t : U`, and the call `walk(U, n - i32(1))`:

```text
error: incompatible pointer to integer conversion passing 'int32_t *' (aka 'int *') to parameter of type 'int32_t' (aka 'int')
```

Expected: `1` twice from each.

## What works

A recursion at another instance: `down(comptime(N) : usize, …)` that calls `down(usize(9), true)`
(`tests/generic-suspendable-instances.test.yo`).

## Root cause

Not traced. `recursive_gen_result` (`src/evaluator/builtins/gen.yo`) gives a call of the function being evaluated the
pending generator's type, and looks the function up by its id. In a specialization the call names the generic
function, so a call at the same instance may get a type of its own that no body completes.
