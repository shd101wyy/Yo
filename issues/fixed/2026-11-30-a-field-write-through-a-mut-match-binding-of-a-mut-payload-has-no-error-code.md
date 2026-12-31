# A field write through a `&mut` match's binding of a `&mut` payload fails with no error code

**Severity:** S3: `r.n = v` on a `&mut` match's binding of a `&mut` payload stops `yo check` with an internal-sounding message, no code and no help; the working spelling `r.*.*.n` is never named.

**Fixed (2026-12-31):** `r.n = i32(5)` is accepted and writes the referent; the repairing commit was not identified. Pinned in `tests/ref-payload-binding.test.yo`.

Filed 2026-11-30 by lane v82-s1-scrutinee while writing the accepted rows of
`issues/fixed/2026-11-13-a-mut-payload-bound-through-a-shared-scrutinee-is-writable.md`.

## Reproducer

```yo
X :: struct(n : i32);
E :: enum(V(r : &mut X), Z);
poke :: (fn(e : &mut E) -> unit)(
  match(
    e,
    .V(r) => {
      r.n = i32(5);
    },
    .Z => ()
  )
);
main :: (fn() -> unit)(());
export(main);
```

```text
$ yo check fixme.yo          # v0.2.81, and develop e740bf85a
error: Failed to evaluate left-hand side of assignment: (r.n)
  --> fixme.yo:7:7
```

`r.*.n = i32(5)` fails the same way (`((r.(*)).n)`); `r.*.*.n = i32(5)` is accepted and writes `x`.

## Root cause (not traced)

A `&mut` match binds a reference payload as the payload slot itself (`match.yo`: "A `mut` match's place binding
of a reference payload stays the payload slot itself", decision 25), so `r` is a place of type `&mut X` and
`r.*` is the `&mut X` reference, whose referent is `r.*.*`. `r.n` reads a field of a reference value, which the
`.*` rule spells `r.*.*.n`; the assignment's left-hand side evaluation fails without reporting that as E0926,
and the generic fallback message carries no code.

## Expected

E0926 (or the read rule's own code) naming the spelling: "`r` is the `&mut X` payload slot; write the referent's
field as `r.*.*.n`". A test in `tests/ref-payload-binding.test.yo` then expects that message.
