# A match arm's binding of a reference to an unsized pointee is read through as a pointer: `yo check` passes, the C does not compile

**Severity:** S2 — a valid program is rejected: a `&str`, `&[T]` or `&Dyn(T)` bound by a `match` arm and read as the left operand of `==`, copied (`w := rest`) or read in a condition passes `yo check` and emits C the C compiler rejects; the strings landing (`tests/string/views.test.yo`) was blocked on it.

**Status:** fixed on `fix/match-arm-view-payload` (base develop `a29c73d542`).

## Reproducer

`issues/repros/2026-12-20-a-match-arm-view-of-an-unsized-pointee-is-read-through-as-a-pointer.yo`:

```yo
{ println } :: import("std/fmt");

_pick :: (fn(k : usize) -> Option(&str))(
  cond(
    (k == usize(0)) => .Some("a"),
    true => .None
  )
);

main :: (fn() -> unit)({
  match(
    _pick(usize(0)),
    .Some(rest) => {
      b := (rest == "a");
      println(`${b}`);
    },
    .None => ()
  );
});
export(main);
```

With a compiler built from develop `a29c73d542`'s `src/`, `yo check` exits 0 and `yo compile … --cc clang` exits 1:

```text
tmp/p/m8.bin.c:2344:97: error: indirection requires pointer operand ('__yo_str' invalid)
 2344 |     bool _file____home_temp_60817054708390948550 = yo_id_9738686666533900717000000((__yo_str)(((*__yo_v_rest))), (__yo_str)((__yo_str){ .ptr = (const uint8_t*)"a", .len = 1 }));
      |                                                                                                 ^~~~~~~~~~~~
yo: error: compile: C compiler failed (exit 1) on tmp/p/m8.bin.c
```

The same binding has two more symptoms:

- A copy `w := rest` emits `__yo_str __yo_v_w = ((*__yo_v_rest));` (and `__yo_slice_t … = ((*__yo_v_xs))` over an `Option(&[i32])`, `((*__yo_v_r))` over an `Option(&Dyn(_Shape))`, the same over an `Option(&mut [i32])`).
- Over a payload whose reference borrows no argument (`_pick` above), `b := rest;` is rejected by the checker with the code-less `error: Cannot bind `b` to `rest`: the projection borrows no argument, so its place has no storage to borrow.`

A let-bound view (`t := s.as_str(); t == "a"`) reads right: `(__yo_str)(__yo_v_t)`. So does a `&(str, static)` payload.

A `&(str, static)` payload's arm binding — the one view that already bound by value — had a checker defect of its
own, which binding every unsized view by value would have spread (it broke `error_chain` in `std/error.yo`): passed
bare to a reference parameter inside a loop, the call's result was rooted at the binding's own slot.

```yo ignore
_next :: (fn(e : &str) -> Option(&str))(.Some(e));
_walk :: (fn(o : Option(&(str, static))) -> usize)({
  mut(cur) := Option(&str).None;
  mut(n) := usize(0);
  while(n < usize(4), {
    match(o, .Some(link) => { cur = _next(link); n = (n + link.len()); }, .None => { break; });
  });
  n
});
```

```text
error[E0911]: Cannot store a reference to `link` in `cur` here: `link` is declared inside the loop, so each iteration drops it at the end of the body, while `cur` is read at the next iteration before it is reassigned, so the reference would outlive the storage it points into.
```

## Root cause

1. `src/evaluator/exprs/match.yo`, `evaluate_match`: only a `&(U, static)` payload over an unsized `U` bound by value (`p_view := … is_static_view_slot(&b.ty)`). A `&(str, p)` payload of any other origin took the reference-payload branch written for a THIN `&T` (decision 43 step 3): a reference binding (`is_ref`, `is_imm_borrow`) of the pointee's type `str`.
2. `src/codegen/exprs/match.yo`, `_emit_pattern_binding_decl`: `ref_slot := (t_slot_is_borrow(ty) && !is_static_view_slot(ty))` was true, so the local was declared with `pointer_c_type_string(str)` — which under decision 49 IS the fat pair `__yo_str`, by value — and `_place_add` registered it as a POINTER place.
3. `src/codegen/exprs/atom.yo`, `_generate_atom_read`'s shadowed-name branch: a place binding reads `thin_deref_code(name)`, `(*rest)`, a dereference of a struct. Receiver calls and arguments (`rest.len()`, `_eq(rest, "a")`) went through paths that fold the place back to its fat pair, which is why only some reads failed.

