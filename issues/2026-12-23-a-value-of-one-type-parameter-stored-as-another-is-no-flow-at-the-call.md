# A value of one type parameter, stored as another, is no flow at the call

**Severity:** S1 — a use after free in safe code that `yo check` accepts.

**Found:** 2026-12-23, by the coordinator's probes. v0.2.92 has it too.

## Reproducer

```yo ignore
put :: (fn(generic(T : Type, U : Type), dst : &mut Option(T), v : U) -> unit)({ dst.* = .Some(v); });
main :: (fn() -> unit)({
  x := String.from("first value on the heap");
  mut(o) := Option(&String).Some(&x);
  { y := String.from("second value on the heap"); put(&mut o, &y); };
  match(o, .Some(r) => println(r), .None => ());
});
```

It prints an empty line: `o` reads `y` after `y` was dropped. With one type parameter (`put(dst : &mut Option(T), v : T)`) the call is E0911.

AddressSanitizer reports nothing here, because the storage of `y` is still in the frame. It reports a heap-use-after-free for these two, which are accepted as well (`y` is a heap string, `slot : Option(&str)`):

- a composite: `put(dst : &mut Option(T), v : Tuple(U, i32))` with `dst.* = .Some(v.0)`, called `put(&mut slot, (y.as_str(), i32(1)))`;
- a caller that names two origins: `f2 :: (fn(generic(p : Origin, q : Origin), d : &mut Option(&(str, p)), v : &(str, q)) -> unit)(put(d, v))`, called `f2(&mut slot, y.as_str())`. The body of `f2` should already be E0923.

A result `-> T` returned from a `U` is rejected correctly.

## Root cause

A generic body is checked once per instance. With `T` and `U` bound to the same type, `dst.* = .Some(v)` is well typed; with different ones it is E0601. The call is judged by the signature: `lend_through` (`src/evaluator/calls/function.yo`) collects the type variables and origin names of the `&mut` parameter's pointee, and `_lend_through_solve` joins only the arguments whose parameter types mention one of them. `v : U` mentions neither, so nothing is joined into `o` (`YO_DEBUG_N2B=1` prints the lend of `slot` and no write-back).

A second reproducer, with `where(E <: Copy, F <: Copy)`: `issues/repros/2026-12-23-a-value-of-one-type-parameter-stored-as-another-is-no-flow-at-the-call.yo`. The body half is closed for a written origin (VERDICTS-134); two type parameters stay the caller's to relate (its section 4).

## Fix direction

At the call, compare the types of the instance with the origins erased, not the names in the signature: an argument whose instantiated type, or a part of it, equals a part of the pointee's may be stored. The counts of what that rejects in std, src, the tests and markdown-yo come first. Not checked yet: a method with its own binder in a generic impl, a closure parameter, and a cell parameter.

Rejecting the body at its definition, where `T` and `U` differ, is the end state (v0.3.1, uninstantiated generic bodies).
