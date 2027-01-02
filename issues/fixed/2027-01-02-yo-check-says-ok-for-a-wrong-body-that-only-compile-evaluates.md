# `yo check` says OK for a wrong body that only `yo compile` refuses

**Severity:** S2 — a wrong program passes `yo check`; `yo compile`, `yo build` and `yo test` refuse it, so nothing unsound is built.

**Status: FIXED** (v0.2.100), with [a wrong destructor of a generic type](2027-01-02-check-accepts-a-wrong-destructor-of-a-generic-type-that-compile-refuses.md): `yo check` judges the bodies of an `impl` that a type constructor makes, and the `drop` of a generic type that is only dropped. Each of the three programs below is E0911 under `yo check` with the compiler of af7f3143c6. Found 2027-01-02 by an independent reader of the loan-facts pass, on origin/try/v100 18ec5230b2.

## Reproducer

Each program has one function with this wrong body (`r` borrows `s`, which is written while `r` is live):

```yo ignore
{
  mut(s) := String.from("a string that is long enough for the heap");
  r := s.as_str();
  s = String.from("x");
  println(r);
}
```

1. A method in the `impl` that a type constructor writes in its own body:

   ```yo ignore
   S :: (fn(comptime(T) : Type) -> comptime(Type))({
     S0 :: struct(v : T);
     impl(S0, bad : (fn(self : &Self) -> unit)({ /* the body above */ }));
     S0
   });
   main :: (fn() -> unit)({
     x := S(i32)(v : i32(1));
     x.bad();
   });
   ```

2. The same as a member of a trait, `impl(S0, B(bad : …))`.
3. `drop` of a generic type that the program only drops: `impl(generic(T : Type), S(T), Drop(drop : (fn(self : &mut Self) -> unit)({ … })))` with `_x := S(i32)(v : i32(1));` in `main`.

`yo check` ends with 0 and prints no error. `yo compile` gives:

```text
error[E0911]: Cannot write `s` here: `r` borrows `s` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `s`, the places inside it and the places containing it are not written.
```

## Root cause (not traced)

By the symptom, the body is evaluated as an instance only when code generation asks for it: a method of a type made at compile time has no evaluation at its definition that counts, and a `drop` is called by no expression of the program.

## Fix direction

`check` should evaluate the instances that code generation would ask for, or say how many bodies it did not judge, as it does for the bodies of tests. A test: the three programs as CLI cases of `yo check`.
