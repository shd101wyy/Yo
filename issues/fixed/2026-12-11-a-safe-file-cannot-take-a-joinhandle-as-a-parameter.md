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

**Fixed 2026-12-12** (v0.2.88, lane `jhparam`; corrected by `fix/raw-view-private-ptr`).
`JoinHandle(T)` and `ScopedJoinHandle(T)` are opaque handles in the parameter
gate, as `Io` and `Allocator` are: `is_prelude_join_handle_struct`
(`src/types/guards.yo`, a prelude-declared struct whose one field is
`__future`) is exempt in `_type_repr_contains_raw_ptr` (`src/types/utils.yo`),
and the type arguments are still walked, so a handle whose task returns a raw
pointer stays rejected.

The first fix (#2433) skipped every `_`-private pointer field, the rule
VERDICTS-112 puts in place of the whole gate (UA-A). It also accepted a view
over someone else's buffer (`View(T)` with `_ptr : ?*T` and no `Drop`),
which `tests/raw-view-generic-owner.test.yo` pins as a raw view, and it
turned develop red. A `JoinHandle` declares no `Drop` (its release is
synthesized), so the existing owner rule (a `?*E` field plus the type's own
`Drop`) cannot cover it either; under today's gate the two types differ only
in who declared them, so the exemption is by declaration, like `Io`'s. UA-A
replaces the gate and the test together.

`ScopedJoinHandle(T)` has the same shape and is no longer rejected by the
gate; its own second-class rules (E0909 and the others) apply where a value of
it is used, not at the signature.

Regression test: `tests/async/join-handle-parameter.test.yo` (a safe file, no
pragma): a helper taking a `JoinHandle(i32)`, one taking an
`&ArrayList(JoinHandle(i32))`, one consuming an `ArrayList(JoinHandle(i32))`.
