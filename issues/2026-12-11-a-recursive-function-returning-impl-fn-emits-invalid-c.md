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

`issues/2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type.md`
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

Open. The regression test is `issues/repros/2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c.yo`,
which must compile and print `11` once fixed (it moves into `tests/` with the
fix, which is also why no `tests/` file carries it today: the language suite
runs green, and an open bug's reproducer is not a test until it passes).
`src/codegen/functions/` and the call-local declaration in
`src/codegen/exprs/` are the places to look.
