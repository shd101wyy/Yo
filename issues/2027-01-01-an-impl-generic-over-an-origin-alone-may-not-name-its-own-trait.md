# An impl generic over an origin alone may not name its own trait

**Severity:** S3: a valid program is refused, with a clear place and a false reason; there is another way to write it.

**Status:** OPEN. Found 2027-01-01; v0.2.98 does the same.

## Reproducer

```yo
Ob :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(i32, p)));
B :: trait(go : (fn(self : &Self) -> i32), val : (fn(self : &Self) -> i32));
impl(
  generic(p : Origin),
  Ob(p),
  B(
    val : (fn(self : &Self) -> i32)(i32(2)),
    go : (fn(self : &Self) -> i32)((Self <: B).val(self))
  )
);
main :: (fn() -> unit)(());
export(main);
```

```
error: Type "Ob(origin(p))" does not implement trait "B".
```

The order of the two members does not matter. The same program with `impl(T, B(...))`, or generic over a type, is accepted.

**Workaround:** `self.val()`. Inside this impl it reaches the impl's own `val`.

## Root cause

The members of an impl with no open type are evaluated at the definition, and a generic impl is entered in the registry after its members. `(Self <: B)` asks the registry alone (`type_implements_trait_bool`, `src/evaluator/exprs/implements.yo`).

## Fix

The witness should count the impl being evaluated (`impl_in_flight_header_at`), and the read of a member through it should take the member from there, as `in_flight_instance_members` does for a call (`src/evaluator/values/impl.yo`).
