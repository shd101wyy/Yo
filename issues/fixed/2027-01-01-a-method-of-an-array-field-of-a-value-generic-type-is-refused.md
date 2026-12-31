# A method of an array field of a value-generic type is refused

**Severity:** S1

A valid program is refused:

```yo ignore
G :: (fn(comptime(N) : usize) -> comptime(Type))(struct(v : Array(u8, N)));
impl(generic(N : usize), G(N), size : (fn(self : &Self) -> usize)(self.v.len()));
main :: (fn() -> unit)({
  q := G(usize(5))(v : Array(u8, usize(5)).fill(u8(1)));
  println(q.size());
});
```

```text
error[E0610]: No method "len" on Array(u8, N): the type has no field or method with that name.
```

The same held for a length that is an associated constant (`Array(T, T.L)`).

## Cause

`record_member_miss` (`src/evaluator/values/impl.yo`) judged a receiver that is
not of `Self`'s constructor when its type held no type variable. A length that
only the instance has is no type variable, so `Array(u8, N)` counted as known,
and `judge_member_misses` found no `len` for it. On `develop` only.

## Repair

Such a receiver is judged when its type is a scalar. `Self`'s own constructor is
judged by name over every impl, whatever the arguments. Test:
`tests/cli-cases/check-a-member-of-self-over-a-length-the-instance-has`.
