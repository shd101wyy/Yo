# The raw-pointer flowability gate rejects an argument to a closure held through a shared reference

**Severity:** S1. Valid programs are rejected: `tests/thread-safety.test.yo`
fails to compile as a whole (0 of 4 tests in its batch run) on every
platform, and so does the self-hosted hollow sweep and both wasm legs
(develop batteries 47036064698, 47036064554 on `519c9a195` and 47036290048
on `1c4e3ee90`).

**Introduced by:** #2250 (every call that invokes a closure judges its
arguments against what the closure's `&mut` captures reach), develop
`519c9a195`.

**Fixed by:** `fix/develop-thread-safety-gate`.

## Reproducer

```yo
_forward_a_bounded_callback :: (
  fn(cb : &Impl(Fn(io : Io) -> unit, Send)) -> unit
)({
  t := Thread(unit).spawn((io : Io) => {
    cb(io);
    ()
  });
  t.join();
});
```

```text
error: Passing 'io' (type 'Io') to a call that can store it through 'cb': the value carries a raw pointer in its representation, so it must be rooted in storage that outlives 'cb'. The argument is not flowable:
  io
```

## Root cause

`require_raw_ptr_arguments_outlive_written_places`
(`src/evaluator/exprs/assignment.yo`) treats a called closure that is a
parameter of the body as a store into its caller's storage, because its
`&mut` captures may reach there. Inside the closure literal, `cb` is a
capture of the reference and is typed `Impl(Fn(Io) -> unit + Send)`; it
counts as a body parameter, so its call made `io`, the literal's own
parameter, a store into the outer function's caller storage. A direct
`cb(io)` in the outer body is accepted, because there `io` is a parameter
of the same function. An `Fn` closure writes no `&mut` capture: one that
does is an `FnMut` (decision 37). The gate added the destination whatever
the closure's trait.

## Fix

The caller's-storage destination is added only when the closure parameter's
trait is not `Fn` (`_raw_store_callee_is_fn`, through a reference, a type
variable or a `Dyn`). `FnMut` and `FnOnce` closure parameters are judged as
before, and #2250's `comptime_expect_error` cases still hold.

Test: `tests/allocator-parameter.test.yo`, "a closure held through a shared
reference is no destination" (fails before, passes after), plus
`tests/thread-safety.test.yo` as a whole.
