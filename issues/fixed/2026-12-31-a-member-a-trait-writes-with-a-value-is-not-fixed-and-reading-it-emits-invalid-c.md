# A member that a trait writes `name := value` is not fixed, and reading it emits invalid C

**Severity:** S2 — The text says a member is fixed; an impl overrides it; one read fails in C.

**Status:** FIXED in v0.2.99. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ println } :: import("std/fmt");
Tr :: trait(Item := i32, LIMIT := usize(3), get : (fn(self : &Self) -> Self.Item));
P :: struct(a : i64);
impl(P, Tr(Item : i64, LIMIT : usize(9), get : (fn(self : &Self) -> i64)(self.a + i64(Self.LIMIT))));
main :: (fn() -> unit)({
  p := P(a : i64(3));
  println(`${p.get()}`);
});
export(main);
```

**Output:** accepted; prints `12`. `Item` is `i64` and `LIMIT` is 9, though the trait wrote `i32` and 3. Other
shapes: without `Item : i64` in the impl, E0602 "member "Item" is not provided and has no default"; without
`LIMIT` in the impl, `Self.LIMIT` is E0406; and a read of `(P <: Tr).LIMIT`, with
`Tr :: trait(LIMIT := usize(3), m : …)`, passes `yo check` and fails in C:

```text
error: use of undeclared identifier '__yo_t_15446353527923754580'
  … = fn_yo_id_…(__yo_t_15446353527923754580.__yo_v_LIMIT);
```

**Expected:** either the member is fixed (an impl that gives it is an error, and a read gives the trait's value),
or the form is refused.

**Cause, as far as known:** `_evaluate_trait_field` (`src/evaluator/types/trait.yo:810`) evaluates and
type-checks the assigned value and returns it in `assigned_value_opt`, which is read once, for an unrelated check
(`:1519`). `TraitT` stores no value per member (the header of `calls/trait-type.yo` says so), so the member becomes
an ordinary one whose type is the value's.

**Planned repair (v0.2.99):** a trait body declares members and fixes none, so `name := v`, `name = v` and `name :: v` in `trait(...)` become an error. The test is that the three programs above are refused.

## Repair

A trait body declares members and gives none a value: `name := v`, `name = v` and `name :: v` are E0646. A constant that
every impl shares is a `::` definition beside the trait. The members `id := "…"` of the prelude, which nothing read, are
deleted, and the error's repair deletes one.

Test: `tests/trait-member-forms.test.yo`.
