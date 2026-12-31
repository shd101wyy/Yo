# A function that returns `Option(Impl(Fn(...)))` compiles without an error, and the caller calls the first captured value as the address of a function

**Severity:** S1 — a safe program jumps to an address that is a value of its own data, and reads past the end of a local; neither the compiler nor the C compiler says anything.

Found on 2026-12-30 while siblings of a fault of rule V8 were tried. v0.2.96 has it, and so has the head of v0.2.97 at that day, with the old emitter and with `YO_EMIT_VIA=auto`.

## Reproducer

`issues/repros/2026-12-30-a-function-that-returns-an-option-of-an-impl-fn-calls-its-captured-value-as-code.yo`:

```yo
{ println } :: import("std/fmt");
_adder :: (fn(a : i64, b : i64, c : i64) -> Option(Impl(Fn() -> i64)))(.Some({ a, b, c }() => (a + b + c)));
main :: (fn() -> unit)({
  q := _adder(i64(11), i64(22), i64(33));
  match(q, .Some(f) => println(&f()), .None => ());
});
export(main);
```

It should print `66`. `check` passes, `yo compile` gives rc 0, and the program ends with rc 139 at `--optimize 0` and at `--optimize 2`. With `--sanitize address`:

```text
ERROR: AddressSanitizer: stack-buffer-overflow
READ of size 8
    [32, 48) '__yo_v_q' <== Memory access at offset 48 overflows this variable
```

`Result(Impl(Fn() -> i64), i32)` with `.Ok(...)` fails the same way. A bare `Impl(Fn() -> i64)` result prints `66`. When the closure captures a value with a `Drop`, that `Drop` never runs either.

## Root cause

The one of `issues/fixed/2026-12-19-an-impl-fn-type-argument-is-stored-as-void-star.md`: a type argument `Impl(Fn(...))` is stored as `void *`, and the closure is a struct of its captured values. There the C compiler refuses the assignment. Here nothing does: the caller's function has no closure of its own, so it reads the payload as a `void *` and calls it. From the C of `main`:

```c
void* __yo_v_f = __yo_v_q.data.__yo_v_Some.__yo_v_value;
int64_t t = (((int64_t (*)())__yo_v_f)());
```

`__yo_v_f` holds `a`, which is 11.

The evaluator does not know the closure's type at the call, for the reason that `issues/2026-12-15-a-call-of-a-function-returning-an-option-of-an-impl-iterator-is-an-internal-compiler-error.md` gives (its section "Status"). With an `Impl(Iterator)` payload that is E1301; with an `Impl(Fn)` payload codegen has the `void *` form to fall back on.

The lowered body shows the gap: rule V1 reports the callee's constant (`constant 0 (.Some(<fn()>)) of type Option(Impl(Fn() -> i64)) has no data`), and the caller's body is counted `skipped: unresolved Impl`.

## Fixed (2026-12-30, v0.2.97)

The signature is refused: E0644, an `Impl(...)` inside the type of a result or a parameter. Of 40 programs with such a result
that take the payload apart three ran, all with a closure that captures nothing: it is a function pointer and fits the `void *`. That case is refused
too, since a caller cannot tell the two apart, and is written `Option(fn() -> i64)`. The other repairs are in `yo explain E0644`.
Test: `tests/impl-inside-a-type.test.yo`. A hidden type inside another type stays a wish
(`issues/2026-12-15-a-call-of-a-function-returning-an-option-of-an-impl-iterator-is-an-internal-compiler-error.md`).
