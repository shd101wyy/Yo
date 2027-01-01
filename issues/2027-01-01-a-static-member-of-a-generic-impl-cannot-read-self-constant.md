# A member without `self` of a generic impl cannot read a constant as `Self.C`

**Severity:** S2 (a valid program is refused)

**Since:** v0.2.97 at the latest; older releases were not tried.

```yo ignore
T :: trait(C : i32, mk : (fn(k : i32) -> i32));
A :: (fn(comptime(Q) : Type) -> comptime(Type))(struct(x : Q));
impl(generic(Q : Type), A(Q), T(C : i32(1), mk : (k -> (k + Self.C))));
```

```text
error[E0406]: No member "C" on the type A(Q): it has no field, constant or method with that name.
```

With `mk : (fn(self : &Self, k : i32) -> i32)` the program is right, and so is a plain
`impl(A, …)`.

A second form is a message of the compiler about itself: two traits of one constructor
with two values of the constant, for one generic type.

```yo ignore
T :: (fn(comptime(K) : Type) -> comptime(Trait))(trait(C : i32, mk : (fn(self : &Self, k : K) -> i32)));
impl(generic(Q : Type), A(Q), T(u8)(C : i32(1), mk : ((self, k) -> (i32(k) + Self.C))));
impl(generic(Q : Type), A(Q), T(i64)(C : i32(2), mk : ((self, k) -> (i32(k) + Self.C))));
```

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
```

A third form: a constant of a trait read by its bare name, which a plain impl and a generic
impl without a trait accept, is E0401 in a generic impl of a trait.

```yo ignore
T :: trait(C : i32, D : i32);
impl(generic(Q : Type), A(Q), T(C : i32(1), D : (C + i32(1))));
```

A fourth form: in a generic impl without a trait, a constant that reads another one of the impl
through a written type is E0406. `Self.WIDTH` and `WIDTH` are right there.

```yo ignore
impl(generic(Q : Type), A(Q), WIDTH : size_of(Q), OTHER : A(i32).WIDTH);
impl(generic(Q : Type), A(Q), WIDTH : size_of(Q), OTHER : (A(Q).WIDTH + usize(1)));
```

## Workaround

Give the member a receiver, `self : &Self`, and call it on a value.

## Cause

Not examined. The signature of the first form names no type variable, so an error of its
definition is reported where it stands.
