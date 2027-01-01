# `yo explain E0909` says that a place lent to a borrowing future may not pass through an `Rc`; a shared borrow may

**Severity:** S3: the explanation forbids a program that compiles, so a reader restructures code that is right.

- **Status:** fixed (v0.3.0). The same in English and Chinese.
- **Found:** 2027-01-01, by the documentation pass for v0.3.0.

## Reproducer

`yo check` accepts this program:

```yo
S :: struct(a : i32);
read_it :: (fn(p : &S, io : Io) -> Impl(Future(i32)))(io.async({ p }(io : Io) => p.*.a));
main :: (fn(io : Io) -> unit)({
  h := Rc.new(S(a : i32(1)));
  _ := io.await(read_it(&h.*, io));
});
export(main);
```

`yo explain E0909` says:

```text
A place lent to one may not pass through an `Rc`, a pointer or an index into a collection, because the borrow lasts
across the suspension; a shared borrow may pass through `Arc` dereferences, whose payload no handle writes
```

## Root cause

The text in `src/diagnostics-registry.yo` is older than E0919, by which no handle writes an `Rc`'s payload either.
`_check_future_lend_hops` (`src/evaluator/calls/function.yo`) treats the two handles alike: a shared borrow passes, and a
`&mut` one is E0919 through an `Rc` and E0909 through an `Arc`.

`docs/en-US/ASYNC_AWAIT.md` ("A place lent to a borrowing Future …") says both in two paragraphs that follow each other, and
its first one is wrong for `&h.*.items` with `h` an `Rc`. The Chinese page is its twin.

## Fix

Both languages of the entry say that a shared borrow may pass through the dereference of an `Rc` or an `Arc`, and that a raw
pointer and an index into a collection may not be on the way. No CLI case prints the entry.
