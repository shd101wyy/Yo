# A missing bound (E0634) in the argument of a `comptime_expect_error` is raised all the same

**Severity:** S3

```yo
Container :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(
  generic(T : Type),
  Container(T),
  eq0 : (fn(self : &Self, other : &T) -> bool)({
    comptime_expect_error(self.value == other.*);
    return(false);
  })
);
main :: (fn() -> unit)({
});
export(main);
```

```
error[E0634]: no bound of `T` provides `==` (`T` declares no bound)
  --> e3.yo:6:38
```

The error is noted for the definition while it is tried and raised where the trial ends, so the call around it does not see it. v0.2.97 does
the same. A test of a missing bound has to put the whole definition into the argument.
