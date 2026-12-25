# Should a C function need `unsafe` to become a function value?

**Kind:** design question, an open decision and no defect of its own.
**Found:** 2026-12-25, beside `issues/fixed/2026-12-25-a-call-through-a-variable-that-holds-a-c-function-calls-the-function-by-name.md`

A call to a C function by name is a raw operation and is written inside `unsafe(...)` (E1001). Stored in a place whose
declared type is a plain `fn(...)`, the same function is called with no `unsafe` anywhere:

```yo
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));
apply :: (fn(f : (fn(c : i32) -> i32), n : i32) -> i32)(f(n));
main :: (fn() -> unit)({
  n := apply(C.toupper, i32(100000)); // undefined behavior in C, and no `unsafe`
});
export(main);
```

Rule P (`plans/verdicts/VERDICTS-112-delete-allow-unsafe.md`) still covers a function value with a `*(T)` parameter, so
`free` and its like are not reachable this way. What is left is a C function whose contract is about plain numbers.

For a local, `unsafe` follows the function the evaluator met last: after `(mut(f) : F) = C.toupper; if(!up, { f = yo_fn; });`
the call `f(n)` needs none and `unsafe(f(n))` is E1002, although `f` may hold `toupper`; with the stores the other way round
it is required.

## Recommendation

Make the conversion the raw operation: a C function used as a value is written `unsafe(C.toupper)`, and a call through any
function value then needs `unsafe` only by rule P. The program states the claim once, where it knows which function it is,
and the local's rule no longer depends on the order of the stores. The cost is a migration of std's callbacks passed to C
wrappers and of the tests that store a C function.
