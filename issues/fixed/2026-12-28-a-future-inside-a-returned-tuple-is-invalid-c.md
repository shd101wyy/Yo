# A future inside a returned tuple is invalid C

**Severity:** S2. `yo check` accepts the program and the C compiler refuses it.

- Filed: 2026-12-28 (v0.2.96, lane future-param). Not a regression: the v0.2.95 candidate and a build of `17a646fd6c` do the same.
- Component: `src/codegen/` (the C type of a result that contains an `Impl(Future(T))`).

## Reproducer

`issues/repros/2026-12-28-a-future-inside-a-returned-tuple-is-invalid-c.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
_l :: (fn(k : &String, io : Io) -> Impl(Future(usize)))(io.async({ k }(io : Io) => k.len()));
_t :: (fn(k : &String, io : Io) -> Tuple(Impl(Future(usize)), i32))((_l(k, io), i32(1)));
main :: (fn(io : Io) -> unit)({
  s := String.from("abc");
  r := _t(&s, io);
  (f, n) := r;
  println(`${io.await(f)} ${n}`);
});
export(main);
```

```text
error: returning '__yo_t_13792786737810403548' from a function with incompatible result type '__yo_t_103064…'
```

## Root cause

Not traced. The function's declared result, `Tuple(Impl(Future(usize)), i32)`, and the tuple its body builds get two C struct types: the tuple in
the signature keeps the opaque `Impl`, and the value holds the future's concrete type. A result that IS an `Impl(...)` is
resolved to the concrete type; one that contains it is not.

## Fix

Resolve the `Impl(...)` parts of a composite result as a bare one is resolved, or refuse the signature. Compare
`issues/2026-12-15-a-call-of-a-function-returning-an-option-of-an-impl-iterator-is-an-internal-compiler-error.md`, the same
position in an `Option`.

## Fixed (2026-12-30, v0.2.97)

The signature is refused with E0644, whose help names `BoxFuture(T)` and `JoinHandle(T)`. Test: `tests/impl-inside-a-type.test.yo`.
