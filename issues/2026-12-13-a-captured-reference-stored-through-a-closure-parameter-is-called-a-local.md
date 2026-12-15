# A captured reference stored through a closure's `&mut` parameter is E0912, calling the capture a local

**Severity:** S3 — the program is rightly rejected, but with the wrong diagnosis: E0912 says the stored reference names "a local of this function, whose storage ends with the body", while the capture holds a reference to the caller's place. The repair it suggests does not apply.

## Symptom

`issues/repros/2026-12-13-a-captured-reference-stored-through-a-closure-parameter-is-called-a-local.yo`
(develop `0ec2648e9`; the v0.2.89 C-1 build agrees):

```yo
World :: struct(tick : u64, load : i64);
tagger :: (fn(seen : &World) -> unit)({
  (f : Impl(Fn(out : &mut Option(&World)) -> unit)) = ({ seen }(out : &mut Option(&World)) => {
    out.* = .Some(seen);
  });
  mut(slot) := Option(&World).None;
  f(&mut slot);
});
```

```text
error[E0912]: Cannot store a reference to the local `seen` through `out`: `out`'s pointee belongs to the caller and outlives this call, while the origin names a local of this function, whose storage ends with the body.
help: store an owned value instead, or a reference the caller passed in
```

`seen` is a by-value capture of a `&World`: its value is a reference into the
enclosing function's caller, not into the closure's frame. The store is still
wrong, because the closure's `out` has its own elided origin, which nothing
relates to the capture's. That is E0923's case ("each elided `&` in a
parameter type is its own origin"), with the shared-origin repair.

A `coro` body meets it the same way: `tests/generators/corpus/coro-capture-stored-in-arg-holder.yo`
(COROUTINES C16, expected E0923) gets this E0912, so
`scripts/generators-corpus.sh` defers that row to this doc.

## Root cause

`_bind_join_subset_check` (`src/evaluator/utils.yo`) classifies each root of
the stored value. A root that is neither a body parameter nor a module-level
binding is a local (`rt_is_local`), unless `borrow_capture_outer` records it
as a capture-list borrow (`{ &xs }`). A by-value capture of a reference value
(`{ seen }` with `seen : &World`) is neither, so it is taken as a local and
`_bind_join_reject` raises E0912. Its origin is the captured reference's own,
which the closure does not relate to its parameter's.

## Fix

Open. A by-value capture whose type is a reference roots at the origin it
carries, as a capture-list borrow roots at the enclosing place, so the store
falls to the rigid-origin branch (E0923). The regression test is the
reproducer under `comptime_expect_error` with E0923's text, and the corpus row
leaves the deferral list.
