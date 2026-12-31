# A type with an origin parameter behind a `&Dyn(Tr)` does not compile

**Severity:** S2: a right program is accepted by `yo check` and its C does not compile. No wrong code runs.

**Status:** OPEN (found 2026-12-28 with v0.2.95's compiler).

## Reproduction

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Nm :: trait(nm : (fn(self : &Self) -> usize));
Nd :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(a : &(String, p)));
impl(generic(p : Origin), Nd(p), Nm(nm : (self -> self.a.len())));
main :: (fn() -> unit)({
  x := String.from("x");
  n := Nd(x)(a : &x);
  (d : &Dyn(Nm)) = dyn(&n);
  println(d.nm());
});
export(main);
```

```text
error: use of undeclared identifier '__yo_wrap___yo_t_7783288158535879022___yo_t_12837193794983469338_P___yo_v_nm'
```

`n.nm()` in place of `d.nm()` works (without the line that makes `d`), and so does a `&Dyn(Nm)` of a type with a type parameter (`impl(generic(T : Type), Nd(T), ...)`).

## Cause

Not looked into. The method table names a wrapper for `nm` that is not emitted, so the method of an `impl` that is generic in an origin is probably not specialized for the table.
