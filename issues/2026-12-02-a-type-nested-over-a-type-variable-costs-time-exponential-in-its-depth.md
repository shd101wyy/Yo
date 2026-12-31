# A type nested over a type variable costs time exponential in its depth

**Severity:** S2: `yo check` stalls (no diagnostic, minutes to hours) on a generic body that names a type nested a
dozen levels deep over its own type variable; the same type over a concrete type is cheap. It also keeps E1106 from
reaching a type-growing polymorphic recursion.

Filed 2026-12-02 by lane v83-cg3r while landing E1106
(`issues/fixed/2026-12-01-how-the-checker-stops-a-polymorphically-recursive-generic-function.md`).

## Reproducer

`Option` nested 16 deep over the body's own `T`, in a local's annotation:

```yo
f :: (fn(generic(T : Type), v : T) -> usize)({
  (x : Option(Option(Option(Option(Option(Option(Option(Option(Option(Option(Option(Option(Option(Option(Option(Option(T))))))))))))))))) = .None;
  usize(1)
});
main :: (fn() -> unit)({
  _r := f(i32(1));
});
export(main);
```

Timings of `yo check` on the lane's stage 1 (develop `982aac490` + the lane), same shape at depth k, on a loaded box:

| depth k | over `T` | over `i32` (no generic) |
| --- | --- | --- |
| 10 | — | 6.4 s |
| 12 | 8.0 s | — |
| 16 | 26.6 s (29.4 s with a generic call on `x`) | — |
| 18 | 93.8 s | — |
| 40 | — | 7.5 s |

Each level past about 12 doubles the time. The pre-lane compiler (`yo-fix1`, develop `99011e747` + #2224) shows the
same (depth 16 with a generic call: 33.4 s), so it predates E1106.

## Effect on E1106

A recursion at a growing type (`grow` at `T` calling `grow(n - 1, Option(T).Some(v))`) is checked first at
definition time, with `T` abstract; each nested specialization's instantiation is one `Option` deeper over that
type variable, so with `YO_DEBUG_SPECDEPTH=1` the levels arrive at 0 s, … 4, 7, 15, 29, 68, 140 s (depths 15–20).
The E1106 count works (`grow` frames are counted, depth climbs one per level), but depth 128 is never reached.
A growing VALUE binder (`up(generic(N + 1), …)`) has no nested type and is stopped at 128 in about 6 s, which is
what `tests/generic-instantiation-compat.test.yo` and the cli-case `a-growing-polymorphic-recursion-is-e1106` pin.

Since 2026-12-31 a pair of METHODS that call each other at a growing type costs the same as a pair of functions. Before, the second
call got the first one's instance, which was a wrong value
(`issues/fixed/2026-11-27-a-generic-method-called-inside-a-generic-impl-reuses-one-instantiations-specialization.md`). With a growing
number they end in E1106 (CLI case `a-growing-method-recursion-is-e1106`).

## Root cause (to confirm)

Probably a render or key computed per nested level without a memo: `type_identity_cacheable`
(`src/types/type-key.yo`) excludes every type that mentions a `SomeT`, so the identity caches that make
`Option(Option(…(i32)))` linear are bypassed over `T`, and a walk that visits a generic type's type arguments AND
its variant payloads (both hold the nested type) doubles per level. Not yet profiled: the binary's symbols are
hashed (`yo_id_…`), and attaching gdb is not permitted on this box.

## Test to add with the fix

`yo check` of the reproducer at depth 24 within a few seconds, and `comptime_expect_error` of the type-growing
`grow` in `tests/generic-instantiation-compat.test.yo` matching "128".
