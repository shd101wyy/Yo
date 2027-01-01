# A recursive function returning `Impl(Fn(...))` passes `check` and emits C that does not compile

**Severity:** S2 — a recursive function whose declared result is a closure type
(`Impl(Fn(x : T) -> R)`) type-checks and then emits C that assigns a closure
struct to a `void *` local. Any recursive higher-order program hits it: the
natural way to write a combinator that returns a procedure and calls itself
(e.g. SICP's `repeated`, exercise 1.43) is exactly this shape. The failure is in
the C compiler, so `yo check` and `yo compile --skip-c-compiler` both pass and
the breakage only appears at link/compile time.

- Filed: 2026-12-12, found while writing the SICP-in-Yo book (`sicp-yo`),
  chapter 1, exercise 1.43's `repeated`.
- No duplicate: the nearest open issue is
  [`2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type`](../2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type.md)
  (future-typed locals) and
  [`2026-12-10-a-recursive-calls-impl-iterator-result-has-no-methods-in-the-functions-own-body`](../2026-12-10-a-recursive-calls-impl-iterator-result-has-no-methods-in-the-functions-own-body.md)
  (method lookup on the recursive call's `Impl(Iterator)` result). Both are
  *evaluator* symptoms of an unresolved `SomeT`; this one is the *codegen*
  counterpart — the recursive call's C value is the instance struct while the
  declared `Impl` result is emitted as the erased `void *` interface, and
  nothing reconciles them. No issue doc names the recursive `Impl(Fn(...))`
  return.

## Reproducer

`issues/repros/2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c.yo`:

```yo
{ println } :: import("std/fmt");

// `repeated` in the shape SICP exercise 1.43 writes it: a recursive function
// that returns a procedure.
mk :: (fn(n : i64) -> Impl(Fn(x : i64) -> i64))(
  cond(
    (n == i64(0)) => Impl(Fn(x : i64) -> i64)(x),
    true => mk(n - i64(1))
  )
);

main :: (fn() -> unit)({
  f := mk(i64(1));
  println(`${f(i64(10))}`);
});
export(main);
```

`yo check` accepts it (`evaluator OK`). `yo compile … --optimize 0` and
`--optimize 2` both fail:

```text
min.c:2486:11: error: initializing 'void *' with an expression of incompatible type '__yo_t_11893486972651020856' (aka 'struct __yo_t_11893486972651020856_struct')
 2486 |     void* _file____User_temp_98898701583362595671 = yo_id_16798372182790223337000000((int64_t)(_file____User_temp_98994403075463158610));
      |           ^                                       ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
min.c:2487:46: error: assigning to '__yo_t_11893486972651020856' (aka 'struct __yo_t_11893486972651020856_struct') from incompatible type 'void *'
 2487 |     _file____User_temp_178093885037318285620 = _file____User_temp_98898701583362595671;
      |                                              ^ ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
yo: error: compile: C compiler failed (exit 1)
```

The same happens with the recursive call written `recur((n - i64(1)))` instead
of by name, and with a `f64` result; it is not the i64 instantiation.

## The emitted C

The function's result local is the instance struct (it is built by the
`Impl(Fn(...))` literal and by the base arm):

```c
static inline __yo_t_11893486972651020856 yo_id_16798372182790223337000000(int64_t __yo_v_n) {
  __yo_t_11893486972651020856 _file____User_temp_178093885037318285620;
  if (((__yo_v_n) == (0LL))) {
    _file____User_temp_178093885037318285620 = (__yo_t_11893486972651020856){};
  }
  else {
    int64_t _file____User_temp_98994403075463158610 = (__yo_sub_chk_s64((__yo_v_n), (1LL), "min.yo", 6, 19));
    void* _file____User_temp_98898701583362595671 = yo_id_16798372182790223337000000((int64_t)(_file____User_temp_98994403075463158610));
    _file____User_temp_178093885037318285620 = _file____User_temp_98898701583362595671;
  }
  return _file____User_temp_178093885037318285620;
}
```

The recursive call's temporary is declared `void *` (the erased `Impl`
interface spelling) instead of the concrete instance struct the callee
returns. The base arm's assignment and the return agree on the struct type;
only the recursive call disagrees.

