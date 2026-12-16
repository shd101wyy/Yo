# A type mismatch on an awaited `Option(T)` result (`join`, `recv`) prints the method's unsubstituted `Option(T)`

**Severity:** S3 — the diagnostic names a type that is not the value's (`Option(T)` where the value is `Option(i32)`), so a model reading it cannot tell what the awaited expression produced.

- Filed: 2026-12-17 from the Austral study (`plans/backlog/AUSTRAL_ADOPTION_CANDIDATES.md` §9, F1). This lane extended the reproducer: the same text appears for `Channel.recv`, so the defect is not specific to `JoinHandle` or `ScopedJoinHandle`.
- Status: open. Reproduced 2026-12-17 on the tree binary `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.

## Reproducers

Probe `l5c_type_name.yo` (`tmp/fixme.yo`), a `ScopedJoinHandle(i32)`:

```yo
{ yield_now } :: import("std/async/waker");
import("std/async");

work :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    i32(1)
  })
);

outer :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    h1 := io.spawn_scoped(work(io));
    (a : i32) = io.await(h1.join(io));
    a
  })
);

main :: (fn(io : Io) -> unit)({
  _r := io.await(outer(io));
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (the kebab-case file-name warning of the probe name is left out):

```text
error[E0601]: Cannot unify incompatible types: "Option(T)" and "i32"
   --> tmp/l5c_type_name.yo:15:19
   |
15 |     (a : i32) = io.await(h1.join(io));
   |                   ^
help: run `yo explain E0601` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

Probe `l5f_spawn_type_name.yo` (`io.spawn(...)`, a `JoinHandle(i32)`) prints the same text. Probe `recv_type.yo` (a different generic type and a different method):

```yo
{ Channel } :: import("std/async/channel");

main :: (fn(io : Io) -> unit)({
  ch := Channel(i32).new(usize(8));
  (v : i32) = io.await(ch.recv(io));
  println(`${v}`);
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types: "Option(T)" and "i32"
  --> tmp/recv_type.yo:5:17
  |
5 |   (v : i32) = io.await(ch.recv(io));
  |                 ^
help: run `yo explain E0601` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

With a larger body the same shape reaches E0610 (`operator "+" with receiver type "Option(T)"`, the Austral study's `l5_two_children.yo`). The checker knows the payload: the study's controls show `(a : Option(bool)) = io.await(h1.join(io))` is refused with `"i32" and "bool"`, and `Option(i32)` is accepted.

## Root cause

Not run to ground. What the three probes share: the awaited operand is a call to a method declared `-> Impl(Future(Option(T)))` on a generic type (`std/async/index.yo:75` and `:92` for the handles, `std/async/channel.yo:221` for `recv`). The printed type is that method's declared result with `T` left as the type parameter, so the message appears to be built from the declaration's `Option(T)` where the specialized `Option(i32)` was used for the check that succeeded in the controls. A starting point is the site that renders the E0601 operand type for an `await` of an `Impl(Future(...))` result in a typed binding.

## Fix direction

Print the specialized result type (`Option(i32)`) at that site, and add the generic-method receiver's substitution to the type rendered for E0610's "receiver type".

## Test

Lands with the fix: a `tests/cli-cases/` case for each of the three fixtures above (join on a scoped handle, `recv`, and an operator on the awaited value), whose goldens read `Option(i32)`.
