# The instance cache takes two type variables of one name for one inside a reference or a pointer

**Severity:** S3. Latent: no wrong program is known. Four that lend a `T` held behind such an instance (`Option(&(T, p))`, `?*T`) print the right numbers on v0.2.92. It did break a lane that trusted the variables of a specialization (`VERDICTS-127` rule R's prototype): the function's own `T` was a different variable from the one its body was bound to.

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

Compare the variables inside a structural type by id too. The risk is the reverse error: one type split into two instances where two copies of one variable carry different ids. So the change is measured by the number of type instances on `check ./src` before and after, and it lands apart from rule R.
