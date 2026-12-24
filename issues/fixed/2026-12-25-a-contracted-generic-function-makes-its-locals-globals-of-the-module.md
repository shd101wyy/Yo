# A contracted generic function makes its locals globals of the module

**Severity:** S2 (a leak in ordinary code; invalid C when a closure captures such a name)
**Found:** 2026-12-25, comparing the drops of generated programs under a run-time `ensures`. v0.2.92 and v0.2.93 have it.
**Fixed:** 2026-12-25, v0.2.94. Test: `tests/cli-cases/contracts-a-generic-function-keeps-its-locals`.

## Reproducers

A `return` drops no local of the function, and no local with one of its locals' names in any other function of the module:

```yo
{ println } :: import("std/fmt");
(mut(g_drops) : i32) = i32(0);
D :: struct(n : i32);
impl(
  D,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      g_drops = (g_drops + self.n);
    })
  )
);
f :: (fn(generic(T : Type), t : T, k : i32, requires(k < i32(1000))) -> (r : i32))({
  d := D(n : i32(1));
  return(k + d.n);
});
main :: (fn() -> unit)({
  f(true, runtime(i32(5)));
  drops := g_drops;
  println(`drops ${drops}`);
});
export(main);
```

prints `drops 0`; it must print `drops 1`.

A closure that captures a local with such a name does not compile:

```yo
{ println } :: import("std/fmt");
f :: (fn(generic(T : Type), t : T, requires(true)) -> (r : i32))({
  n := i32(1);
  n
});
apply :: (fn(k : Impl(Fn() -> i32)) -> i32)(k());
h :: (fn(k : i32) -> i32)({
  n := (k + i32(1));
  apply({ n }() => n)
});
main :: (fn() -> unit)({
  a := f(true);
  c := h(runtime(i32(1)));
  println(`${a} ${c}`);
});
export(main);
```

```
error: no member named '__yo_v_n_m8871985231950237612' in 'struct __yo_t_15493529361400713419_struct'
```

## Which shapes leak

Measured with 48 functions (a parameter `t : T` or `t : &T`; no contract, `requires(true)`, `requires(k < 1000)`,
`ensures(r < 1000)`; six exits):

- The function is generic and has any contract, `requires(true)` included. By value or by reference makes no difference.
- The exit is a `return`: at the end, early in an `if`, or in the arms of a `match`. 18 of the 18 contracted ones leaked.
- An exit at the end of a scope leaks nothing: a plain tail expression, a `break` out of a loop's scope, a nested block. The
  scope's own drop list is built from the scope's variables without the filter for globals.
- A function of the same module without a contract, generic or not, leaks at a `return` a local that has the same name.
- `yo compile` and `yo build` show it. `yo test` does not, because a test module is no target of the contract walk.

## Cause

The verifier's walk of a deferred (generic) contracted function needs the types of the body's nodes, so
`try_to_implement_function_by_function_type` (`src/evaluator/calls/function-type.yo`) evaluates the body once with unknown
arguments. It passed the context of the definition, not one of a function body. At the top level of a module that context is
in no function (`is_evaluating_function_body_or_async_block` is `.None`), so `x := …` took the path of a module's own
binding and `register_module_level_global(module, name)` recorded the name. That registry is asked by module and name: a
`return` skips the drop of a global, a closure does not capture one, and codegen gives it a module suffix (`_m…`).

## Fix

The trial evaluates the body in the context `create_function_body_evaluation_context` builds, as the other trials of a
body in that file do, with the definition's site.

#2746, a fix of the same day for a local in a block of a module-level initializer, also ends the effects above: a binding
whose innermost scope is a `{ … }` block is no longer registered as a global, and a function's body is such a block. A
compiler with #2746 alone passes the test. The trial still ran in the wrong context there, which is what this fix changes.
