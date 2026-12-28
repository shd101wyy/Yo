# An `ensures` of a trait member that contains a `match` is typed by the member's function type

**Severity:** S2: a valid contract on a trait member is refused (E0601) as soon as the trait has an `impl`; the author has to write it without `match`.

Found by the YIR printer lane (`CNames`, `src/codegen/yir/names.yo`), with the seed v0.2.94.

```yo
{ String } :: import("std/string");
N :: enum(Yo(label : String), Fixed(name : String));
T :: trait(
  member : (fn(self : &Self, name : &N, ensures(match(name, .Fixed(fixed) => (c_name == fixed.*), .Yo(_) => true))) -> (c_name : String))
);
S :: struct(a : i32);
impl(S, T(member : ((self : &Self, name : &N) -> match(name, .Yo(l) => l.clone(), .Fixed(l) => l.clone()))));
main :: (fn() -> unit)({
  s := S(a : i32(1));
  _x := s.member(&N.Fixed(name : String.from("a")));
});
export(main);
```

`yo check`:

```
error[E0601]: Incompatible type with expected type:
- Expected: fn(self : &S, name : &N) -> String
- Actual  : bool
  --> tmp/tm.yo:4:86
```

Expected: the clause is a `bool`, as it is in a plain function, where the same
`match` is accepted.

The caret is at the `==` of the first arm. The clause of the member seems to be evaluated
while the expected type of the `impl`'s member value (the function type) is
still set, and a `match` hands the expected type down to its arms; a clause
without a `match` or a `cond` does not read it. Not confirmed in the code: the
place to look is where an `impl`'s member takes over the trait's clauses.