## Root cause (not yet traced)

While a function's own body is evaluated, a call of that function has the
declared result type, `Impl(Fn(i64) -> i64)`, unresolved — the same
unresolved `SomeT` behind the two open issues above. For an `Impl` result the
erased C spelling is `void *`, so `generate_call` (or the local-binding path)
declares the call's temporary from the unresolved type. The callee's own body
resolves the `Impl` to the closure instance struct, so the emitted C function
returns `__yo_t_…_struct`, and the assignment from `void *` is a hard type
error in C.

`issues/fixed/2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type.md`
traces the same shape for futures and recommends: "Declare a local initialized
by a direct call with the callee's emitted future type
(`awaited_future_c_type_override`), as the await and spawn paths do; or resolve
the local's type once the callee's body type is known
(`await_graph_note_function`)." The `Impl(Fn(...))` case needs the
corresponding override for the general call path, not only the future one.

## Workaround

Return `Rc(Dyn(Fn(x : i64) -> i64))` from the recursive function instead of
`Impl(Fn(...))` (`dyn(Rc.new(f))`, called `f.*(...)`). It is dynamic dispatch,
so successive calls through the result cost an indirect call, but it compiles
and runs:

```yo
mk :: (fn(n : i64) -> Rc(Dyn(Fn(x : i64) -> i64)))(
  cond(
    (n == i64(0)) => dyn(Rc.new(Impl(Fn(x : i64) -> i64)(x))),
    true => mk(n - i64(1))
  )
);
```

That is what the book uses for `repeated` until this is fixed.

## Fix

Fixed 2026-12-12 (v0.2.88, branch `v0288/sicpfix`).

**Root cause.** While `mk`'s body is evaluated, the call `mk(n - 1)` is typed
by `mk`'s registered signature, whose result is the `Impl(Fn(...))` SomeT
with no resolution yet: the body is what resolves it. After the body, the
evaluator re-registers `mk` with a result SomeT carrying the hidden type
(`src/evaluator/calls/function-type.yo`), so `mk`'s prototype returns the
closure struct, but the call's own ExprInfo keeps the unresolved SomeT. The
static-dispatch call path in `src/codegen/exprs/other-fn-call.yo` declared the
call's temp from that type (`void*`), consulting the callee's emitted return
only for futures.

**Change.** That temp declaration now asks the callee's prototype
(`emitted_return_type_string`, whose contract is exactly this: a static
dispatch binds a call's result in the spelling the callee was emitted with)
when the site's result type is a SomeT whose resolution chain ends
unresolved. A result the site resolved itself keeps its own spelling, so a
shared field-fn's per-call resolution is untouched. A `recur(...)` call is
emitted by its own path (`src/codegen/exprs/recur.yo`), which declared its
temp the same way; it now takes the current function's prototype spelling
(`override_return_type_str`, the same `_return_type_override` the
prototype used) under the same condition.

The reproducer prints `10` (the doc above said `11`; `mk(1)` is the identity
closure, so `f(10)` is `10`).

**Test.** `tests/closure.test.yo`, "a recursive function returning
Impl(Fn(...)) returns its own call's closure": a named recursive call and a
`recur` call with an `f64` result. Both fail the C compiler before the change.

**Not covered** (still open, same root: the recursive call's type is the
unresolved SomeT inside the body):

- a local bound to the recursive call (`g := mk(n - 1); g`) is declared
  `void*`: `issues/fixed/2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type.md`;
- calling the recursive call's closure inside the body (`mk(n - 1)(x)`) and a
  method on it: `issues/2026-12-10-a-recursive-calls-impl-iterator-result-has-no-methods-in-the-functions-own-body.md`;
- a hidden type that contains itself (SICP's `repeated` written as
  `compose(f, repeated(f, n - 1))`):
  `issues/fixed/2026-12-12-a-recursive-impl-fn-whose-hidden-type-contains-itself-passes-check.md`.

Those need the evaluator to type the recursive call by the hidden type
(re-typing the body's uses once the body resolves it, as G-2 does for a `gen`
body), not one more codegen site.
