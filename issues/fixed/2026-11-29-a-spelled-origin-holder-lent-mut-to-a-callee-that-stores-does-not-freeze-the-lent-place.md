# A holder with a spelled origin, lent `&mut` to a callee that stores an argument in it, does not freeze the lent place

**Severity:** S1 — a safe program passes `yo check`, compiles, and reads freed memory (ASan: heap-use-after-free). No `unsafe`, no raw pointer, no `assumed`. The store is a method or a free function whose signature says exactly what it does.

- Filed: 2026-11-29, found while probing the coroutine design ([`plans/backlog/COROUTINES.md`](../../plans/backlog/COROUTINES.md) §7; VERDICTS-98 probes `p05e`, `p05f`, `v_a`). It is a general bug with no coroutine in it, and is fixed whether or not coroutines are adopted. It blocks only the reserved fixed-origin reading of a resume argument (COROUTINES Q4).
- Status: fixed (2026-11-30, branch `v0282/s1-spelled-origin-holder`).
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

[`REFERENCES_AND_ORIGINS`](../../plans/backlog/REFERENCES_AND_ORIGINS.md) §7 states the rule under "A local's flow set after a `&mut` lend": the callee may have written anything its parameter type allows, so the caller's flow set becomes **the declared bound at a spelled position** and the solved set at a flow-inferred one. The 2026-11-07 fix built the flow-inferred half. The spelled half is what this reproducer shows missing: after `c.put(...)` or `put_free(&mut c, ...)`, `c : Keep(xs)` must hold `xs` (the whole declared bound), and the pushes are then E0911.

The declared union freezes nothing by itself (the plan's reason: `both.push(&mut x)` would conflict with `both`'s own hold). So the fix belongs at the call that lends the holder `&mut`, not at the binding.

## Test

G-B rows in `tests/origins/unsound/` (`scripts/origins-unsound.sh`), each accepted by the v0.2.81 seed before the fix:

- `spelled-holder-method-store` (the reproducer), `spelled-holder-free-fn-store` (the free-function form) and
  `spelled-holder-trait-method-store` (probe `p05e`'s shape, a `Sink(&(i64, p))` impl on `Keep(p)`): E0911 at the
  write of `xs`.
- Their positive twins `spelled-holder-method-store-pos`, `spelled-holder-free-fn-store-pos` (the write after `c`'s
  last use), and two over-rejection guards: `spelled-holder-union-other-root-pos` (a holder spelled over `(xs, ys)`
  that stores a reference into `ys` leaves `xs` writable) and `spelled-holder-no-store-pos` (a `&mut self` method
  with no origin-carrying argument freezes nothing).

The field-write control stays rejected by the code that already rejected it.

## Fix

`lend_through` step 3 (`src/evaluator/calls/function.yo`), the write-back of §7 "A local's flow set after a `&mut`
lend", now runs for a holder whose pointee's origin parameters the argument spells. Before, it ran only when some
origin parameter (or type variable) was left unfixed by step 1, which is the flow-inferred case; a spelled holder
had every parameter fixed, so the write-back was skipped. The same applies to a `&mut` nested in a by-value
parameter (the `n_unfixed` arm).

The joined set is the solved one (what the call's other arguments over the same origin parameters carry), not the
holder's whole declared bound. The plan's text said "the declared bound at a spelled position"; the census chose the
solved set because:

- It is sound by parametricity: the callee is generic over `p`, so the only `p`-origin values it can store are the
  ones its arguments carry, and step 2 has already checked those against the declared bound (E0923, probe `p05d`).
- The declared bound freezes the whole place on every `&mut` lend, including a lend to a method that stores nothing
  (`c.reset()`) or a store into another member of a union. Both are accepted now (the two `-pos` guards).
- The diagnostic names the place actually borrowed: `c` borrows `xs(usize(0))`, the field-write control's wording.

The write-back GENs and never KILLs. The fix's census found that the flow half's KILL (the chain end of a `&mut`
lend replaced the holder's earlier joins) is unsound when the callee stores conditionally or into one of several
fields. It is filed and fixed with this one:
`issues/fixed/2026-11-30-a-mut-lend-write-back-drops-what-the-holder-held-before-the-call.md`.
`plans/backlog/REFERENCES_AND_ORIGINS.md` §7 states the rule as built.

Not in this fix: a holder whose loans came from a join (an `=` store, a field write, this write-back), passed by
`&` to a callee that copies its contents into another holder, does not pass those loans on. That is
`issues/fixed/2026-11-30-a-borrow-of-a-holder-does-not-carry-the-loans-it-joined-after-its-binding.md`, fixed separately.
