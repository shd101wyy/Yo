# A closure's store of one capture into another is unseen when a loop's second turn makes it, or when it stores a `match` payload

**Severity:** S1: safe code reads freed memory, and `yo check` accepts it.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/capture-flow-loop.yo` (E0911), `tests/origins/facts/review/capture-flow-payload.yo` (E0911).

Found on 2026-12-26 by lane loans-solve, with the rows for the flows between a closure's captures (LOAN_FACTS_PASS
§5.6). The released v0.2.93 accepts the first two programs, and so does the tree checker of combined-13 (3a0f2b8b0f). The
loans pass refuses all three (E0911, rule C1).

## Reproducers

`tests/origins/facts/review/capture-flow-loop.yo`: `t` is `rz` at the first store and `rx` at the second.

```yo ignore
(mut(c) : Impl(FnMut() -> unit)) = ({ s : &mut h, rx : &x, rz : &z }() => {
  (mut(t) : &String) = rz;
  (mut(i) : i32) = i32(0);
  while(i < i32(2), i = (i + i32(1)), {
    s.* = .Some(t);
    t = rx;
  });
});
```

`tests/origins/facts/review/capture-flow-payload.yo`: what is stored is taken out of a captured `Option(&String)`.

```yo ignore
(mut(c) : Impl(FnMut() -> unit)) = ({ s : &mut h, ox, oz }() => {
  match(ox, .Some(r) => {
    s.* = .Some(r);
  }, .None => ());
});
```

`tests/origins/facts/review/capture-flow-field.yo`: the place stored into is behind a field of a captured holder,
`({ a, &mut s }() => { s.r.push(a); })`. There the checker calls the captured `a` a local of the body (E0912), which
is the wrong reason (`issues/fixed/2026-11-14-a-reference-a-by-value-capture-holds-stored-through-a-mut-capture-is-rejected-as-a-body-local.md`),
and says nothing of the enclosing body.

`x` ends before `h` is read. With `--sanitize address --optimize 0` each reads freed storage
(`stack-use-after-scope`).

## Root cause

Observed only. The checker's summary of what a closure's body stores into its captures reads the roots of the stored
expression at the store: a local that is given a capture further down the loop, and a pattern's binding, lead to no
capture. The pass has no summary: the body asks its literal for each pair its flows put together.
