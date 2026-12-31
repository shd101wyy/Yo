# A value of one function's `Impl(Trait)` type is accepted where another function's is expected

**Severity:** S3: an invalid program is accepted, and it runs as written. The caller depends on two functions hiding one type, so changing the body of either breaks it. v0.2.93 is affected.

Found 2026-12-25 by lane opaque-last, fixing [the opaque value accepted where its hidden type is written](fixed/2026-12-24-an-opaque-value-is-accepted-where-its-hidden-type-is-written.md).

## Reproducer

```yo
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
mk :: (fn(n : i32) -> Impl(Num))(C(n : n));
mk2 :: (fn(n : i32) -> Impl(Num))(C(n : (n + i32(1))));
main :: (fn() -> unit)({
  mut(o) := mk(i32(1));
  o = mk2(i32(2));
  o.get();
});
export(main);
```

`yo check` accepts it. Expected: E0601 at the assignment. When `mk2` returns another type that implements `Num`, it is E0601 today, and nothing in the signatures of `mk` and `mk2` tells the caller which case it has.

## Cause

`_compat_impl` (`src/types/compatibility.yo`) compares two opaque types by what they hide. A comparison by the function that declared them needs an identity that every copy of the type keeps: a signature evaluated again gives its `Impl(...)` a new id, and one function's results would then disagree with each other.
