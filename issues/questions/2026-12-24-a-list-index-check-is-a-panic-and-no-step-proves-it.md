# An `ArrayList` index check is a panic inside std. Which step proves it, and which removes it?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-24, from
`plans/reference/VERIFICATION_COVERAGE.md` (rows BND-2 and BND-3).

Touches: PROOF_KERNEL.K-D10

## What the plan says

VERDICTS-136, Q3, of step KE2: "This is where an index into an `ArrayList` loses its check, because that check is the
`requires` of a std method and not a guard in the caller."

## What the tree has

`ArrayList`'s `index` (`std/collections/array-list.yo`, the `Index(usize)` impl) has no `requires`. It holds

```yo ignore
if(idx >= self._length, {
  __yo_panic("ArrayList: index out of bounds");
});
```

`index_mut`, `String.byte_at` and the index of a slice in the prelude are written the same way.

In the builds' prover (step KY) an obligation is one `check` statement, and a panic is control flow: PROOF_KERNEL
§11.5 lists "An `unwrap`, an `expect`, a `panic`" as "not a check", with "proving one unreachable is an optimization
for later". So as the tree stands an index into a list or a string has no obligation at KR, and nothing removes its
check at KE or KE2. Only an index into an `Array(T, N)` is a `check` of kind `Bounds`. The Z3 path in CI is
different: its walk makes an `index-in-bounds` obligation for a list too.

## Options

1. **State the check as a `requires`**, with the present text as its message, and delete the `if`. The caller then
   owes it, KR reports it and KE2 skips it. For `String.byte_at`, an inherent method, that is one line. For `index`
   and `index_mut` the clause belongs to the trait: an implementation may not ask for more than `Index` states
   ([the open S2](../2026-12-22-a-members-own-requires-is-not-compared-with-a-trait-that-states-none.md)). So `Index`
   would state it through an observer, for example `requires(self.has_index(idx))`, which each implementation
   defines. That changes a prelude trait and the messages in some CLI goldens.
2. Lower the index of a known std type to a `check(Bounds)` in the caller, as for a fixed array. No std change, and a
   special case in the compiler for each type.
3. Leave it, and correct VERDICTS-136's sentence.

## Recommendation

Option 1, decided before KR's count is published, because the most common check in ordinary code is missing from that
count until then. It touches a prelude trait, so whether it fits the surface freeze is part of the decision. Until it
is taken, correct the sentence as in option 3.
