# A non-static `&str` name is a reference binding, but an arm-bound view is a value: `"ab" == t` is E0926 and `"ab" == rest` is not

**Kind:** design question — an open decision, not a defect. Filed 2026-12-20 by the fix of
`issues/fixed/2026-12-20-a-match-arm-view-of-an-unsized-pointee-is-read-through-as-a-pointer.md`.

**Status:** OPEN.

## The two readings

Decision 49 S2 says a reference to an unsized pointee (`&str`, `&[T]`, `&Dyn(T)`) is the fat pair, a value. The
checker reads names of that type two ways:

- **A value**: `s := "abc"` and a `&(str, static)` parameter, a `&(str, static)` payload's arm binding and, since
  the fix above, every arm binding of a reference payload over an unsized pointee (`.Some(rest)` over
  `Option(&str)`, any origin). The binding's type is `&str`; `rest == "ab"`, `"ab" == rest`, `w := rest` and
  `f(rest)` all read the pair.
- **A reference binding** (decision 43): a let-bound view `t := s.as_str()`, an annotated one
  `(t : &str) = s.as_str()` and a `p : &str` parameter. The binding's type is `str` and `is_ref` is set; in a
  by-value position (the right operand of `==`) the bare name is E0926 and must be spelled `t.*`:

```yo ignore
_f :: (fn(p : &str) -> bool)({
  o := String.from("ab");
  t := o.as_str();
  a := ("ab" == p); // E0926: `p` is a reference (`&str`): reading the value it refers to is spelled `p.*`
  b := ("ab" == t); // E0926, the same
  c := match(Option(&str).Some(p), .Some(r) => ("ab" == r), .None => false); // accepted: `r` is a value
  a && b && c
});
```

Both emit the same C (the `__yo_str` pair by value). The difference is the checker's: which spellings it accepts
and which origin machinery the name goes through (a reference binding's held set and loan entries; a by-value
view's held set, `note_ref_payload_held`, since the fix).

The fix bound arm views by value on the coordinator's ruling (lane brief `LANE-BRIEF-0291-match-view.md` §3:
"binds BY VALUE as the fat view it is, exactly as `t := s.trim()`, `s := "abc"` and a `s : &(str, static)`
parameter bind"). The ruling assumed the let-bound view was a value too; it is a reference binding, so the arm
binding and the let binding now answer `"ab" == x` differently.

## Options

1. **Every name of an unsized-pointee reference type is a value** (decision 49 S2 taken at its word): a let-bound
   view, an annotated one and a `&str` parameter bind as the pair, as the arm binding and a static view do.
   `"ab" == t` is accepted everywhere; E0926 stays for a SIZED pointee (`r : &i32`, `"…" == r` is still a read
   of a reference). Costs: the binders of `initialization-assignment.yo` (`_bind_projection_result`), the
   parameter binders (three sites, AGENTS.md "A parameter is bound in three places") and the origin walk's
   reference-binding cases must learn the by-value view, as `evaluate_match` did.
2. **Every non-static one is a reference binding**: revert the arm binding to the reference binding in the
   checker and keep only the codegen half of the fix (a reference binding to an unsized pointee is the pair in C,
   never a pointer slot read through). `"ab" == rest` is E0926 again, as for a let-bound view; a static view
   stays a value.
3. Leave the split as it is.

## Recommendation

Option 1. Decision 49 S2 already calls the fat reference a value, the C is a value in every case, and the
by-value arm binding (with its held set) is now the measured working model: it reads, copies, passes on bare and
crosses an `await` (`tests/ref-payload-binding.test.yo`, the "view payload" rows) while keeping every borrow
judgement a reference binding gave (the source frozen while it lives, a store that outlives the source
rejected). Option 2 keeps an asymmetry users meet on `==` and `!=` for no difference in the emitted program.
Do it as one change over the let and parameter binders, with E0926 rows moved from `&str` to sized pointees.
