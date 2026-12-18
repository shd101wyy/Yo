# How do generic proofs get `==` back?

**Kind:** design question. Filed 2026-12-18 with DEFAULT_ON_VERIFICATION.D18's amendment.

## The question

Under D18 a value of a type parameter is passed through and never compared: `==` and `!=` on a sort that holds one are outside the subset, because an instance's `Eq` need be neither reflexive (`f64`, `issues/fixed/2026-12-18-a-generic-a-eq-a-is-proved-and-is-false-at-f64-nan.md`) nor a function of its operands alone (an `Eq` that reads through a shared `Rc(RefCell(...))`). A generic function whose contract compares `T` values, such as the manual's `pick` (`ensures((result == a) || (result == b))`), is now checked at run time in its own task, and its callers prove through its contract only at concrete types. What bound, if any, should let a generic body prove through `==` again?

## Options

1. **None.** Generic equality stays outside the subset. Simple and sound; generic containers that state membership (`contains`, `index_of`) prove only at concrete call sites.
2. **A law on `Eq`** (reflexive, symmetric, transitive) checked at each `impl`. It closes the NaN case only by rejecting `f64`'s `impl`, and it does not close the shared-cell case: a lawful `Eq` can still read a cell.
3. **A state-indexed predicate** `eq_T(state, a, b)`, advanced at each call. It is exact only if each evaluation of `==` advances the state too (an `Eq` may write through `&Self`), so it proves nothing option 1 does not. Fable rejected it in the D18 amendment.
4. **A bound whose impls only `derive(Eq)` writes.** A derived `Eq` compares fields structurally. With no float field, no cell and no hand-written `Eq` anywhere in the type, `==` is term equality, so the walk may encode it as SMT `=`.

## Recommendation

Option 4: a marker bound (for example `StructuralEq`) that the compiler implements for a type exactly when every `Eq` in it comes from `derive(Eq)` over integers, `bool`, strings, lists, value enums and other such types, and never for a float, a cell, an `Rc`/`Arc` or a hand-written `impl`. A user cannot write the `impl`. Under `where(T <: StructuralEq)` the walk encodes `==` on `T` as `=`, and `pick` proves again. Decide it when the first generic function in `std/` or an example repository needs a proved `==`. S6c's sweep counts how many there are.
