# A closure literal for a function bound that names its own parameter's origin is refused

**Severity:** S3 (a right program is refused; write a named function)

## Reproducer

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
apply :: (
  fn(f : Impl(Fn(text : &String, kept : &mut ArrayList(&(String, text))) -> unit), x : &String, y : &mut ArrayList(&(String, x))) -> unit
)(f(x, y));
main :: (fn() -> unit)({
  t := String.from("a text");
  mut(kept) := ArrayList(&String).new();
  apply((text, kept) => kept.push(text), &t, &mut kept);
});
export(main);
```

```text
error[E0923]: Cannot return a value that holds the origin of `x`: the type there is declared over the origin inside `f`, and nothing outlives it.
```

The bound says that what `kept` holds has the origin of `text`, and `apply` gives it `x` and a list over `x`. The same
bound as a function pointer (`f : (fn(text : &String, …) -> unit)`) with a named function is accepted.

## Cause

Not found. In the bound's own slots a name of the bound's parameter is that parameter's variables (`_named`,
`src/evaluator/loans/derive.yo`, `bound_labels`), and the call through the bound relates them to `f`'s positions.

Found by a reader of v0.2.100 (row NP_cla_ok). v0.2.99 refuses it too.
