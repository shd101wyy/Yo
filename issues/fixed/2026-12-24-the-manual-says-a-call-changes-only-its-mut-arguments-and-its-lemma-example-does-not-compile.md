# The verification manual: a false sentence about what a call can change, and an example that does not compile

**Severity:** S3: documentation. A reader who trusts the first writes a contract that is false at run time; the second is an E0901 for whoever copies it.

**Status:** fixed 2027-01-01 (v0.3.0). The lemma example takes `xs : &ArrayList(i32)` since 2026-12-31, and the sentence about the frame of a call now names cells, atomics and a module's `mut` variables.

**Found:** 2026-12-24, while `plans/reference/VERIFICATION_COVERAGE.md` was written. Both are in
`docs/en-US/FORMAL_VERIFICATION.md` and its `docs/zh-CN/` twin. Seen with the released v0.2.93.

## 1. The frame of a call

"Contracts" says:

> the frame of a call is its `&mut` arguments: every other value the caller owns or borrows keeps what it was before
> the call, because a value has one owner, so a callee that is not passed it cannot reach it.

A value in a shared cell changes through a `&` argument, and through no argument at all when the cell is a
module-level value:

```yo
{ println } :: import("std/fmt");
{ RefCell } :: import("std/sync/refcell");
poke :: (fn(h : &Rc(RefCell(i32))) -> unit)({
  h.*.*.with_mut(v => {
    v.* = i32(7);
  });
});
main :: (fn() -> unit)({
  c := Rc.new(RefCell(i32).new(i32(0)));
  println(c.*.with(v => v.*));
  poke(&c);
  println(c.*.with(v => v.*));
});
export(main);
```

It prints `0` and then `7`. The verifier's own fixtures know this:
`tests/spec/fixtures/valid/frame-boundary-cell-handle.yo` and `frame-boundary-cell-global.yo` are kept out of the
subset for it, and PROOF_KERNEL §11.3 makes every place that holds an `UnsafeCell` and that an argument reaches
unknown after a call.

**Fix:** add the exception: a `Cell`, `RefCell`, `Mutex` or atomic that the callee can reach (through a `&`, a handle
such as `Rc`, or a module-level value) may have changed.

## 2. The lemma example

"Lemmas: proofs by induction" defines `member` with `xs : ArrayList(i32)` by value and uses `xs` twice in one arm:

```text
error[E0901]: use of moved value: `xs`
6 |       true => (member(xs, n - usize(1), v) || (xs(n - usize(1)) == v))
```

`tests/spec/fixtures/valid/lemma-member-frame.yo` has the working form, with `xs : &ArrayList(i32)`, and `a` and `b`
by reference in `member_frame`.

**Fix:** use the fixture's text. `scripts/check-docs.py` did not catch it because it compiles only blocks that hold
`export(`, `test(` or `main ::`. Give the block an `export(member, member_frame);` so that it does.
