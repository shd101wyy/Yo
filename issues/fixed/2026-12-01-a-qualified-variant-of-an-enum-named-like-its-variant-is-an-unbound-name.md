# A qualified variant of an enum named like one of its variants is an unbound name to the verifier

**Severity:** S3 — `yo verify` reports a subset error ("unbound runtime name") for `E.V` when the enum `E` has a variant also named `E`, so such a function cannot be verified; writing the bare `.V` works.

- Filed: 2026-12-01, by lane `e1v` (ERRORS_AS_VALUES E-1v): VERDICTS-96 probe `v05` builds its error with `dyn(Box.new(Odd.Odd))` for `Odd :: enum(Odd)`. The F9 doc noted the symptom without filing it.
- Status: fixed by E-1v.

## Reproducer

```yo
Odd :: enum(Odd, Even);
derive(Odd, Copy, Clone);

g :: (fn(x : i32, ensures(match(r, .Odd => true, .Even => (x < i32(0))))) -> (r : Odd))(
  cond((x < i32(0)) => Odd.Even, true => Odd.Odd)
);

main :: (fn() -> unit)(());
export(main);
```

`yo verify` (tree binary at `aa3a296f5`):

```text
  subset   fn@tmp/q.yo:5 [verify] — cannot verify: unbound runtime name 'Even'
```

The same function over `E :: enum(A, B)` with `E.B` / `E.A` proves.

## Root cause

`src/verifier/vc.yo`, `_qualified_nullary_variant`: `Enum.Variant` parses as the
dot-call `.(Enum, Variant)`, and the function read any two-atom dot-call whose
first atom names a variant as the payload form `.(Variant, payload)`. With the
enum named like a variant, `Odd.Even` became the variant `Odd` with the
payload `Even`, an unbound name.

## Fix

The first atom is read as a variant only when that variant has exactly one
field (the payload form's arity); otherwise the call is the qualified form.

## Test

`tests/spec/fixtures/valid/nullary-variant-construction.yo`'s `parity_of`
(`Parity :: enum(Parity, Even)`) proves; `tests/spec/fixtures/valid/result-any-error.yo`'s
`half` (`dyn(Box.new(Odd.Odd))`) proves. Both were subset errors before.
