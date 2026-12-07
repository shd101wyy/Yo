# VERDICTS-80 — `Dyn(Future(T, E))` is not a type: E0614 at type formation, a v0.2.80 rider; no `Dyn` vtable for `Future`, now or later (Fable 5.2, 2026-11-25)

Status: the verdict as delivered. Fact base: `origin/develop` `13af89b04` (read through `git show`; the main checkout's working tree is older, at `34359627e`). Probes ran on the develop binary of `Yo-wt/v0280-p12-base` (`78a71eae1`, tree std: `13af89b04` minus #2072 and two unrelated commits) and, for three of them, on the v0.2.79 seed. Sources and logs: `v80-probes/`. Nothing in a repository was edited.

## Decision

1. **Reject.** `Dyn(...)` that lists a `Future(...)` is an error where the type is formed, in every position. Confidence 0.9.
2. **Code: E0614, reused.** It already covers "a `Dyn` over this trait cannot be made" (the by-value `self` rule, decision 49). No new code. Confidence 0.85.
3. **Release: v0.2.80, as a rider.** If it is late it is the first PR of v0.2.81, unchanged.
4. **No vtable.** Declined, not deferred: a future already is a trait object, and a `Dyn` pair would be a second one for the same object.
5. **Something else, separately:** the erased cold future already has a spelling, `Impl(Future(T, E))` at a slot, and it is half built. That is a question file, not part of this PR (last section).

## Measured

| Program | Result |
| --- | --- |
| the issue's reproducer (`a1`) | `check` OK; 22 clang errors, tree binary and seed |
| the type alone, no `dyn(...)`: a `&Dyn(Future(i32, Io))` parameter, a `Box(Dyn(Future(i32, Io)))` field, a list element type (`b1`–`b3`) | `check` OK, compiles, runs: nothing rejects the type itself |
| two different tasks in `ArrayList(JoinHandle(i32))`, then `join_all` (`c1`) | runs under ASan: `1`, `42` |
| two different **cold** futures (a sync future and a state machine) in `ArrayList(Job)`, `Job :: struct(fut : Impl(Future(i32, Io)))`, awaited later (`e1`) | runs under ASan: `42`, `1` |
| a local `Impl(Future(i32, Io))` reassigned to another future (`g1`) | E0902, whose text ends "Consider using Dyn(...) for dynamic dispatch": the compiler sends the user to this S2 |
| `cond` arms with two different futures at one `Impl(Future(i32, Io))` result (`f1`) | `check` OK, clang error (the open `issues/fixed/cond-arms-with-different-impl-future-types-mix-c-pointer-types.md`) |
| `ArrayList(Impl(Future(i32, Io)))`, `push` (`d1`) | E0610 raised inside `std/collections/array-list.yo` (`typed_ptr.add`) |

## Why a future needs no `Dyn`

- **A future is already one pointer to an object that carries its own table.** `__YO_FUTURE_PREFIX` holds `vt`, and `__yo_future_vtable_t` holds `resume`, `set_effect`, `cancel_pending` and the bundle slot. The runtime, `JoinHandle` and the executor ABI of `IO_INTERFACE_AND_STD_RUNTIME.md` §3 read only that prefix. A `Dyn` is `{data, vtable}`: a second table for an object that has one, and a new future representation that every lowering of `await`, `spawn`, `state` and abort would have to unwrap. IO-1b's `io.vtable.spawn(io.ctx, f)` takes the prefix pointer either way.
- **The erased form exists and is tested.** A struct field of type `Impl(Future(T, E))` is the type-erased future interface (`_future_field_upcast`, decided 2026-09-29, `tests/async-await.test.yo` "an Impl(Future) struct field is stored, reassigned and awaited"). `e1` is a heterogeneous list built on it.
- **A `Dyn` cannot be awaited.** `io.await` and `io.spawn` take the future by value and consume it. A `Dyn` is unsized and lives behind the pointer that owns it. `&Dyn(Future)` has no operation at all, and `Box(Dyn(Future))` would box an object that is already on the heap and reference counted. This is the reason decision 49 gives for a by-value `self` method, which is why the code is the same.
- **The uses the brief lists are served.** A list of different tasks is `ArrayList(JoinHandle(T))` (`io.spawn` erases the future's type and its bundle). `join_all`, `race` and `any` take those handles. `select(a, b, io)` and `timeout` are generic over their two futures. Futures with different `T` need one `T` (an enum) under any design.
- **One spelling.** With a vtable there would be three erased futures: the `Impl(Future)` slot, the `JoinHandle` and the `Dyn`.

## The rule

*"`Future` cannot be listed in a `Dyn`. A future is one pointer to its state machine, and awaiting or spawning it consumes it. One future is typed `Impl(Future(T, E))`. Several different running tasks are kept as `JoinHandle(T)`."*

## Diagnostic

At the `Future(...)` argument of the `Dyn(...)`:

```text
error[E0614]: `Dyn(Future(i32, Io))` cannot be made: `Future` has no vtable slot. A future is awaited or spawned by value (`io.await(f, e)`, `io.spawn(f, e)`), which consumes it, and a `Dyn` is unsized and lives behind the pointer that owns it. A future is already one pointer to its state machine.
help: type one future as `Impl(Future(i32, Io))`: a parameter, a result or a struct field
help: to keep several different tasks in one collection, spawn each and keep its handle: `ArrayList(JoinHandle(i32))` (`io.spawn(f, io)`; `join_all` and `race` in `std/async` take the list)
```

The two helps print the written `T` and bundle (`Impl(Future(i32))` for a bundle-less one). `yo explain E0614` gains one paragraph with the rule above, in both languages. No `yo fix` repair: the two helps are different programs.

## The v0.2.80 PR

- **Checker:** in `evaluate_dyn_type` (`src/evaluator/types/dyn.yo`), after the `is_trait_type` check, a `.FutureTraitT` argument throws the message with `E_DYN_UNCALLABLE`. A negated `!(Future(...))` is rejected the same way. If a `Dyn` can be built without passing there (a `Trait` binder substituted with a `Future`), the same check goes where the `DynT` is created; the test below decides.
- **Deleted, because unreachable after it:** the `DynT` arm of `_future_trait_of` in `src/types/compatibility.yo` and the `future_view_error` block in `_require_dyn_traits_implemented` (`src/evaluator/values/dyn.yo`), both added by #2072.
- **The hint:** the E0902 of `g1` and the three sibling texts ("Consider using Dyn(...)", `assignment.yo`, `begin.yo`, `utils.yo` twice) do not name `Dyn` when the `Impl` is a future. They name the `JoinHandle`.
- **Docs, both languages:** `TRAIT_OBJECTS.md` (the "which one to reach for" table gets the future row, and the object-safety section the rule), `ASYNC_AWAIT.md`, the pack. Current-language wording only.
- **Issue:** the S2 moves to `issues/fixed/`.

Tests (`tests/dyn.test.yo` for the rule, `tests/async/effect-bundle.test.yo` for the flipped row):

- `comptime_expect_error(..., "cannot be made")` for: the reproducer; a `&Dyn(Future(i32, Io))` parameter; a `Box(Dyn(Future(i32, Io)))` struct field; an `ArrayList(Box(Dyn(Future(i32, Io))))`; `Dyn(Future(i32))`; `Dyn(Future(i32, Io), Send)`; a generic alias `(fn(comptime(Tr) : Trait) -> comptime(Type))(Box(Dyn(Tr)))` applied to `Future(i32, Io)`.
- #2072's "A `Dyn(Future(T))` slot" row keeps its place and expects this message instead of "Name the bundle".
- Positives, as tests that run: `c1` (two different tasks, `join_all`) and `e1` (two different cold futures behind one field type). The help text names both, so both are pinned.
- One cli-case for the rendered diagnostic with its two helps, and the `explain` golden for E0614.
- Tier 1 adds `scripts/cli-diff-test.sh` and `scripts/check-embedded-yo.sh` (the accepted set changes).

## Not in this PR

- **A question file** (`issues/questions/`): "an `Impl(Future(T, E))` slot is the erased future: finish it or retract it". Today a field accepts any future of `(T, E)` and reassigns; a local is E0902; `cond` arms pass `check` and fail in C; a list element fails inside std. My lean is to finish it for every slot whose written type is `Impl(Future(T, E))`, after VBD: the lowering exists, and it closes the `cond`-arms S2 and `issues/fixed/2026-10-25-a-list-of-async-function-values-does-not-compile.md` with one rule. Confidence 0.6; it deserves its own consultation.
- **Two bugs found by the probes, to file** (both also on the v0.2.79 seed; no issue mentions a `Dyn(Fn(...) -> Impl(Future(...)))`):
  - `j2`: a closure returning a future, behind `Box(Dyn(Fn(io : Io) -> Impl(Future(i32, Io))))`, called and awaited: `check` OK, compiles, **SEGV at address 8** under ASan. S1.
  - `j3`: a named async `fn` at the same `Box(Dyn(Fn(...)))`: `check` OK, clang "incompatible pointer types returning `..._sync_fut_t *`". S2.
- `d1`'s E0610 names std's internals for a user's element type. It belongs to the question above.

## Adoption (2026-11-25 07:45, coordinator)
ADOPTED in full: reject Dyn(Future(...)) at type formation with E0614 as a v0.2.80 rider (first PR of v0.2.81 if late), no vtable (declined).
Lane dyn-future-reject implements it; j2 (S1) and j3 (S2) are filed by that lane, and the Impl(Future) erased-slot question goes to issues/questions/.
