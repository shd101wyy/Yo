# A reference that a closure or a `Dyn` keeps points into the callee's dead frame

**Severity:** S1: a right program reads the stack memory of a call that has returned, and nothing is said.

**Fixed:** v0.2.100, with `tests/kept-reference-by-pointer.test.yo` and `tests/cli-cases/test-what-only-the-loans-pass-accepts-runs-right/`.

```yo
{ println } :: import("std/fmt");
P :: struct(a : i32, b : i32);
run :: (fn(generic(q : Origin), v : &(P, q), w : &(P, q)) -> unit)({
  (mut(f) : Impl(FnMut(a : &(P, q)) -> unit)) = ({ last : Option(&(P, q)).None }(a) => {
    match(last, .Some(p) => println(`last ${p.a} now ${a.a}`), .None => ());
    last = .Some(a);
  });
  f(v);
  f(w);
  f(v);
});
main :: (fn() -> unit)({
  x := P(a : i32(1), b : i32(2));
  y := P(a : i32(3), b : i32(4));
  run(&x, &y);
});
export(main);
```

It prints `last 1 now 3` and `last 3 now 1`. Built with `-O2` it printed other numbers for `last`, and under AddressSanitizer it ended in `stack-use-after-return`.

The same happened where the closure stores the argument through a `&mut` capture, where the closure is called through a `&mut Dyn(FnMut(...))`, and where a `&mut Dyn(Sink(&(P, q)))` parameter stands beside the reference: the function that forwards the reference passed it on as a pointer to its own copy.

The tree borrow checker refuses most of these programs (E0923: it takes the origin of a closure's argument for one of the call), so few releases compile them. v0.2.99 accepts one, a closure that hands its argument to a closure of its own, and the program reads the dead frame.

## Root cause

A `&T` parameter is passed as a copy of `T` unless the borrow may outlive the call (`fn_param_is_ptr_borrow`, `src/types/utils.yo`). That was read from the result and from the other parameters: the result may point into the parameter, or the type of a parameter carries an origin. A closure's state and its captures are no parameter, and `Dyn(Tr(...))` hides what the type behind it holds, so neither shows in the signature.

## Fix

A `&` slot that spells its origin (`v : &(T, q)`, as `v : &(T, static)` before) is passed by pointer. A slot with an elided origin stays a copy: the checker lets nothing keep its argument, in whichever of these ways (E0923; for a trait's method, no impl is found).
