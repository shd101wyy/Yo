# An `ArrayList` index check is a panic inside std. Which step proves it, and which removes it?

**Kind:** design question, **decided 2026-12-24** by the design adviser (option 1; the maintainer may overturn it): see "The ruling" at the end. Filed 2026-12-24, from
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
   ([the open S2](../retired/2026-12-22-a-members-own-requires-is-not-compared-with-a-trait-that-states-none.md)). So `Index`
   would state it through an observer, for example `requires(self.has_index(idx))`, which each implementation
   defines. That changes a prelude trait and the messages in some CLI goldens.
2. Lower the index of a known std type to a `check(Bounds)` in the caller, as for a fixed array. No std change, and a
   special case in the compiler for each type.
3. Leave it, and correct VERDICTS-136's sentence.

## Recommendation

Option 1, decided before KR's count is published, because the most common check in ordinary code is missing from that
count until then. It touches a prelude trait, so whether it fits the surface freeze is part of the decision. Until it
is taken, correct the sentence as in option 3.

## The ruling (2026-12-24)

**Option 1. `Index` and `IndexMut` state the bound as a `requires` through an observer member with a default, and
std's panics for an index out of bounds become that clause.** Registry row `PROOF_KERNEL.K-D14`.

### The declarations

```yo ignore
Index :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    Output : ?Sized,
    /// Whether `idx` names an element. The default says the contract states no bound.
    (has_index : (fn(self : &Self, idx : &Idx) -> bool)) ?= ((self, idx) -> true),
    index : (fn(self : &Self, idx : Idx, requires(self.has_index(&idx), "index out of bounds")) -> &Self.Output)
  )
);
IndexMut :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    Output : Type,
    index_mut : (
      fn(self : &mut Self, idx : Idx, requires(self.has_index(&idx), "index out of bounds")) -> &mut Self.Output
    ),
    where(Self <: Index(Idx))
  )
);
```

A std container defines the observer, restates the clause with its own text, and loses the `if`:

```yo ignore
has_index : (fn(self : &Self, idx : &usize) -> bool)(idx.* < self._length),
index : (
  fn(self : &Self, idx : usize, requires(self.has_index(&idx), "ArrayList: index out of bounds")) -> &Self.Output
)(…)
```

### What was run

A copy of the two traits under other names, on a tree compiler of the v0.2.94 line (`v0294/coalescing`), checked,
compiled and run: the default member; the trait's `requires` with its message, inherited by an impl that writes
none; an impl that restates the clause with its own text (one check, with that text:
`requires failed: self.has_index(&(idx)): Three: index out of bounds`); `IndexMut`'s bound; an impl that keeps the
default; and a generic function with `requires(c.has_index(&i))`. Nothing in std was changed or built.

### The points checked against the tree

- **A default of `true` for a user's own impl.** Its clause is `requires(true)`: every program that compiles today
  compiles and behaves as before, and what its `index` does with a bad index is still its own panic, which no step
  reports as a check. The default is not a courtesy for old code: it is the honest value where the test costs what
  the access costs.
- **`HashMap` and `BTreeMap` by key, `JsonValue` by key.** They keep the default. "The key is present" is a whole
  lookup, so as a `requires` it would run the lookup twice in every build where it is not proved, and a linear pass
  will rarely prove it. Their panic stays control flow, and the coverage page says so.
- **The message.** `requires(cond, msg)` takes a `str`, an impl inherits the trait's text, and an impl that restates
  the same condition may give its own, which the probe showed. So today's texts stay, behind the prefix
  `requires failed: self.has_index(&(idx)): `. The location printed is the clause's, in std. A caller's location
  needs a parameter on `index` and is not decided here.
- **The prelude and generic callers.** `c(i)` in a generic body calls `index` through the bound and owes the
  trait's clause; per instance the callee is resolved, so the proof at an instance uses that impl's `has_index`. A
  generic function can now pass the duty on: `requires(c.has_index(&i))`. `IndexMut` gains `where(Self <:
  Index(Idx))`; every std type with `IndexMut` has `Index` (`String` has `Index` alone).
- **Variance.** The impl's clause is the trait's own condition, so nothing is strengthened, and the design is what
  lets [the open S2](../retired/2026-12-22-a-members-own-requires-is-not-compared-with-a-trait-that-states-none.md) be fixed
  as "a member may not state a `requires` its trait does not" without breaking std.
- **Run-time cost.** The comparison moves from the body to the entry; the observer is one more call until the C
  compiler inlines it. *Not measured.* At KE2 a proved call skips it, which is the point.
- **A blocker.** A type that implements `Index` at two index types (`JsonValue`) does not compile with this clause
  today: `self.has_index(&idx)` is resolved at the other instance (E0601), and the explicit form emits C that does
  not compile. Filed as
  [the first](2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md)
  and
  [the second](2026-12-24-an-explicit-dispatch-call-in-an-inherited-trait-clause-emits-c-that-does-not-compile.md).
  The first is fixed before the trait changes.

### Why not read an `if` and a panic as a check

The other route asked about: KY treats a guard whose arm panics as an obligation, with no change to std. Rejected as
the way to cover indexing, for four reasons.

1. The guard is in the callee, over its parameters, and is not provable there. To prove it at a call the caller
   must read the callee's body, or the compiler must infer a precondition from the body's shape. A contracted
   callee's body is never read by its caller's proof, and an inferred precondition changes when the body is
   refactored.
2. Erasing it needs an unchecked entry all the same (KE2), cut at a place found by pattern and not by a clause.
3. The contract would still not be written where a model reads it, which is what D11a asks of every function.
4. It is not needed for `unwrap` and `expect`: they state `requires(self.is_some())` and `requires(self.is_ok())`
   already, so KE2 covers them. PROOF_KERNEL §11.5 said otherwise and is corrected.

What is kept of it, for later and with no surface: the report may name a panic arm inside a body that the facts of
that body prove unreachable.

### Before the freeze, and after

| When | What |
| --- | --- |
| Before the v0.2.94 freeze | The fix of the first blocker; the two declarations above in `std/prelude.yo`, with nothing else changed (every impl inherits `requires(true)` and keeps its `if`); the manual's and the pack's lines for the two traits, in both languages |
| If the fix misses the cut | The declarations land in the first v0.2.9x release where std compiles with them. It is admitted by the same reasoning as K-D13: a defaulted member and a clause that is `true` by default reject no program and change no behaviour |
| After the freeze (bodies and texts, no surface) | `has_index` and the restated clause on `[T]`, `ArrayList`, `Deque`, `String` and `JsonValue` by position, and on `Array(T, N)` for generic callers; their `if` and `assert` deleted; `String.byte_at` with its own one-line `requires`; the CLI goldens re-recorded; the coverage page's rows BND-2 and BND-3 |
| Not decided here | A caller's location in the report; whether `IndexUnchecked` and `IndexUncheckedMut` go when KE2's unchecked entry exists |
