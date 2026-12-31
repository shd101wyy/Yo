# The loan pass has no verdict on three forms that the tree checker judges

**Severity:** S2

**Status:** fixed in v0.2.98.

No release accepts a wrong program for it: both checkers must accept, and a body without a verdict keeps the tree checker's answer. They
were found in the language tests while listing what only the tree checker still decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5).

1. `type_of(v)` with `v : Impl(Num)` in a result, `fn(v : Impl(Num)) -> Option(type_of(v))`. The definition's result names an `Impl(Num)`
   whose hidden type nobody says, and `relate` had no pair of positions for it. What it holds may now be anywhere in the caller's type.
2. A function with a compile-time parameter that is held by a field, `c.f(i32, i32(5))` with `c : Holds` and `f` a field of it. The
   lowering took `c` for the first argument and found no type for `T` (`_written_type`).
3. `cond(false => c, true => b)` with `b : &&i32` where a `&i32` is wanted. The value is what `b` refers to, and the lowering stored `b`.

Tests: `tests/origins/unsound/type-of-an-impl-parameter.yo` and its `-pos` twin, `tests/type-soundness.test.yo`,
`tests/reference-to-a-reference.test.yo`.
