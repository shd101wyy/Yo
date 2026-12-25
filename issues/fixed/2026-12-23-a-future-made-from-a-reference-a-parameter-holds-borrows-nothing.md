# A future made from a reference that a parameter holds borrows nothing at the caller

**Severity:** S1 — `yo check` accepts a future that outlives what it reads: a heap-use-after-free in safe code.

**Found:** 2026-12-23, by lane `deref-store-root`. v0.2.93 has it.

**Fixed:** 2026-12-25, in v0.2.94 (`REFERENCES_AND_ORIGINS.future-result-holds-parameters`).

## Reproducer

```yo ignore
H :: struct(r : &String);
impl(H, go : (fn(self : &Self, io : Io) -> Impl(Future(unit)))(_work(self.r, io)));
// main
mut(y) := String.from("a string long enough for the heap to hold it");
h := H(r : &y);
fut := h.go(io);
y = String.from("another");
io.await(fut); // reads the released string
```

`yo check` exits 0, and AddressSanitizer reports `heap-use-after-free`. The same holds for a function `_fwd(h : H, io)` that returns `_work(h.r, io)`, and for a reference read out of a tuple, an array or a list, out of a local bound to one, and out of `self`.

A holder forwarded whole was caught only when the two parameters had one name: `_fwd(h : H, io)(_workh(h, io))` was E0909 for `_workh(h : H, io)`, and accepted with the parameter of `_fwd` renamed to `g`.

## Root cause

Two losses.

1. **In the function that returns the future.** A by-value parameter holds the caller's references, so `origin_of` gives what the body reads out of it no root. `return_check` recorded the parameters among the roots of the returned future (`_note_fn_future_result_roots`), here none. The call then read the origin off the future's type, which names the parameters of the function that MADE the future, and mapped those names to the arguments of the function that forwarded it. An `io.async` body that captured a local bound to `h.r` recorded nothing at all, so its future could even be spawned.
2. **At the call.** A lent argument (`&h`, the receiver of `h.go(io)`) gave the future the place `h`, and not what `h` holds.

## Fix

- A borrowing future that a function returns holds what every parameter that holds references holds, by the signature, besides the parameters its roots name (`origin_holding_parameters`, `src/evaluator/utils.yo`). A captured value that carries an origin and names no parameter makes the future one that holds them too. A future with no origin in its captures and operands still holds nothing.
- A lent place gives the future the place and what the place holds (`lent_place_held_roots`), shared when the lend is shared.

One kind of right program is refused now: the caller cannot see that a returned borrowing future leaves one of these parameters out (`tests/origins/unsound/future-of-a-signature-holds-every-holder.yo`). Let the function capture an owned value, or take the parameter it does not keep out of the future's function.

## Test

`tests/origins/unsound/future-*.yo`.
