# A lend of a `unit` place into an enum payload emits `(&())`, which is invalid C

**Severity:** S2. A program fails to compile in the C compiler: `ArrayList(unit).get(i)`, `HashMap(K, unit).get(&k)`, and any `.Some(&p.*)` whose place has type `unit`.

Found 2026-12-09 by lane v86-p1fix. develop's battery failed `tests/unit-as-value-type.test.yo` after STD_RUST_ALIGNMENT P-1 (#2371): "0 of 20 tests in this batch ran: the batch failed to compile". Status: fixed in the same PR.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(unit).new();
  xs.push(());
  assert(xs.get(usize(0)).copied().is_some(), "readable");
});
export(main);
```

```text
error: expected expression
  ... = (__yo_t_2730261976490148892){ .tag = __YO_T_2730261976490148892_SOME, .data = { .__yo_v_Some = { .__yo_v_value = (&()) } } };
```

## Root cause

P-1's `get` builds its result as `.Some(&_ptr.add(index).*)`. The `&` is a recorded lend into the payload, so codegen wraps the place's C code in `(&(…))`. Three places do this in `src/codegen/exprs/`:

- the enum constructor (`_generate_runtime_enum_construct`, `other-fn-call.yo`);
- `_lend_field_addr`, for struct fields (`other-fn-call.yo`);
- the tuple literal (`tuple-fn.yo`), which builds `get_key_value`'s `Tuple(&K, &V)`.
 A `unit` place has no C storage, and its read emits no code, so the result was `(&())`. Before P-1, `get` returned `Option(T)` by value, so no `unit` place was lent.

`generate_address_of` (`src/codegen/exprs/ptr-fns.yo`) already gave a `unit` place the dangling, non-null address `(void*)1`. `_lend_field_addr` did not.

## Fix

The three sites share `place_addr_code` (`other-fn-call.yo`). It gives a `unit` place `(void*)1`, the same as `generate_address_of`. The place's code still runs for its effects, through a comma expression. Non-null keeps `Option(&unit).Some(p)` out of the null niche.

## Test

`tests/unit-as-value-type.test.yo` reads `ArrayList(unit)`, an all-unit struct list and `HashMap(String, unit)` through `get(…).copied()`. It now also reads `HashMap(String, unit).get_key_value` and `ArrayList(unit).get`. Its batch failed to compile before the fix and passes after.
