# An opaque value that is moved forgets what its hidden cell may get

**Severity:** S1

A closure that captures `&c`, `c` a `Cell(Option(&str))`, is moved to another name. A borrow put into `c` afterwards is
not seen at the moved closure, so it reads a freed string. The tree checker and the loan-facts pass both accept
it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
main :: (fn() -> unit)({
  c := Cell(Option(&str)).new(.None);
  (f : Impl(Fn() -> usize)) = ({ &c }() => match(c.get(), .Some(s) => { println(s); s.len() }, .None => usize(0)));
  h := f;
  { s := String.from("hello heap string"); c.set(.Some(s.as_str())); };
  println(`${h()}`);
});
export(main);
```

`yo check` accepts it.

## Root cause and direction

A move relates the origins of the two types with their variance. A cell makes a position invariant, and the hidden
type of an opaque value is not looked into, so its position is taken as covariant (`src/evaluator/loans/relate.yo`). A
position of an opaque type is invariant unless the hidden type is known and has no cell.
