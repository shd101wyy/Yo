# A safe file cannot take a `JoinHandle` as a parameter

**Severity:** S2. A program with no `pragma(Pragma.AllowUnsafe)` cannot hand a
spawned task's handle to a helper function (`fn(h : JoinHandle(T), …)`), nor
an `ArrayList(JoinHandle(T))`, the shape the manual and the pack tell users
to keep tasks in; the only way through is the unsafe pragma.

Found 2026-12-11 by the v0.2.88 lane `jha` (USER_DEFINED_IO_EXECUTORS JH-A),
writing a cli-case whose plain function waits for a handle it is handed. It
reproduces with the v0.2.86 seed and on a develop stage 1 at 703847d48.

## Reproducer

`issues/repros/2026-12-11-a-safe-file-cannot-take-a-joinhandle-as-a-parameter.yo`:

```yo
{ println } :: import("std/fmt");
work :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(io.async({ n }(io : Io) => (n * i32(2))));
wait_for :: (fn(h : JoinHandle(i32), io : Io) -> i32)(match(h.await(io), .Some(v) => v, .None => i32(-1)));
main :: (fn(io : Io) -> unit)({
  println(wait_for(io.spawn(work(i32(3), io)), io));
});
export(main);
```

```
$ yo check issues/repros/2026-12-11-a-safe-file-cannot-take-a-joinhandle-as-a-parameter.yo
error: Raw-pointer-carrying types ('JoinHandle(i32)') are not available in safe code.

Use owned collections (ArrayList/String), 'name : &mut T' parameters for in-place mutation, or 'str' for static string views. If this file genuinely needs the raw view, add 'pragma(Pragma.AllowUnsafe);' at the top.
  --> repro.yo:3:19
```

## Root cause

The safe-code parameter gate (`src/evaluator/types/function.yo`, "Raw-view
naming gate") rejects a parameter type whose representation carries a raw
pointer (`parameter_type_contains_raw_ptr`, `src/types/utils.yo`). It treats
the prelude's `Allocator` and `Io` as opaque handles, but not
`JoinHandle(T)`, which the prelude declares as `struct(__future : *T)`: the
`*T` is the task block the handle owns a reference to, released by its
`Drop`, not a raw view. Every test that names the type passes only because
it carries `pragma(Pragma.AllowUnsafe)`, and std's own signatures
(`join_all(handles : ArrayList(JoinHandle(T)), io)`) are in std, which is
implicitly unsafe-capable.

## Fix

**Fixed 2026-12-12** (v0.2.88, lane `jhparam`). The gate's walk
(`_type_repr_contains_raw_ptr`, `src/types/utils.yo`) now skips a `_`-private
pointer field when it runs for the parameter gate: a type whose pointer sits in
a field that is not nameable outside its module (`JoinHandle`'s `__future`,
`ArrayList`'s `_ptr`, `ScopedJoinHandle`'s `__future`) exposes no pointer to a
caller. The pointee still counts, so `JoinHandle(*(u8))` stays rejected. This
is the privacy rule VERDICTS-112 puts in place of the whole gate (UA-A), not a
third name on the opaque-handle list beside `Io` and `Allocator`; the list
stays for the two types whose pointer fields are public until UA-B makes them
private. Private is the compiler's own rule (`is_private_member_name`: a `_`
prefix, not `___`, not a positional `_0`).

`ScopedJoinHandle(T)` has the same shape and is no longer rejected by the gate
either; its own second-class rules (E0909 and the others) apply where a value
of it is used, not at the signature.

Regression test: `tests/async/join-handle-parameter.test.yo` (a safe file, no
pragma): a helper taking a `JoinHandle(i32)`, one taking an
`&ArrayList(JoinHandle(i32))`, one consuming an `ArrayList(JoinHandle(i32))`.
