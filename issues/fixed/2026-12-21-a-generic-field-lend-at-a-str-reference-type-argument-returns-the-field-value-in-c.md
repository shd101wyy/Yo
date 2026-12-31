# A generic `&self.x` projection at `T := &str` returns the field's value in C, not its address

**Severity:** S2 — a generic getter `get : (fn(self : &Self) -> &T)(&self.x)` instantiated at `T := &str` (or `&(str, static)`) type-checks and fails in the C compiler, so a user container over string views cannot lend its field.

**Status:** FIXED in v0.2.99.

- Found 2026-12-21 by lane `v91-strings-collect`; reproduced on develop `d24d007546` (`coord-logs/v91/is2land/stage1-24609835f6`) with both a static and a non-static element.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
Cell1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(x : T));
impl(generic(T : Type), Cell1(T), get : (fn(self : &Self) -> &T)(&self.x));
main :: (fn() -> unit)({
  s := String.from("hey");
  c := Cell1(&str)(x : s.as_str());
  r := c.get();
  println(r.*.len());
});
export(main);
```

```
k1.c:2936:10: error: returning '__yo_str' from a function with incompatible result type '__yo_str *'; take the address with &
```

The evaluator types `&self.x` as the `&&str` the signature declares
(`issues/fixed/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md` fixed its typing),
but codegen emits `return (*self).x;`. The lend of a field whose type is a reference is the read of that field,
the place it refers to (N1e-2), not the field's own address (§7 P3). `ArrayList.index`, whose body lends
`_ptr.add(idx)` through a raw pointer, is not affected: `xs.index(i)` and `for(&xs, …)` over an `ArrayList(&str)` run
under ASan (`tests/collections/getters-lend.test.yo`, `tests/string/collect-views.test.yo`).

## Root cause

Not yet isolated. The candidate is the codegen of a lend whose operand is a reference field read: the operand is
marked a reference read (`is_reference_read`), whose C is "the place it refers to", so `&` of it emits the
field's value. At `T := &U` the lend means the field's own storage, as `is_reference_self_place` marks it for a
binding.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a lend of the field is of the slot that holds the reference".
