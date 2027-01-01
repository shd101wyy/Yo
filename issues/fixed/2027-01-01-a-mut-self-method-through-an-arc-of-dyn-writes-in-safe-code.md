# A `&mut self` method called through an `Arc(Dyn(…))` is accepted in safe code: a data race and a use after free

**Severity:** S1 — safe code writes the payload of an `Arc` that two threads share: lost updates, and a heap use after free.

- Filed: 2027-01-01, by the final reading of the manual for v0.3.0. The manual says that such a call is an error.
- Seen with the compiler of `v0300/docs-sweep` (v0.2.100) and with the release v0.2.96.

## Reproducer: two threads

`issues/repros/2027-01-01-a-mut-self-method-through-an-arc-of-dyn-writes-in-safe-code.yo`:

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
Counter :: trait(bump : (fn(self : &mut Self) -> unit), read : (fn(self : &Self) -> i64));
P :: struct(n : i64);
impl(
  P,
  Counter(
    bump : (
      self -> {
        self.n = (self.n + i64(1));
      }
    ),
    read : (self -> self.n)
  )
);
SharedCounter :: Arc(Dyn(Counter, Send, Sync));
many :: (fn(h : SharedCounter) -> unit)({
  for(i32(0) .. i32(1000000), _i => h.*.bump());
});
main :: (fn() -> unit)({
  (h : SharedCounter) = dyn(Arc.new(P(n : i64(0))));
  a := Thread(unit).spawn({ h : Arc.clone(&h) }(_io : Io) => many(h));
  b := Thread(unit).spawn({ h : Arc.clone(&h) }(_io : Io) => many(h));
  a.join();
  b.join();
  println(`${h.*.read()}`);
});
export(main);
```

It compiles with no `unsafe(...)` and no message. It printed 1222944, where two million increments ran.

## Reproducer: a use after free on one thread

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Grow :: trait(add : (fn(self : &mut Self) -> unit), read : (fn(self : &Self) -> &[i32]));
P :: struct(xs : ArrayList(i32));
impl(
  P,
  Grow(
    add : (
      self -> {
        for(i32(0) .. i32(1000), i => self.xs.push(i));
      }
    ),
    read : (self -> self.xs.as_slice())
  )
);
main :: (fn() -> unit)({
  mut(l) := ArrayList(i32).new();
  l.push(i32(7));
  (h : Arc(Dyn(Grow, Send, Sync))) = dyn(Arc.new(P(xs : l)));
  other := Arc.clone(&h);
  r := h.*.read();
  other.*.add();
  println(`${r(usize(0))}`);
});
export(main);
```

`yo compile --sanitize address`, and then the program:

```text
==1124656==ERROR: AddressSanitizer: heap-use-after-free on address 0x712c9e7e0010
READ of size 4 at 0x712c9e7e0010 thread T1
```

`r` borrows the list behind `h`, and `other.*.add()` makes the list grow.

## What is refused and what is not

`Sh :: trait(bump : (fn(self : &mut Self) -> unit))`, and `h` a handle:

| Call | `h : Arc(P)` | `h : Arc(Dyn(Sh, Send, Sync))` | `h : Rc(Dyn(Sh))` |
| --- | --- | --- | --- |
| `h.*.bump()` | error | **accepted** | E0919 |
| `w.h.*.bump()`, the handle a field of `w` | error | **accepted** | not tried |
| `f(&mut h.*)` | error | error | not tried |
| `m := &mut h.*` | error (tried with `&mut h.*.x`) | error | not tried |

## Root cause

The call of a `self : &mut Self` method on a place in an `Arc` was judged by the callee's mutation mask, after the callee was
known. A method that a `Dyn` dispatches has no body, so `d3_check_pending_unresolved_callee`
(`src/evaluator/exprs/assignment.yo`) got the call, and it judged borrowed values and local borrows, but no place in an
atomic object: its comment said "the D3 atomic entries keep needing a body".

A crossed set (handle, payload, form of the call, in a closure, in a function) and a set of the ways to lend a place found
more ways of the same kind, each accepted in safe code:

- a function pointer and a `Dyn(Fn(x : &mut T) -> ...)`: `g(&mut h.*.n)`, also where the payload is a plain struct;
- a method that writes nothing and returns a `&mut` into its receiver, which the mask counts as a read:
  `for(&mut h.*.xs, x => ...)`, `for(&mut h.*.a, x => ...)`, `h.*.xs.iter_mut()`;
- for an `Rc` too, a function that hands the place out, `(fn(h : &mut Rc(T)) -> &mut(T, h))(&mut h.*.*)`: a heap use after
  free on one thread, with AddressSanitizer.

## Fix

- The parameter's mode decides for a place in an `Arc`'s payload, as it does for an `Rc`'s: it is never lent `&mut` in safe
  code, whatever the callee is or does. A method that only reads takes `self : &Self`.
- A function whose result is `&mut` may not return a place in the payload of an `Rc` or an `Arc`
  (`evaluate_address_call`, `src/evaluator/builtins/ptr-fns.yo`).
- Each of these errors has the code E0919, which was for an `Rc` only.
- The loan-facts pass has no rule about a write through a counted handle, and needs none: the evaluator refuses the program first.

`plans/reference/PARALLELISM_RULES.md`, D3, has the rule.

## Test

`tests/shared-payload-writes.test.yo`: each way under `comptime_expect_error`, and the `self : &Self` methods, `Mutex`,
`RefCell`, `Arc.get_mut`, `Box` and `&mut h` of the handle itself, which stay accepted.
