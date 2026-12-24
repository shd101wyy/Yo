# The instance cache takes two type variables of one name for one inside a reference or a pointer

**Severity:** S3. Latent on v0.2.92: no wrong program is known there. Four that lend a `T` held behind such an instance (`Option(&(T, p))`, `?*T`) print the right numbers.

**Status:** fixed with `VERDICTS-127` rule R, which could not be right without it. Rule R binds the bounds of a function to the function's own variable, and the elements of its `xs : ArrayList(F)` were typed by the variable of the first function of the program that wrote `ArrayList(F)`. The bounds were not found there, so a missing method of an element was not reported (E0634), and `b := xs(i).clone(); b.rd()` at `F = &Foo` ran `impl(Foo, Rd)`. Tests: `tests/impl-ref.test.yo` ("a field, an element and a call result typed F …", whose other functions name their parameter `F` too), `tests/cli-cases/check-reports-e0634-beside-another-functions-parameter-of-the-same-name`.

Found 2026-12-23.

## Reproducer

`issues/repros/2026-12-23-the-instance-cache-takes-two-type-variables-of-one-name-for-one-inside-a-reference-or-a-pointer.yo`, checked, not run:

```yo
pragma(Pragma.AllowUnsafe);
Foo :: struct(n : i32);
Rd :: trait(rd : (fn(self : &Self) -> i32));
impl(Foo, Rd(rd : (fn(self : &Self) -> i32)(self.n)));
Hd :: (fn(comptime(Zq) : Type) -> comptime(Type))(struct(p : ?*Zq));
ix :: (fn(generic(Zq : Type), x : Hd(Zq), v : &Zq, where(Zq <: Rd)) -> i32)(v.rd());
export(ix);
```

`Hd`'s `Zq` and `ix`'s `Zq` are two variables. In the body of `ix` the receiver `v` has `ix`'s own (id 4966 in the measured run), and the parameter type `Hd(Zq)` carries `Hd`'s (id 4961), as printed by a temporary trace in `_type_binder_env_value`. With `Zq` renamed in one of the two the ids agree. The same happens across modules: `ArrayList(T)` holds `_ptr : ?*T`, so a function `(generic(T : Type), x : ArrayList(T), v : &T)` sees std's `T` inside `x`.

`Hd :: struct(p : Option(Zq))` and `Box(Zq)` are clean; `?*Zq`, `Option(*Zq)` and `Option(&Zq)` are not.

## Root cause

`_ctfe_args_equal_with` (`src/evaluator/calls/comptime-fn.yo`) decides whether an instantiation is already in the cache. Two arguments that ARE type variables are compared by id. Two that only CONTAIN one (`*T`, `&T`, a function type) are compared by `are_types_compatible_exact`, which accepts two different variables with one name. So the first module to write `Option(*T)` supplies the instance, with its own `T` inside, to every later `Option(*T)`.

## Fix

`_ctfe_type_variables_differ` (`src/evaluator/calls/comptime-fn.yo`): two arguments that mention different unresolved type variables, compared by id in the order they occur, are not the same instantiation. The risk is the reverse error, one type split into two instances because two copies of one variable carry different ids. Measured on the compiler's own C (`yo compile src/main.yo`, one tree, by the binary before and after): 11,833 struct types became 11,845, and the functions stayed 30,599. Peak memory was the same (5.94 GB).
