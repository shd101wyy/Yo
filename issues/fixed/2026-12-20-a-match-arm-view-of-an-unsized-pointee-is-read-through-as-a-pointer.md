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

The arm binding of a reference payload over an UNSIZED pointee (`&str`, `&[T]`, `&Dyn(T)`, any origin, `&mut` too) now binds exactly as the let-bound view `t := s.as_str()` binds: a reference binding in the checker (`is_ref`, the pointee's type, the scrutinee's held set — unchanged), whose C local is the fat pair by value and is read as its name. A SIZED pointee keeps its `T*` slot read through `(*link)`; a `&(str, static)` payload stays the by-value binding it was.

- `src/codegen/exprs/match.yo`, `_emit_pattern_binding_decl`: a pattern position whose type is a reference to an unsized pointee is never a pointer slot (`ref_slot` false, no `_place_add`), so the shadowed-name read is the name. `src/types/utils.yo`: `is_unsized_view_slot`, the predicate (any origin; `is_static_view_slot` is its static, shared case).
- `src/evaluator/exprs/initialization-assignment.yo`, `_bind_projection_result`: a chain leaf that is a `&` reference payload's binding reads through the reference it holds (`reference_value_root_held`), so a payload that borrows nothing binds onward (`b := rest` over `_pick`'s payload) with a no-place borrow record instead of the code-less internal error.
- `src/evaluator/exprs/match.yo`: a static view records its empty held set (`note_ref_payload_held`), and `src/evaluator/utils.yo` follows a by-value binding's recorded held set where a call is rooted at its bare arguments (`_origin_carrying_roots_shallow`, `_origin_of_reference_arg_into` through `_is_by_value_view_binding`) — the static view's E0911 above.

The coordinator's ruling for this lane read "binds BY VALUE as the fat view", on the premise that a let-bound view binds by value; in the checker it is a reference binding (only its C is by value). The by-value checker binding was built and measured first (stage 1 `dbcb681573`, `84851c4a87`, `b5f8d75827`): it made `"ab" == rest` legal while `"ab" == t` stays E0926, rooted a view passed bare at its own slot (`std/error.yo`'s `error_chain`, E0911 — fixed in the walks above), and lost `[T]`'s methods on a by-value `&[i32]` receiver (`xs.len()`: `error[E0601]: Cannot unify incompatible types: "Slice(i32)" and "&Slice(i32)"`). Binding as the let-bound view does meets the ruling's other requirements (origin registered as a let-bound view's, never a pointer slot, the let-bound view's answers) without them; whether every non-static unsized view should become a value is `issues/questions/2026-12-20-should-a-non-static-str-name-be-a-value-as-a-static-one-is.md`.

Tests: `tests/ref-payload-binding.test.yo`, the "view payload" rows — a `&str` view as `==`'s left operand, a condition, a copy and a payload with no argument to borrow; `&[T]` and `&mut [T]` views read, passed and copied; a `&Dyn(Trait)` view copied and dispatched; a view read before and after an `await`; a non-static and a static view passed on bare in a loop; and three negative rows pinning that the view still answers as a let-bound view does (a write of the source while it is live, a store that outlives the source, the reversed `==`'s E0926).
