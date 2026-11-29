# A holder with a spelled origin, lent `&mut` to a callee that stores an argument in it, does not freeze the lent place

**Severity:** S1 — a safe program passes `yo check`, compiles, and reads freed memory (ASan: heap-use-after-free). No `unsafe`, no raw pointer, no `assumed`. The store is a method or a free function whose signature says exactly what it does.

- Filed: 2026-11-29, found while probing the coroutine design ([`plans/backlog/COROUTINES.md`](../plans/backlog/COROUTINES.md) §7; VERDICTS-98 probes `p05e`, `p05f`, `v_a`). It is a general bug with no coroutine in it, and is fixed whether or not coroutines are adopted. It blocks only the reserved fixed-origin reading of a resume argument (COROUTINES Q4).
- Status: open.
- Seen on: the v0.2.80 seed (bundled std) and a develop-built binary (`yo 0.2.80`, the tree's std), 2026-11-29. Both accept all the accepted shapes below.
- No duplicate. The nearest records are fixed: `issues/fixed/2026-11-07-a-flow-inferred-holder-lent-mut-to-a-callee-keeps-its-old-origin-set.md` (the same shape for a holder whose origin is flow-inferred) and `issues/fixed/2026-11-08-a-field-write-of-a-reference-does-not-join-the-holders-flow-set.md`.

## Reproducer

`issues/repros/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

Keep :: (fn(comptime(p) : Origin) -> comptime(Type))(
  struct(kept : Option(&(i64, p)))
);

impl(
  generic(p : Origin),
  Keep(p),
  put : (fn(self : &mut Self, v : &(i64, p)) -> unit)({
    self.kept = .Some(v);
  }),
  get : (fn(self : &Self) -> i64)(
    match(self.kept, .Some(r) => r.*, .None => i64(-1))
  )
);

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i64).new();
  xs.push(i64(7));
  mut(c) := Keep(xs)(kept : .None);
  c.put(&xs(usize(0)));
  mut(i) := i64(0);
  while(i < i64(4096), {
    xs.push(i);
    i = (i + i64(1));
  });
  println(`${c.get()}`);
});
export(main);
```

`c : Keep(xs)` holds a reference into `xs` after `c.put(&xs(usize(0)))`. The pushes reallocate `xs`'s buffer, and `c.get()` reads the old one.

Expected: E0911 at `xs.push(i)` (`c` borrows `xs(usize(0))` with `&` and is still live), as the field-write control below reports.

## Output

`yo check`, both binaries:

```text
check: 2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.yo — evaluator OK
```

`yo compile <file> --optimize 2 --sanitize address --allocator system -o repro && ./repro`, the seed (the develop-built binary gives the same report at other addresses):

```text
=================================================================
==355769==ERROR: AddressSanitizer: heap-use-after-free on address 0x72d2191e1870 at pc 0x574ed13415b9 bp 0x72a2167fec90 sp 0x72a2167fec88
READ of size 8 at 0x72d2191e1870 thread T1
...
0x72d2191e1870 is located 0 bytes inside of 32-byte region [0x72d2191e1870,0x72d2191e1890)
freed by thread T1 here:
```

## The shapes

| Shape | File | Result |
| --- | --- | --- |
| A method `put(self : &mut Self, v : &(i64, p))` on `Keep(p)` stores `v`; the place is written while `c` is live | the reproducer | **accepted**; use after free |
| A free function `put_free(generic(p : Origin), dst : &mut Keep(p), v : &(i64, p))` stores `v` | `issues/repros/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place-free-fn.yo` | **accepted**; use after free |
| The same store through a trait method with a fixed-origin argument, `impl(generic(p : Origin), Keep(p), Coroutine(&(ArrayList(i64), p))(...))` | VERDICTS-98 probe `p05e` | **accepted**; prints a length the holder should not have been able to see change |
| Control: the store written in `main` as `c.kept = .Some(&xs(usize(0)));` | `issues/repros/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place-control-field-write.yo` | E0911 at `xs.push(i)`, correct |
| Control: the lend made in the constructor, `Keep(xs)(kept : .Some(&xs(usize(0))))` | VERDICTS-98 probe `v_c` | E0911, correct |
| Control: an argument from a place outside the spelled origin | VERDICTS-98 probe `p05d` | E0923, correct |

The control's diagnostic, for the wording the fix should reach:

```text
error[E0911]: Cannot write `xs` here: `c` borrows `xs(usize(0))` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `xs(usize(0))`, the places inside it and the places containing it are not written or moved.
```

## Root cause (first pass)

The callee is sound: its signature ties `v`'s origin to the holder's parameter `p`, and the store type-checks against it. The caller is where the loan is lost. `c`'s flow set is empty at its binding (`kept : .None`), and the call that lends `c` as `&mut` leaves it empty.

[`REFERENCES_AND_ORIGINS`](../plans/backlog/REFERENCES_AND_ORIGINS.md) §7 states the rule under "A local's flow set after a `&mut` lend": the callee may have written anything its parameter type allows, so the caller's flow set becomes **the declared bound at a spelled position** and the solved set at a flow-inferred one. The 2026-11-07 fix built the flow-inferred half. The spelled half is what this reproducer shows missing: after `c.put(...)` or `put_free(&mut c, ...)`, `c : Keep(xs)` must hold `xs` (the whole declared bound), and the pushes are then E0911.

The declared union freezes nothing by itself (the plan's reason: `both.push(&mut x)` would conflict with `both`'s own hold). So the fix belongs at the call that lends the holder `&mut`, not at the binding.

## Test

The test lands with the fix: the reproducer and the free-function form as negative rows (E0911), the field-write form as the control, and probe `p05e` as the trait-method row.
