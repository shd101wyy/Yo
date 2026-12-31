# A generic function first used in a `gen` body is checked as a part of that body

**Severity:** S2: correct programs are refused, and a wrong one ends in an internal error.

**Status:** fixed (v0.2.99). Test: `tests/callees-of-suspendable-bodies.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
count :: (fn(generic(T : Type), n : i32, x : T) -> i32)(if(n > i32(0), i32(1) + recur(n - i32(1), x), i32(0)));
numbers :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    yield(count(n, true));
  })
);
main :: (fn() -> unit)({
  mut(g) := numbers(i32(4));
  match(g.next(), .Some(v) => println(`${v}`), .None => println("none"));
});
export(main);
```

```
error[E0943]: `recur` in a `gen` body: the body is the steps of a generator, not a function that can be called again.
```

It should print `4`. Releases up to v0.2.96 at least have the fault. The same cause, with other text in the callee:

- `try` in a generic callee: E0946 when the generator's item is not a `Result`, and E0605 ("Expected type `Result(i32, i32)`, but
  got `unit`") when it is one, because the `try` was lowered as the generator's own.
- `yield` in a generic callee passed the evaluator, and code generation ended with E1301 ("a `yield` reached codegen outside a
  generator's step"). It has to be E0941.
- `recur` in a compile-time function that a `gen` body calls (`fact(5)`): E0943.
- `recur` in either kind of callee, called first in an `FnOnce(...)` closure that owns its captures, without any generator: E0913
  ("`recur` cannot call an `FnOnce(...)` closure again").

A function without type parameters is not affected, wherever it stands in the file. A generic one is not either when an earlier
call outside every `gen` body made the same instance.

## Root cause

The evaluator keeps a stack of the bodies that a `yield` may belong to (`src/evaluator/builtins/gen.yo`), and `recur`, `try` and
`yield` ask for its innermost entry. Only function and closure literals pushed one. The body of a generic function is evaluated at
the call that first needs the instance, and the body of a compile-time function at each execution; both ran with the calling
`gen` or `coro` body as the innermost entry.

## Fix

The evaluator counts the callee bodies it is in (`enter_callee_body`, `src/evaluator/context.yo`), and an entry of the stack
counts only for the body it was pushed in. The places that evaluate a callee's body say so: the specialization of a function and
of a closure (`src/evaluator/calls/helper.yo`) and a compile-time execution (`src/evaluator/calls/comptime-fn.yo`). The first and the
last also put away `captures_owned_by_body`, which is what the E0913 of an `FnOnce(...)` closure asks.
