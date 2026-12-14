# A sibling call in a value-generic impl checks the value parameter as a type

**Severity:** S3. A correct program is rejected with a wrong E0601; writing the shared code as a free function works
around it.

Found 2026-12-12 by the VERDICTS-115 consultation (finding 2), on seed `yo 0.2.87` and a develop build after C0
Generation B part 1, while shaping `heap.Tlsf(N)`. Not fixed: `std/heap/tlsf.yo`'s `Tlsf(N)` shares its code through
free functions instead.

## Reproducer

`issues/repros/2026-12-12-a-sibling-call-in-a-value-generic-impl-checks-the-value-parameter-as-a-type/main.yo`: a type
function `Bump(M)` over a `usize`, and `impl(generic(M : usize), Bump(M), GlobalAlloc(…))` whose `realloc` calls its
sibling as `Self.alloc(state, new_size, align)`. `alloc` reads `M` as a value: `(region_len : usize) = M;`.

```text
$ yo check main.yo
error[E0601]: Incompatible types:
- Expected: usize
- Given   : Type
   --> main.yo:22:8
   |
22 |       (region_len : usize) = M;
   |        ^^^^^^^^^^
help: run `yo explain E0601` for more information

note: in `(Self.alloc)`, instantiated here
   --> main.yo:38:22
   |
38 |         .None => Self.alloc(state, new_size, align),
   |                      ^
```

The same file without the two sibling calls (`v115-probes/q1/sg_a.yo`) checks and runs, so `M` is bound as a value when
the impl's methods are specialized from outside, and as a `Type` when a method is specialized through `Self.` inside
the impl.

## Root cause

Not investigated. The note shows the sibling's specialization is instantiated from inside the impl's body, where the
binding of `M` seen through `Self` is the impl's generic parameter as declared (`M : usize`) read as a type parameter.
A type parameter (`generic(B : Type)`) is not affected.
