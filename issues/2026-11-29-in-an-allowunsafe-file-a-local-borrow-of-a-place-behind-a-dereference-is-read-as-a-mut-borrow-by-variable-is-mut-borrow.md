# In an `AllowUnsafe` file, a local `&` borrow of a place behind a dereference is read as a `&mut` borrow: writes through a shared reference are accepted

**Severity:** S2, not S1 — a wrong verdict in a file that carries `pragma(Pragma.AllowUnsafe)`: a plain local `&` borrow of a `&T` parameter's referent (`r := &xs.*`) is lent `&mut`, so the loop over it takes the mutable cursor and rewrites the caller's elements, and `&mut r.*` compiles, through which a growing write frees the buffer the caller still reads. It is not S1 because S1 is a hole in safe code, code that never asked to be unsafe: this one needs the author to mark the file unsafe-capable first, and every safe file gets E0908 for each shape. It is still a wrong verdict, because the code is outside any `unsafe(...)` block and so owes the safe rules.

- Filed: 2026-11-29 by the `fix-capture-ref` lane, while confirming `issues/fixed/2026-11-29-a-capture-list-closure-copies-the-referent-of-a-shared-reference-it-captures-by-value.md`, whose root cause is the same default in the same predicate. That fix covers the capture-list entry; this shape is an ordinary local borrow and is not fixed there.
- Reproduces on the v0.2.80 seed and on the tree binary of that branch's `a5cfb2e9b`, both with a tree's std through `--std-path`.
- No duplicate. The nearest records are the fixed capture-list issue and `issues/fixed/2026-11-08-a-shared-capture-is-typed-as-a-mut-reference-inside-the-closure-body.md`: both are about capture-list bindings.

## Reproducer

`tmp/fixme.yo`. The `pragma` is load-bearing: without it the same function is E0908, because the borrow then registers a loan.

```yo
pragma(Pragma.AllowUnsafe);
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

writes :: (fn(xs : &ArrayList(i32)) -> unit)({
  r := &xs.*;
  for(r, x => {
    x.* = i32(99);
  });
});

main :: (fn() -> unit)({
  xs := ArrayList(i32).from([1, 5, 2]);
  writes(&xs);
  for(&xs, v => println(`${v.*} `));
});
export(main);
```

```bash
yo compile tmp/fixme.yo --std-path ./std -o /tmp/fixme && /tmp/fixme
```

## Output

On the v0.2.80 seed and on the tree binary of `a5cfb2e9b` alike, with `--optimize 2`:

```text
99
99
99
```

The caller's list, lent as `&`, is rewritten. Expected: E0908, `Cannot assign to `x`: `x` is a `&` borrow, which is read-only.`, which is what the same lines get once the `pragma` is deleted.

Two more shapes in the same file, each compiled and run on both binaries:

| with `xs : &ArrayList(i32)`, `o : &Option(i32)` | runs |
| --- | --- |
| `r := &xs.*;` then `(m : &mut ArrayList(i32)) = &mut r.*; m.push(i32(7));` | `len seen by main: 3`, then `1`, `5`, `2`: the push went through a `&mut` derived from a shared reference, into the callee's copy of the header (the fixed issue's `header-copy`; its `use-after-free`, a list with no spare capacity, was not run here) |
| `r := &o.*;` then `match(&mut r.*, .Some(k) => { k.* = i32(9); }, .None => ())` | `Some(1)`: a `&mut` derived from a shared reference, written through |

The audit channel names the binding. `YO_AUDIT_VARIABLE_TY=1 yo check tmp/fixme.yo --std-path ./std` passes and prints, on both binaries:

```text
[variable-ty] mode mismatch: tmp/fixme.yo:8:7 r stored &ArrayList(i32)
```

A read-only variant prints its line too: `bytes := &s.*; bytes.len()` with `s : &String`, in an `AllowUnsafe` file, gives `[variable-ty] mode mismatch: tmp/fixme.yo:7:3 bytes stored &String` on both binaries, and nothing once the `pragma` is deleted. Over std, the tree binary's `check ./std --std-path ./std` with the channel passes 177/177 and prints 67 such lines at 53 positions in 13 files, all for `y := &r.*;` bindings (for example `std/fmt/index.yo:49:20 str_bytes stored &String`); 40 such bindings are in std.

## Root cause

`bytes := &s.*;` borrows a place that goes through a dereference. In an unsafe-capable file (`is_implicitly_unsafe_capable_file`, `src/evaluator/memory-safety.yo`: `pragma(Pragma.AllowUnsafe)` at the top, or compiler-synthesized `auto-generated://` code) the binding site registers no loan for it: `src/evaluator/exprs/initialization-assignment.yo` sets `place_has_deref` for a `*` hop only when `rhs_is_privileged`, and `lb_place` is then `.None`. The binding keeps its mode in its slot type (`variable_set_reference_mut(&bound, is_mut)`: `&String`). `variable_is_mut_borrow` (`src/evaluator/utils.yo`) reads a local borrow's mode from the loan record; with none it finds a capture-list entry's mode (a borrow entry's outer-place record, or, since the capture-list fix, a copied reference's slot) and otherwise answers its default, `true`. So for this binding it says `&mut` where the slot says `&`. Outside such a file the borrow registers a loan and the predicate reads it, which is why only std and `AllowUnsafe` files print the lines.

The readers that decide a write reach that answer here: the receiver mode that picks the loop's cursor for an identifier bound as a reference (`_receiver_reference_mode`, `src/evaluator/calls/function.yo`), and `match`'s modes. The explicit `&mut` path skips a loan-less binding: `local_borrow_require_writable` runs only for a place that has a loan, and audit A47's `reject_write_through_shared_capture` only for a capture-list entry that has an outer-place record or, since the capture-list fix, a copied reference.

## Fix direction

Both readers of audit A47 should take a loan-less reference binding's mode from its slot whenever the slot holds a reference, and keep the default `true` only for a binding whose slot is not a reference: `variable_is_mut_borrow`'s last arm, and `reject_write_through_shared_capture`, which should then take such a binding with a shared slot as a `&` borrow. The capture-list marker of the fixed issue becomes redundant.

## Test

With the fix: the three shapes above give E0908 with the `pragma` as they do without it; the reproducer prints no `[variable-ty]` line, and `YO_AUDIT_VARIABLE_TY=1 yo check ./std --std-path ./std` prints none; `check ./std` and `check ./src` stay green, which is also how the fix would surface any of std's 40 such bindings that writes through a shared one; a `tests/internal` case asserts that `variable_is_mut_borrow` is false for such a binding.
