# A `.*` of a `&&str` parameter emits a dereference of the `str` pair (invalid C)

**Severity:** S2. Correct programs fail in the C compiler. Since #2412 (lane `refcollapse`), `x.*` on a parameter
`x : &&str` emits `((*x))` on a `__yo_str` and does not compile. A method `self : &Self` at `Self := &str` is the same
case: the user blanket over `&T` in `tests/impl-ref.test.yo`, and std's `Display for &T` behind
`Option(&str).to_string()`.

Found 2026-12-11 by develop's battery on `2f2a11692` (test.yml run 48663425111):

- `tests/specialized-inout-comptime-arg.test.yo` fails ("plain to_string on a comptime-known Option").
- `tests/impl-ref.test.yo` is RED in the self-hosted hollow sweep.

Both passed on `7d20cdb7c`, the commit before the merge.

## Reproducer

```yo
{ String } :: import("std/string");
{ Display, println } :: import("std/fmt");
main :: (fn() -> unit)({
  s := Option(&(str, static)).None.to_string();
  t := Option(&(str, static)).Some("ab").to_string();
  println(&s);
  println(&t);
});
export(main);
```

```text
a.c:3414:38: error: indirection requires pointer operand ('__yo_str' invalid)
  yo_id_13924275920050352073000000(((*__yo_v_self)), __yo_v_f);
```

## Root cause

A `&T` parameter that is not pointer-passed is passed BY VALUE in C (`fn_abi_param_is_ptr`). Its C storage is the
value it refers to. At `T := &str` that storage is the `__yo_str` pair, and the parameter is typed `&&str`:

```yo
f :: (fn(x : & &(str, static)) -> usize)(x.*.len());
```

```text
static inline size_t f(__yo_str __yo_v_x) { ... ((*__yo_v_x)).len ... }
```

#2412 made `p.*` on a place of type `&&str` read the pair through the pointer, `((*p))` (`thin_deref_code`, in the
`.*` arm of `src/codegen/exprs/property-access.yo`). It decided this from the expression's type alone, so it also
dereferenced a by-value parameter's pair. Before #2412 the arm emitted `(*x)`, which the readers of an unsized place
fold back to the pair.

## Fix

Both places that read a referent now ask the current function's prototype first
(`param_storage_is_fat_reference`, `src/codegen/exprs/atom.yo`). The prototype declares a parameter that is not
pointer-passed as its slot's pointee (`generate_function_prototype`), so the check looks at that pointee. When it is a
fat reference, the read is the parameter's storage as it stands:

- the atom read that models the referent (`_var_read_code`, the `x.*` the evaluator folds into the read);
- the `.*` arm of `src/codegen/exprs/property-access.yo`.

Locals and payload bindings that hold a `&&str` are declared `__yo_str*`, and they keep the `((*p))` read.

The plain `x.*` of a `&&str` parameter (`return x.*`, `y := x.*`) emitted `(*x)` even before #2412. Readers that fold
an unsized place hid it; this change fixes that case too.

## Tests

The regression tests are the two failing files: `tests/specialized-inout-comptime-arg.test.yo` ("plain to_string on
a comptime-known Option") and `tests/impl-ref.test.yo` (the `impl(generic(T : Type), …, &T, _PoA(…))` blanket at
`T := str`). `tests/borrow-spelling.test.yo` adds "x.* on a `&&str` parameter reads the `&str` it refers to", which
covers a method on the referent and the referent returned.