The binding's type was the pointee `str` while its C local was the reference `&str`: the two halves disagreed for every unsized pointee.

The static view's E0911: a by-value binding holding a reference recorded no held set, and the walks that root a call's result at its arguments read a bare reference-typed atom as a lend of its own place — `_origin_carrying_roots_shallow` (the assignment join's roots: "a reference argument: the place it lends"), `_origin_of_reference_arg_into` (R-CALL) and `reference_value_root_held` follow a held set only for a reference binding. Right for a `&T` parameter passed bare; wrong for a binding whose value is a reference it copied out of the scrutinee.

## Fix

A reference payload whose pointee is UNSIZED (`&str`, `&[T]`, `&Dyn(T)`, any origin, `&mut` too) binds BY VALUE as the fat view it is (decision 49 S2), as `t := s.as_str()` and a `&(str, static)` payload bind; a SIZED pointee keeps the reference binding.

- `src/types/utils.yo`: `is_unsized_view_slot` — a `&U`/`&mut U` slot over an unsized `U`, any origin.
- `src/evaluator/exprs/match.yo`: `p_view` uses it. A non-static view registers what a reference payload's binding registered: the places `origin_held_by(scrutinee)` names are the binding's held roots (`note_ref_payload_held`, so a copy or a store of it holds them) and are frozen while it is live in the arm (`local_borrow_register_match_place`, exclusive for a `&mut` view reached through no `&`); a projection yielding a place through it is rooted at the scrutinee's arguments (`note_ref_payload_source`). Through a `&` scrutinee a `&mut` view binds as the `&` reborrow, its type `&U`. The three `!p_view` sites below the binder: the borrowed-match place marking (a `&` scrutinee) and A22/A3's scrutinee-place registration are skipped — the view is a value, not a place in the scrutinee — and the `Copy`-scrutinee copy rule's `note_ref_payload_held` is replaced by the view's own registration above (the same roots).
- `src/evaluator/utils.yo`: a bare argument with a recorded held set roots a call's result at those places (`_origin_carrying_roots_shallow`); `_is_by_value_view_binding` — a by-value binding whose value is a reference with a recorded held set — does the same in R-CALL (`_origin_of_reference_arg_into`) and for a shared projection call reading through it (`reference_value_root_held`), as a reference binding does, never its slot. A static view records the empty held set, so its passed-on result borrows nothing.
- `src/codegen/exprs/match.yo`: a pattern position whose type is a reference to an unsized pointee is never a pointer slot (`ref_slot` false, no `_place_add`): the local is the pair by value and a read is its name. The async state machine reads `sm->var_…` bare already (the binding is not `is_ref`).

Tests: `tests/ref-payload-binding.test.yo`, the "view payload" rows — a `&str` view as `==`'s left operand, a condition, a copy and a payload with no argument to borrow; `&[T]` and `&mut [T]` views read, passed and copied; a `&Dyn(Trait)` view copied and dispatched; a view read before and after an `await`; a non-static and a static view passed on bare in a loop; and two negative rows pinning that the view still borrows its source exactly as a let-bound view does (a write of the source while it is live, a store that outlives the source).

Binding by value makes `"ab" == rest` legal for an arm view while `"ab" == t` stays E0926 for a let-bound view or a `&str` parameter (reference bindings): `issues/questions/2026-12-20-a-non-static-str-name-is-a-reference-binding-but-an-arm-bound-view-is-a-value.md`. The test pins the by-value answer.
