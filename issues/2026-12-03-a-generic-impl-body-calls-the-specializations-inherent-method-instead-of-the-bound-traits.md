# A generic impl's body calls the specialization's inherent method instead of the bound trait's method of the same name

**Severity:** S2 — the program calls a different function than the one its bound names: `BufWriter(File).flush` ran `File`'s inherent `flush` (an `fsync`) instead of `File`'s `Writer.flush` (a no-op), silently.

- Filed: 2026-12-03 by lane v84-e3 (ERRORS_AS_VALUES E-3b). Found when `File`'s inherent `flush` started returning `Future(Result(unit, IoError), Io)` while `Writer.flush` still returned `Future(unit, IoExn)`: the bundle check rejected `BufWriter(File).flush`'s `e.io.await(self._inner.flush(io), e)` in `tests/io/bufio.test.yo` ("Effect argument does not match the future's effect bundle: the future's effect type: Io; the argument's type: IoExn").
- Status: open. `std/io/bufio.yo` now calls the bound explicitly, `(W <: Writer).flush(&self._inner, io)`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Speak :: trait(say : (fn(self : &Self) -> i32));
Dog :: struct(n : i32);
impl(Dog, say : (fn(self : &Self) -> i32)(i32(1)));
impl(Dog, Speak(say : (fn(self : &Self) -> i32)(i32(2))));
Wrap :: (fn(comptime(T) : Type) -> comptime(Type))(struct(inner : T));
impl(generic(T : Type), where(T <: Speak), Wrap(T), get : (fn(self : &Self) -> i32)(self.inner.say()));
main :: (fn() -> unit)({
  w := Wrap(Dog)(inner : Dog(n : i32(0)));
  println(`${w.get()}`);
});
export(main);
```

`Wrap(T).get` is written against `T <: Speak`, so `self.inner.say()` names `Speak.say` (2). The specialization `Wrap(Dog)` resolves it to `Dog`'s inherent `say` and prints 1.

## Cause

Not traced. Method lookup in a specialized generic body sees the concrete type and takes its inherent method first, as it would for a call written on `Dog` directly; the bound that typed the generic body is not consulted.

## Fix direction

In a generic body, a method call on a value whose type is a type parameter resolves through the parameter's bounds (Rust's rule); the inherent methods of the specialization are not candidates. A test with the reproducer goes with the fix.
