# An `impl` of a trait by another name takes no associated type

**Severity:** S3: refused, with a message that names the wrong cause; writing the trait's own name works.

```yo
It :: Iterator;
Count :: struct(n : i32);
impl(
  Count,
  It(
    Item := i32,
    next : (fn(self : &mut Self) -> Option(i32))({
      self.n = (self.n + i32(1));
      if(self.n > i32(3), .None, .Some(self.n))
    })
  )
);
main :: (fn() -> unit)({
  for(Count(n : i32(0)), _x => ());
});
export(main);
```

```text
error[E0640]: `Item := …` gives the entry `It` no member.
help: a member is given with `:`: write `Item : …`
```

With `Iterator(` in place of `It(` it is right. Seen with v0.2.97.

## Root cause

Not looked for. The entry of the `impl` is not taken for a trait before its members are read.
