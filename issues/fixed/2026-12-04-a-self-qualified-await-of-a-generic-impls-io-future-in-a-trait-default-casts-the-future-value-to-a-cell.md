# A `Self.member(self, …)` await of a generic impl's `Io` future inside a trait default casts the future's value to a cell pointer

**Severity:** S2 — a valid program fails at the C compiler (rc 1); the method-call spelling `self.member(…)` of the same call compiles.

- Filed: 2026-12-04 by lane v84-e3d (ERRORS_AS_VALUES E-3d), with the stage 1 `yo-e3b-07a6dc06b`; reproduces with the AFA-4c stage 1 (`v84-afa4c`) too.
- Related: `issues/fixed/2026-12-03-a-trait-qualified-call-of-a-future-returning-member-emits-c-that-does-not-compile.md` (E-3b, `(W <: Writer).flush(&x, io)`, the same C error, not reduced); likely one root cause: the trait-qualified call path does not resolve the callee's AFA-2 future value.
- Reproducer: [`repros/2026-12-04-a-self-qualified-await-of-a-generic-impls-io-future-in-a-trait-default-casts-the-future-value-to-a-cell.yo`](../repros/2026-12-04-a-self-qualified-await-of-a-generic-impls-io-future-in-a-trait-default-casts-the-future-value-to-a-cell.yo):
  `yo compile <repro> -o m`.

## What fails

A trait `Src` has an `Io`-row member `read` and a default `total` that awaits
`Self.read(self, …)`. `Wrap(R)` implements `Src` through a generic impl. `main`
awaits `x.read(…)` directly, then `x.total(…)`:

```text
m8.c:10922:105: error: operand of type '_file____home_temp_155783260754157615081_fut_t' (aka 'struct _file____home_temp_155783260754157615081_fut_t_struct') where arithmetic or pointer type is required
m8.c:11016:104: error: operand of type '_file____home_temp_155783260754157615081_fut_t' (aka 'struct _file____home_temp_155783260754157615081_fut_t_struct') where arithmetic or pointer type is required
```

The emitted await in `total`'s state machine is

```c
__yo_t_6011425825840187731* t = (__yo_t_6011425825840187731*)__yo_fs_5624767803489474871((*sm->__capture.__yo_v_self), 1ULL, sm->__yo_param_0);
```

`__yo_t_6011425825840187731` is the generic `Future(Result(usize, IoError), Io)`
interface; the callee returns its AFA-2 future VALUE (`<block>_fut_t`, by
value). The direct call in `main` handles the value correctly.

Each of these compiles and runs (`direct 31`, `total 32`):

- the same program without the direct `x.read(…)` call in `main`;
- `self.read(usize(1), io)` instead of `Self.read(self, usize(1), io)` in the default;
- a non-generic implementer (`Num`) in place of `Wrap(Num)`.

## Cause (partly traced)

`emit_inline_await` (`src/codegen/async/state-machine.yo`) takes the awaited
future's C type from `get_type_string` of the call's type, overridden by
`awaited_future_c_type_override` (`src/codegen/functions/declarations.yo`),
which resolves the callee through `lookup_method_callee_value` or the call
head's `FuncVal` and asks `_async_override_return_type` for the returned
block's future value. For the `Self.read(self, …)` spelling inside the trait
default, specialized for a generic impl whose member was already emitted from
another call site, that resolution does not reach the block's registered
future value (`<block>_fut_t`), so the await falls back to the generic
interface pointer and starts nothing, while the callee's prototype returns the
value. The method-call spelling reaches the callee through
`lookup_method_callee_value` and resolves.

## Where it was met

E-3d's `Reader`/`Writer` defaults (`read_to_end`, `read_to_string`,
`write_all`) and `BufReader`/`BufWriter`'s internal calls awaited
`Self.read(self, …)` / `Self._fill(self, io)`; `tests/io/bufio.test.yo`, which
calls `br.read(…)` directly and the defaults on the same `BufReader(File)`,
failed to compile. std spells those calls `self.read(…)`.

## Fixed

The reproducer compiles and prints `direct 31` / `total 32` with a stage 1 of
develop `755cc0f26` + E-3b/E-3c/E-3d (`8059e02aa`); it failed with
`yo-e3b-07a6dc06b`. The fix came with develop's bound-trait dispatch for
type-parameter receivers (#2269) and the fused-wrapper exit fix (#2270), the
two changes between those trees that touch this path.

## Test

`tests/generic-impl-async-self.test.yo`, "a Self-qualified await of a generic
implementor's Io future in a trait default": a generic implementer whose
member is called directly and through a trait default that awaits
`Self.read_q(self, …)` twice with `try`.
