# A generic call with an opaque value changes the impl later calls run

**Severity:** S1 (the wrong implementation runs, no diagnostic). Fixed in v0.2.95; v0.2.94 has it.

```yo ignore
Tag :: (fn(comptime(A) : Type) -> comptime(Trait))(trait(tag : (fn(self : &Self) -> i32)));
impl(Both, Tag(i32)(tag : ((self) -> i32(32))));
impl(Both, Tag(bool)(tag : ((self) -> i32(1))));
ask :: (fn(generic(A : Type, G : Type), g : &G, a : A, where(G <: Tag(A))) -> i32)(g.tag());
hide :: (fn() -> Impl(Tag(i32)))(Only(k : i32(0)));
h := hide();
ask(&h, i32(7));      // 32
ask(&both, true);     // 32, and 1 without the call before it
```

With a member that takes an `A` the second call was E0601 on a right program. A
method of a generic `impl` over such a value did the same to later calls of it.

## Cause

The check of a generic body records, per method call on a type parameter, the
traits its bounds supply the method from; a specialization takes its candidates
from those traits (`_record_bound_method_site`, `src/evaluator/calls/function.yo`).
The test for "a type parameter" was also true of an opaque value type, which is
what the parameter IS in a specialization at `Impl(Tag(i32))`. That
specialization overwrote the record with `Tag(i32)`, and every later one read it.

## Fix

The record is made for a type variable only (`_is_type_variable_receiver`). A
specialization at an opaque type reads the record, as at any other type.

Test: `tests/opaque-receiver-method-site.test.yo`.
