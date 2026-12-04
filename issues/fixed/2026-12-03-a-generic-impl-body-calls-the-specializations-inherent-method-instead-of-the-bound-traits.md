# A generic impl's body calls the specialization's inherent method instead of the bound trait's method of the same name

**Severity:** S2 — the program calls a different function than the one its bound names: `BufWriter(File).flush` ran `File`'s inherent `flush` (an `fsync`) instead of `File`'s `Writer.flush` (a no-op), silently.

- Filed: 2026-12-03 by lane v84-e3 (ERRORS_AS_VALUES E-3b). Found when `File`'s inherent `flush` started returning `Future(Result(unit, IoError), Io)` while `Writer.flush` still returned `Future(unit, IoExn)`: the bundle check rejected `BufWriter(File).flush`'s `e.io.await(self._inner.flush(io), e)` in `tests/io/bufio.test.yo` ("Effect argument does not match the future's effect bundle: the future's effect type: Io; the argument's type: IoExn").
- Status: fixed 2026-12-04 (lane v84-fix-bound, branch `v0284/fix-bound`).

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
Speak :: trait(say : (fn(self : &Self) -> i32));
Dog :: struct(n : i32);
impl(Dog, say : (fn(self : &Self) -> i32)(i32(1)));
impl(Dog, Speak(say : (fn(self : &Self) -> i32)(i32(2))));
Wrap :: (fn(comptime(T) : Type) -> comptime(Type))(struct(inner : T));
impl(generic(T : Type), where(T <: Speak), Wrap(T), get : (fn(self : &Self) -> i32)(self.inner.say()));
call_say :: (fn(generic(T : Type), x : &T, where(T <: Speak)) -> i32)(x.say());
main :: (fn() -> unit)({
  w := Wrap(Dog)(inner : Dog(n : i32(0)));
  d := Dog(n : i32(0));
  println(`${w.get()} ${call_say(&d)}`);
});
export(main);
```

`Wrap(T).get` and `call_say` are written against `T <: Speak`, so `say` on a
receiver of type `T` names `Speak.say` (2). On develop `d6db05aaa` both print 1:
the specialization at `T = Dog` called `Dog`'s inherent `say`. Not only generic
impls: a `&T` or `T` parameter of a generic `fn` did the same. With two traits
supplying `say` and no inherent one, the `where` bound did select the right
trait (`tests/impl.test.yo` `use_trait_a`/`use_trait_b`).

## Cause

A generic body is checked with its type parameters abstract (a `SomeT`), then
evaluated again per specialization as a clone with each parameter bound to its
concrete type. With the parameter abstract, `get_receiver_methods_by_name_from_env`
(`src/env.yo`) finds `say` only through the bounds (`Speak`). In the
specialization the receiver's type is `Dog`, and the lookup's inherent-first
filter (a type's own method shadows a same-name trait method, right for a
receiver whose type the body names) dropped `Speak.say` before overload
selection ran, so the where-bound preference in `_select_matching_overload`
(`src/evaluator/calls/function.yo`) never saw it. Nothing in the specialized
clone records that the receiver was a type parameter.

## Fix

Rust's rule: a method called on a value whose type is a type parameter is one
of the methods its bounds supply.

- `_find_receiver_method_of` (`src/evaluator/calls/function.yo`): when the
  receiver is a type parameter (or a reference to one), the traits its hits
  come from are recorded at the call site, keyed by the method name's source
  position, which every specialization's clone of the body shares (the
  `trial_body_site` keying). A concrete receiver at a recorded site is a
  specialization's: its lookups pass those traits.
- `get_receiver_methods_of_bounds_from_env` (`src/env.yo`): with bound traits
  given, the candidates are the receiver's methods of those traits (from the
  generic registry when the direct registry has none); the inherent methods and
  other traits' methods are not candidates. When the receiver supplies none of
  them, the lookup is the ordinary one.

A concrete receiver in the same generic body (`d : &Dog` beside `x : &T`) keeps
the inherent method: its site has no record.

`std/io/bufio.yo`'s `BufWriter(W).flush` can call `self._inner.flush(io)`
again; the workaround `(W <: Writer).flush(&self._inner, io)` also works.

Std types with an inherent method named like a method of a trait they
implement: `File` (`flush`, `seek`, `position`), `IpAddr` (`cmp`) and the
digests (`new`, `update`). All but `File.flush` delegate to or match the
inherent one, so only `File.flush` in a `Writer`-bounded body changes
behaviour, to the documented one.

## Tests

- `tests/impl.test.yo`: "A type-parameter receiver calls its bound's method, not the inherent one of the same name" (generic impl field, `&T` and `T` parameters, a concrete receiver beside a type-parameter one).
- `tests/async-await.test.yo`: "Test a generic impl awaits its bound's future-returning method on a field, not the inherent one" (the `BufWriter(File).flush` shape).
