# gcc for i686 keeps x87 excess precision inside an expression

**Severity:** S3 (no supported target: `i686` is accepted in a triple and is not in the list of supported targets)
**Found:** 2026-12-25, beside `issues/fixed/2026-12-25-a-float-result-depends-on-the-c-compilers-contraction.md`

## Reproducer

The C that Yo emits for `((x * y) / z)`, and the same with a temporary, built with the driver's flags for 32-bit x86. Not
reached through `yo`: `--cc gcc --target i686-unknown-linux-gnu` fails, because gcc has no `--target`, so it takes a
32-bit x86 host.

```c
double one = ((x * y) / z);          /* x = 1e308, y = z = 10 */
double t = (x * y); double two = (t / z);
```

`gcc -m32 -std=c11 -ffp-contract=off` (gcc 14.3.0), `-O0` and `-O2`: `one` is `1e308` and `two` is `inf`. With
`-msse2 -mfpmath=sse` both are `inf`, as on every other target.

## Cause

gcc computes 32-bit x86 floats on the x87 stack (`FLT_EVAL_METHOD` 2), and `-std=c11` rounds a value to its type only at
an assignment or a cast. clang uses SSE2 for i686 (`FLT_EVAL_METHOD` 0) and is not affected.

## Fix shape

Pass `-msse2 -mfpmath=sse` when the target is i686 and the C compiler is gcc, if i686 becomes a supported target. Or
refuse the pair.
