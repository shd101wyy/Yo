# A type function over a number is refused at a generic definition

**Severity:** S3

`Pick` compiles when it is called with a known number. A generic type that calls
it with its own number parameter is refused:

```yo ignore
Pick :: (fn(comptime(K) : usize) -> comptime(Type))(match(K, usize(3) => String, _ => usize));
G :: (fn(comptime(N) : usize) -> comptime(Type))(struct(v : Pick(N)));
impl(generic(N : usize), G(N), s : (fn(self : &Self) -> usize)(self.v.len()));
```

```text
error[E0609]: Pattern usize(3) cannot match a value of type Type (no `==` between them)
```

## Cause

Not found. A compiler of `try/v99-b1`, without the member-of-`Self` rule, does the
same, so it is not that rule's.
