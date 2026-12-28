# A `for` keeps the items of a generator that writes the list they are in

**Severity:** S1: safe code reads freed memory, and `yo check` accepts it.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/gen-item-kept-by-a-for.yo` (E0911), `tests/origins/facts/review/gen-item-same-element-twice.yo` (E0911), `tests/origins/facts/review/gen-item-same-field-in-a-loop.yo` (E0911), `tests/origins/facts/review/gen-item-shared-then-written.yo` (E0911).

Found on 2026-12-26 by lane loans-solve, with the rows for what a `yield` hands out. The released v0.2.93 accepts it, and
so does the tree checker of ac2145acab. The loans pass refuses it (E0911, rule C2, in the generator's body).

## Reproducer

`tests/origins/facts/review/gen-item-kept-by-a-for.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
grow :: (fn(xs : &mut ArrayList(i32)) -> Impl(Iterator(Item := &i32)))(
  gen({ xs }() => {
    yield(&xs(usize(0)));
    (mut(i) : i32) = i32(0);
    while(i < i32(1000), i = (i + i32(1)), {
      xs.push(i);
    });
    yield(&xs(usize(1)));
  })
);
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(7));
  mut(all) := ArrayList(&i32).new();
  for(grow(&mut xs), x => {
    all.push(x);
  });
  for(&all, r => println(r.*));
});
export(main);
```

With `--sanitize address --optimize 0`: `heap-use-after-free`, a read of 4 bytes.

## Root cause

An item of a generator over a `&mut` capture must not outlive the next `next()`. The tree checker judges that in the
consumer: `a := g.next(); b := g.next(); use(a)` is E0911. A `for` has no such check, and the generator's body is not
asked either, though `xs.push(i)` runs while the consumer may hold `&xs(usize(0))`.

The loans pass has the rule where it belongs: what a `yield` hands out is live at every later step of the body
(LOAN_FACTS_PASS §5.4, `OriginKind.Item`), so the body above is refused whoever consumes it.
