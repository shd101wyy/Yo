# Two type constructors that hold each other: the field that links them cannot be used

**Severity:** S2: right programs do not compile, some with an internal compiler error or a stack overflow in `yo check`. No wrong code runs.

**Status:** OPEN (found 2026-12-28 with v0.2.95's compiler, while the regression of `tests/origins/unsound/recursive-origins-mutual-pos.yo` was fixed). `tests/mutual-type-constructors.test.yo` has what works: a value whose link is empty and not touched.

## Reproduction

With origins as parameters, the types are made and the link cannot be used:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Bk :: (fn(comptime(r) : Origin, comptime(s) : Origin) -> comptime(Type))(struct(link : Option(Box(Nd(s, r))), c : &(String, r)));
Nd :: (fn(comptime(p) : Origin, comptime(q) : Origin) -> comptime(Type))(struct(a : &(String, p), b : &(String, q), next : Option(Box(Bk(q, p)))));
main :: (fn() -> unit)({
  x := String.from("x");
  y := String.from("y");
  n := Nd(x, y)(a : &x, b : &y, next : .Some(Box.new(Bk(y, x)(link : .None, c : &y))));
  match(&n.next, .Some(k) => println(&k.*.*.c.*), .None => println("none"));
});
export(main);
```

```text
error: incompatible pointer types initializing '__yo_t_7759059317445217355' (aka 'void **') with an expression of type '__yo_t_6066812591811230754'
```

With `.next : .None` in the same program:

- `n.next.is_none()`: the C calls a function that is not declared.
- `gen({ n : &n }() => { yield(n.a.len()); })`: E1301, "a `gen` expression's frame was not laid out".
- `io.async({ n : &n }(e : Io) => { ... })`, and a closure `{ n : &n }() => ...` passed as `Impl(Fn() -> usize)`: E1301, "Failed to transpile part of main's body".
- the link as an `ArrayList(Bk(q, p))`: `n.next.len()` is E0610, "No method `len` on ArrayList(recur_yo_id_…)".

With a type as the parameter, `yo check` overflows its stack (4 GB) before it says anything:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
A :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, b : Option(Rc(B(T)))));
B :: (fn(comptime(T) : Type) -> comptime(Type))(struct(w : T, a : Option(Rc(A(T)))));
main :: (fn() -> unit)({
  x := A(String)(v : String.from("x"), b : .None);
  println(&x.v);
});
export(main);
```

## Cause

While a constructor runs, a call of itself gives a stand-in, a type variable named `recur_<function id>` (`_recursive_placeholder`, `src/evaluator/calls/comptime-fn.yo`). When the constructor returns, the stand-in in its own fields becomes the type itself. The one inside the other constructor's type (`Bk(q, p)` in a field of `Nd(p, q)`) is not replaced, and that type stays in the cache with it. So the type of the link still holds a type variable: codegen writes it as `void*`, a generic body is not specialized for it, and it is not the `Bk` that a program makes.

The overflow of the second program was not looked into.
