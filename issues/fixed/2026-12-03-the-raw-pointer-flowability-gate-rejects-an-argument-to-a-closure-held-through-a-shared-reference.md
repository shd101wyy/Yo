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
`&mut` captures may reach there. A closure reached through a shared reference
cannot write through a capture: an `Fn` closure's captures are read-only, and
an `FnMut` is called through `&mut`. The gate added the destination
regardless of how the body holds the closure.

## Fix

The caller's-storage destination is added only when the closure parameter is
not a shared reference. A `&mut Impl(FnMut(...))` or by-value closure
parameter is still judged as before.

Test: `tests/allocator-parameter.test.yo`, "a closure held through a shared
reference is no destination" (fails before, passes after), plus
`tests/thread-safety.test.yo` as a whole.
