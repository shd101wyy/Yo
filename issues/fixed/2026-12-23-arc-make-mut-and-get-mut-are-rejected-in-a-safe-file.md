# `Arc.make_mut(&mut a)` and `Arc.get_mut(&mut a)` are rejected in a file without the unsafe pragma

**Severity:** S2 — the two documented doors to the value of an unshared `Arc` cannot be used from safe code

**Found**: 2026-12-23, compiling the examples of `docs/en-US/ARC.md`. Checked
with a stage 1 of develop `77d92f9f73`.

```yo
P :: struct(a : i32);
derive(P, Copy, Clone);
main :: (fn() -> unit)({
  mut(a) := Arc.new(P(a : i32(1)));
  Arc.make_mut(&mut a).a = i32(5);
});
export(main);
```

```
error: Cannot call a `self : &mut Self` method on atomic object 'a' (type Arc(P)) in safe code: the callee may write through that mut parameter. Atomic objects shared across threads must use AtomicX / Mutex / RwLock for mutation — take the receiver by value (self : Self) for a read-only method, or wrap the state in Arc(Mutex(T)).
  --> am.yo:6:21
```

With `pragma(Pragma.AllowUnsafe);` the program is accepted. That is why no
test shows the error: `tests/arc.test.yo` has the pragma.

**Cause**: `d3_record_inout_place` (`src/evaluator/exprs/assignment.yo`) records
a write when the ROOT of the place has an atomic type. Here the place is the
handle itself: `&mut a` lends the caller's own handle, which one thread owns,
and no `.*` goes through it to the shared payload. Both functions check the
count before they give out the payload, which is what makes them safe.

**Fixed** (v0.2.93, with UA-A, which makes the file pragma decide nothing, so
the rejection would have reached every file): a `&mut` argument that is a whole
binding is not recorded (`_place_is_whole_binding`): a name, or the deref of a
reference binding (`h.*` with `h : &mut Arc(T)`). A place that crosses the
handle (`a.*`, `a.*.field`, `s.a.*`) is recorded as before, and a callee that
writes behind the handle it was lent is refused in its own body.

**Test**: `tests/parallelism-soundness.test.yo`, "D3 canary: make_mut and
get_mut write an unshared Arc's payload", and the row after it for the callee
that writes behind the handle; `tests/arc.test.yo`, whose rows the pragma hid.
