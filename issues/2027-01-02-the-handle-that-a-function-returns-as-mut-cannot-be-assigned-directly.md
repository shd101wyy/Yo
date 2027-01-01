# `handle_of(&mut h).* = v` is refused as a write of the payload, where it replaces the handle

**Severity:** S3 — a correct program is refused with a wrong reason; binding the result first is accepted.

- Filed: 2027-01-02, found while `tests/shared-payload-writes.test.yo` was written.
- Seen with `try/v100` at ec36cca1ee, with an `Arc` and with an `Rc`.

## Reproducer

```yo
P :: struct(n : i64);
handle_of :: (fn(h : &mut Arc(P)) -> &mut(Arc(P), h))(&mut h.*);
main :: (fn() -> unit)({
  mut(h) := Arc.new(P(n : i64(1)));
  other := Arc.new(P(n : i64(2)));
  handle_of(&mut h).* = Arc.clone(&other);
});
export(main);
```

```text
error[E0919]: Cannot write to field of atomic object 'handle_of(&mut(h))' (type Arc(P)) outside `unsafe(...)`.
```

With `Rc` for `Arc` it is E0919 "Cannot assign to `handle_of(&mut(h)).*`: it is in the payload of the `Rc` handle". The same
write through a name is accepted, and is right:

```yo ignore
m := handle_of(&mut h);
m.* = Arc.clone(&other);
```

## Root cause

Read, not proved. The result of a function that returns `&mut Arc(P)` reads as the place of type `Arc(P)`, so the `.*` of the
assignment looks like the dereference of the handle. For a name, `_reference_deref_write_target`
(`src/evaluator/exprs/assignment.yo`) says that the `.*` is the reference's own; a call has no such question.
