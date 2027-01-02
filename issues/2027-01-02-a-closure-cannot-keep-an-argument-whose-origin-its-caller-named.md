# A closure cannot keep an argument whose origin its caller named

**Severity:** S3 (a right program is refused; a loop instead of the closure is accepted)

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
each :: (fn(generic(q : Origin, T : Type), xs : &(ArrayList(T), q), f : &mut Impl(FnMut(x : &(T, q)) -> unit)) -> unit)({
  (mut(i) : usize) = usize(0);
  while(i < xs.len(), i = (i + usize(1)), f(&xs(i)));
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(3));
  (mut(best) : Option(&i32)) = .None;
  each(&xs, { &mut best }(x) => {
    best.* = .Some(x);
  });
  match(best, .Some(b) => println(b), .None => ());
});
export(main);
```

```
error[E0923]: Cannot store a value into `best.*` that holds origin `q`: the type there is declared over the origin of a capture, and nothing says that origin `q` lives as long, so the reference could outlive what it points into.
help: declare both positions over one origin, or store an owned value (`.clone()`)
```

`x` is a reference into `xs` in every call, for `q` is a binder of `each` and not of the closure's own type, and `xs`
lives as long as `best`.

## Cause

The closure's body is judged for itself: there `q` is a name like any other, and nothing in its type says that it is the
loan of the one call to `each`. The relation between `q` and the captured place is known only where the closure is made.

## Repair

Give the facts of the body (`q` flows into the capture) to the maker and judge them there with the call's loans, as the
facts of a function are judged at its calls (`plans/reference/LOAN_FACTS_PASS.md`).
