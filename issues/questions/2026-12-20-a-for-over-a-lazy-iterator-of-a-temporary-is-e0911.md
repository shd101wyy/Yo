# A `for` over a lazy iterator of a temporary is E0911

**Status:** open design question (`issues/questions/`); not a bug — this is the
language's current rule working as designed.

## The question

Rust keeps the scrutinee's temporaries alive through the whole loop, so this is
fine there:

```rust
for s in format!("{a},{b}").split(",") {
    // the temporary String lives as long as the loop
}
```

Yo's `for` desugar evaluates the source expression in a hidden statement of its
own, so a temporary owned by the source ends before the first `next()`:

```yo
_list :: (fn(items : &str) -> ArrayList(String))({
  mut(out) := ArrayList(String).new();
  // E0911: the iterator lends views of `String.from(items)`, a temporary
  // that ends with the `for`'s hidden statement, while `s` lives on.
  for(String.from(items).split(","), s => out.push(s.to_owned()));
  out
});
```

Minimal reproducer: the line above inside a function taking `items : &str`
(`tests/errors-as-values-styles.test.yo`'s `_list` before this lane's fix).

## Why the rule exists today

The pieces are views (`&(str, p)`) rooted in the subject; if the subject is a
temporary, every piece reads freed bytes the moment the hidden statement ends.
E0911 fires at type-check time, which is the safe side. The current
workarounds are both fine to write:

```yo
for(items.split(","), s => out.push(s.to_owned()));   // borrow the owner directly
src := String.from(items);
for(src.split(","), s => out.push(s.to_owned()));     // bind the owner to a local first
```

## Recommendation

Have the `for` lowering hold the source expression's temporaries for the whole
loop, the way it already binds a place source to `for_src`: extend that
binding to a value source, so the desugar keeps the owner alive instead of
rejecting it. Until then, write `for(items.split(","), …)` or bind the owner
to a local first (both done in this lane's swept files). Found on the
str-views landing branch, where `split` turned lazy and every
`for(<temporary>.split(…))` site started to trip the rule
(`tests/internal/reserved-names.test.yo` was one).
