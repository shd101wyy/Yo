# Should a non-static `&str` name be a value, as a static one is, rather than a reference binding?

**Kind:** design question — an open decision, not a defect. Filed 2026-12-20 by the fix of
`issues/fixed/2026-12-20-a-match-arm-view-of-an-unsized-pointee-is-read-through-as-a-pointer.md`.

**Status:** OPEN.

## The two readings

Decision 49 S2 says a reference to an unsized pointee (`&str`, `&[T]`, `&Dyn(T)`) is the fat pair, a value, and in
C every such name is the pair by value. The checker reads the names two ways:

- **A value**: `s := "abc"`, a `&(str, static)` parameter and a `&(str, static)` payload's arm binding. The
  binding's type is `&str`; `"ab" == s` reads the pair.
- **A reference binding** (decision 43): a let-bound view `t := s.as_str()`, an annotated one
  `(t : &str) = s.as_str()`, a `p : &str` parameter and, after the fix above, a non-static arm binding
  (`.Some(rest)` over `Option(&str)`). The binding's type is `str` with `is_ref` set; in a by-value position (the
  right operand of `==`) the bare name is E0926 and is spelled `t.*`:

```yo ignore
_f :: (fn(p : &str) -> bool)({
  o := String.from("ab");
  t := o.as_str();
  a := ("ab" == p); // E0926: `p` is a reference (`&str`): reading the value it refers to is spelled `p.*`
  b := ("ab" == t); // E0926, the same
  s := "ab";
  c := ("ab" == s); // accepted: a static view is a value
  a && b && c
});
```

The lane that fixed the arm binding was ruled to bind it BY VALUE ("as `t := s.trim()`, `s := "abc"` and a
`s : &(str, static)` parameter bind"), on the premise that a let-bound view is a value. It is not, so the lane bound
it as the let-bound view does (reference binding, the pair in C) and recorded what the by-value binding cost when
it was built (stage 1 builds of `fix/match-arm-view-payload` at `dbcb681573`, `b5f8d75827`):

1. `"ab" == rest` became legal for the arm binding while `"ab" == t` stays E0926 for the let-bound view.
2. The checker's origin walks root a call at a bare reference-typed argument's OWN slot unless the name is a
   reference binding (`_origin_carrying_roots_shallow`, `_origin_of_reference_arg_into`,
   `reference_value_root_held`): `std/error.yo`'s `error_chain` (`cur = _source_of(link)` in a loop) became E0911.
   The fix now follows a by-value binding's recorded held set in the first two, for the static view.
3. A `[T]` method on a by-value `&[i32]` receiver is not found (`xs.len()`:
   `error[E0601]: Cannot unify incompatible types: "Slice(i32)" and "&Slice(i32)"`); `tests/unsized-places.test.yo`
   spells the same read of a by-value field `w1.s.*.len()`.

## Options

1. **Every name of an unsized-pointee reference type is a value** (decision 49 S2 taken at its word): let-bound,
   annotated, parameter and arm-bound views bind as the pair, as a static view does. `"ab" == t` is accepted
   everywhere; E0926 stays for a SIZED pointee. Costs: items 2 and 3 above for every binder (the projection
   binder `_bind_projection_result`, the three parameter binders, `evaluate_match`), and the borrow rules that key
   on `variable_is_reference_binding` (`held` sets, the projection root rule) learn the by-value view.
2. **Every non-static one is a reference binding** (today, after the fix): only a static view is a value; the
   checker's spelling rules (E0926 on `"ab" == t`) are uniform over non-static names.

## Recommendation

Option 2 for v0.2.91 (it is what the tree does and what every test pins), and decide option 1 as its own plan,
not inside a codegen fix: it is a checker-wide change of what a `&str` name is, with the three gaps above as its
first work items and the E0926 rows on `&str` names as its migration. Option 1 is the end state decision 49 S2
points at — the asymmetry `"ab" == s` legal, `"ab" == t` E0926 is visible to users and has no counterpart in the
emitted C.
