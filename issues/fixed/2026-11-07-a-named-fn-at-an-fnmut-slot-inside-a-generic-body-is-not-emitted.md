# A named fn at an `Impl(Fn)`/`Impl(FnMut)` slot inside a generic body is referenced but not emitted

**Severity:** S1 (fixed: one facet 2026-12-01, the generic-fn facet 2026-12-02 by rejection, see the resolution at the end) — legal code fails to build with C `undeclared identifier` errors (the call to the slot's specialization is emitted, its definition is not); no wrong code, but the shape is unwritable until fixed.

Filed 2026-11-07 by the G1 lane (`vbd/g1-fnmut-slots`): rewriting `std/async/channel.yo`'s state reads as named functions at `RefCell.with`'s `&mut Impl(FnMut)` slot made `tests/async/channel.test.yo` and `tests/async/combinators.test.yo` fail to compile on a develop-based tree binary (the v0.2.75 seed emits them fine; a develop-tip binary reproduces — the impl-method facet is a develop regression, the free-generic-fn facet is older).

## The verbatim error

```
./tests/async/.yo_selftest_batch_1286557_1_0.bin.c:15551:52: error: call to undeclared function '__yo_fs_10533534717290903079'
 15551 |   size_t ... = __yo_fs_10533534717290903079(...->_u42_, (&(yo_id_6867924218380027344000000)));
        |                                                    ^
./tests/async/.yo_selftest_batch_1286557_1_0.bin.c:15551:132: error: use of undeclared identifier 'yo_id_6867924218380027344000000'
```

The named helper's specialization (`yo_id_6867…`) and the slot's specialization over it (`__yo_fs_1053…`) are both referenced and neither is declared: exactly one use of the symbol exists in the emitted C.

## The minimal reproducer (16 lines; fails on v0.2.75 AND develop-tip)

```yo
{ RefCell } :: import("std/sync/refcell");
{ ArrayList } :: import("std/collections/array_list");
{ println } :: import("std/fmt");
_P21Box :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(_st : Rc(RefCell(ArrayList(T))))
);
_p21_len :: (fn(generic(T : Type), xs : &ArrayList(T)) -> usize)(xs.len());
_p21_len_of :: (fn(generic(T : Type), self : &_P21Box(T)) -> usize)(
  self._st.with(_p21_len)
);
main :: (fn() -> unit)({
  b := _P21Box(i32)(_st : Rc.new(RefCell(ArrayList(i32)).new(ArrayList(i32).new())));
  println(`${_p21_len_of(&b)}`);
});
export(main);
```

Call `_p21_len_of` from a NON-generic fn instead (or pass a closure literal instead of the named fn) and it compiles, links and runs. The same shape inside an `impl` method (`Channel(T).len`'s `self._st.with(_ch_buf_len)`) compiles on the v0.2.75 seed but not on develop-tip (battery 2026-11-06-era), i.e. the impl-method path regressed on develop while the free-generic-fn path was already broken on the seed.

## Root cause (locus, not yet fixed)

The slot's specialization and the named fn's specialization are created when the GENERIC body is specialized, but only closure LITERALS at such slots get their implementation registered for emission (the `register_impl_closure_call_mappings` pre-pass / the closure collection); a module-level named fn value referenced only from a specialized generic body never enters the emit set. Verified NOT the G1 ref-spill fix: the develop-tip binary without any G1 codegen change reproduces both facets.

A related pre-existing facet, same family: FORWARDING a named fn through an `f : &mut Impl(FnMut(...))` parameter and calling the slot through it emits `&(fn)` where the specialization's function-pointer parameter is expected (`void**`→`T(*)(…)`, fails on seed and develop alike — 12-line repro in the G1 worktree's `tmp/p20.yo`).

## The G1 workaround (seed window, deletable)

`std/async/channel.yo`'s ten state reads spell a capture-carrying literal (`ch._st.with({ h : &ch._st }(s) => …)`) instead: a non-empty capture env takes the addressable-temp branch (no ref-spill under a pre-fix seed) and closure literals inside generic/impl bodies ARE emitted on every binary. Inline the plain literals back once this issue and
`issues/fixed/2026-11-06-a-closure-literal-at-a-generic-fnmut-ref-slot-spills-void.md`
are fixed (tracked together in `plans/backlog/SEED_VERSION_AUTOMATION.md`).

## The test that fails before and passes after

`tests/async/channel.test.yo` and `tests/async/combinators.test.yo` (22 + 73 tests) fail to build with the errors above when channel.yo's reads spell the named fn; they pass with the capture-carrying literals. A dedicated regression test should land WITH the emission fix: the `_p21_len_of` shape above as `tests/codegen-bootstrap/named-fn-at-impl-slot-in-generic-body.yo` (golden-recorded), plus the forwarded-param shape.

## Status 2026-12-01 (lane v83-cg3): one facet fixed, the generic-fn facet open

Re-derived on develop `99011e747`. (`self._st.with(…)` is now spelled `self._st.*.with(…)`: `.` no longer reads
through an `Rc`.) The issue is two bugs.

**Fixed: a NON-generic named fn at a `&mut Impl(FnMut(...))` slot.** The slot's specialization takes the fn's own
type, and `generate_function_prototype` spells a function-typed parameter as the function pointer whatever its
mode, while `fn_abi_param_is_ptr` still flagged the `&mut` slot as a pointer, so the call site passed
`(void**)(&fn)` (the "forwarded" facet above; it fails directly too, not only when forwarded). `fn_abi_param_is_ptr`
(`src/types/utils.yo`) now leaves a slot whose pointee is a function type by value, matching the prototype.
`tests/fn-mut.test.yo`, "FnMut: a named fn at a `&mut Impl(FnMut)` slot, direct and forwarded", fails to build on
the pre-fix compiler and passes.

**Open: a GENERIC named fn (a fn item with `generic(T)`) at any `Impl(Fn…)` slot.** This is the reproducer above,
and it has nothing to do with the caller being generic: a non-generic caller fails the same way, and so does a
by-value `Impl(Fn(...))` slot:

```yo
{ println } :: import("std/fmt");
_len :: (fn(generic(T : Type), xs : &T) -> usize)(usize(7));
apply2 :: (fn(generic(R : Type), x : &i32, body : Impl(Fn(v : &i32) -> R)) -> R)(body(x));
main :: (fn() -> unit)({
  x := i32(3);
  println(`${apply2(&x, _len)}`);
});
export(main);
```

`yo check` accepts it; `yo compile` fails with E1301 (main's body is a "Failed to transpile" stub), and in the
`RefCell.with` shape the slot's specialization and `_len`'s are referenced but never emitted. The cause is in the
evaluator: the argument stays the GENERIC `FuncVal`, so the callee is specialized with
`rtparam1_fn_generic_T__xs____T_____usize` (the uninstantiated fn type) and nothing instantiates `_len` at
`T := i32`. Yo has no instantiation of a generic fn item from an expected `Fn` signature anywhere: binding it to a
typed local, `(f : Impl(Fn(v : &i32) -> usize)) = _len;`, is E0601 ("Expected: Impl(Fn(&i32) -> usize), Given:
fn(generic(T) xs : &T) -> usize"). Only the argument route lets it through unchecked.

Two repairs, a language decision:

1. **Instantiate** (Rust: `apply2(&x, len)` infers `len::<i32>` from the `Fn(&i32)` bound): at an `Fn`-trait slot
   or a `Fn`-typed binding, solve the fn item's binders from the slot's parameter types and mint that
   specialization, then pass it as the non-generic fn it now is. New evaluator work in argument binding
   (`check_argument_for_parameter`, the FuncVal arm of `evaluate_function_call`) plus the local-binding route,
   sized at a lane of its own.
2. **Reject** at the argument with the local binding's E0601 and a help line naming the explicit wrapper
   (`x => _len(x)`), which already compiles.

Recommendation: 2 now (it closes the S1: check stops accepting what codegen cannot emit, and it makes the argument
and the binding agree), 1 as a planned feature. The `std/async/channel.yo` workaround (capture-carrying literals)
stays until 1 lands.


## Resolution 2026-12-02 (lane v83-cg3r): repair 2, as a wider rule

Fable's ruling (`cg3` ruling 1): a `generic(...)` fn item is a compile-time value and only a call instantiates
it. The hole was wider than the argument: `h := _len; h(&x)` (undeclared `yo_id_…`) and `id(_len)` with
`id :: fn(generic(F : Type), f : F)` (E1301) also passed `check`. Every run-time slot an uninstantiated generic
`FuncVal` reaches now rejects it, through one helper (`reject_generic_fn_item_at_slot`, `src/evaluator/utils.yo`):
an argument (`check_argument_for_parameter`, shared by both call routes), an untyped `:=`, a struct field, a
function's result, and `dyn(Box.new(f))` through `Box.new`'s argument.

- With an expected function type, E0601 keeps its Expected/Given and adds
  ``help: a generic function is instantiated only by a call; pass a closure that calls it: `v => _len(v)` ``,
  the parameter names taken from the slot's signature. The typed local (`(f : Impl(Fn(v : &i32) -> usize)) =
  _len;`) gets the same help.
- With none (`h := _len`, an unbounded `F`), E0613:
  ``cannot infer `T` of `_len`: a generic function is instantiated only by a call``, with
  ``help: bind it with `::` to keep it generic, or call it inside a closure``.

`h :: _len` keeps the name generic and is unchanged. Repair 1 (instantiating from the slot's signature) is not
planned for 0.3; it is purely additive and is reopened only if the evals corpus shows it as a top failure.

Correction to "The G1 workaround" above: `std/async/channel.yo`'s final spelling is the plain literal
`s => _ch_buf_len(s)`, once the seed carries the ref-spill fix
(`issues/fixed/2026-11-06-a-closure-literal-at-a-generic-fnmut-ref-slot-spills-void.md`). It does not wait for
repair 1: the named generic fn is now rejected, so the literal is the spelling.

Tests: `tests/fn-mut.test.yo`, "a generic fn item at a run-time slot is rejected; a closure that calls it is
accepted" (the by-value `Impl(Fn)` slot, the `RefCell.with` `&mut Impl(FnMut)` slot, `h := _len` and `id(_len)`,
each matching its help; `v => _len(v)` at both slots and `h :: _len` accepted). Every rejection passes `check` on
the pre-fix compiler.
