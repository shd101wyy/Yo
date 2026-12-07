# Does a blanket impl entailed by a bound provide its members to a generic body?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-07
by lane v86-gcm2 (GENERIC_CONTRACT_MODEL GCM-2's std sweep).

## The question

The contract model's rule (`plans/backlog/GENERIC_CONTRACT_MODEL.md`, "The rule") says a method on
a type variable "must resolve through a bound". `std/prelude.yo` writes the integer batteries as
inherent blanket impls over a bounded type variable, and their bodies call each other:

```yo ignore
impl(
  generic(T : Type),
  where(T <: Integer),
  T,
  checked_add : (fn(self : T, rhs : T) -> Option(T))(...),
  saturating_add : (fn(self : T, rhs : T) -> T)(
    match(self.checked_add(rhs), .Some(v) => v, .None => ...)
  )
);
```

`checked_add` is declared by no trait; it is a member of an impl whose `where(T <: Integer)` the
caller's own bound satisfies. The census (`YO_DEBUG_GENERIC_BOUNDS=census`) prints it as
`class=method verdict=missing member=checked_add recv=T bounds=Integer`. Is such a call a bound use
(the declared bound entails the blanket impl's `where`, so the member exists at every instantiation),
or must it be reached through a trait the body names?

## What decides it

- **Rust accepts it.** In `fn f<T: Integer>(x: T)` a method of `impl<T: Integer> Ext for T` is in
  reach: the solver proves `T: Ext` from the bound and the blanket impl. Yo's inherent blanket impl
  is the same proof without the extension trait's name.
- **It is sound under the model.** The member's signature is fixed by the impl, and the impl applies
  to every type the bound admits, so the definition-time check can type the call exactly; nothing
  is left to the instantiation.
- **The alternative moves code, not checks.** Requiring a trait would turn each battery into a trait
  with one impl (`CheckedArith`, `BitOps`, ...) and every call into a bound the caller must also
  repeat; the batteries' bodies are unchanged.
- **Weight:** std's census at GCM-2's first pieces has 21 `method` sites of this shape, all in
  `std/prelude.yo`'s integer batteries (`checked_*`, `wrapping_shl`/`wrapping_shr`,
  `leading_zeros` from the power-of-two impl, `wrapping_abs` from `unsigned_abs`).
  The repro's case (g) is the minimal form:
  `issues/repros/2026-12-07-gcm2-census-false-positives.yo`.

## Recommendation

Yes: a member of a blanket impl whose `where` the body's declared bounds entail is a bound use. The
census (and GCM-2's diagnostic) looks the member up in the blanket impls registered for a bare type
variable and accepts it when `gbc_bounds_entail` proves each of that impl's bounds; the verdict line
names the impl (`via=impl@<file:line>`). Until then the 21 std sites are counted apart from the
sweep's zero.
