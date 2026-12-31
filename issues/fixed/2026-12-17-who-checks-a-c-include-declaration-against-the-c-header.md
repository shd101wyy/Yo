# Who checks a `c_include` declaration against the C header it names?

**Kind:** design question — an open decision, not a defect. The hazard is serious (a wrong declaration compiles and returns a wrong value), so it is a candidate to be re-filed as an S2 bug once the rule is chosen.

**Status:** DECIDED 2026-12-17 by [VERDICTS-121](../../plans/verdicts/VERDICTS-121.md) (adopted by the coordinator under the maintainer's standing delegation to Fable): option 2 with a different mechanism: the C compiler checks every used `c_include` function, global and adopted struct field against its header through a per-declaration checker that codegen emits under the Yo declaration's line; the criterion is that the value is kept (value-preserving conversions, pointee qualifiers ignored), and a failure is E0638 at the declaration. Registry row `MOJO_ADOPTION_CANDIDATES.MJ42`. Slot: census in v0.2.92, rule on in v0.2.93. The defect is filed as `issues/fixed/2026-12-17-a-c-include-declaration-with-a-wrong-arithmetic-type-compiles-and-returns-a-wrong-value.md`, and stays open until the rule lands in v0.2.93; the v0.2.92 census is recorded in `plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §5.5. Originally: surfaced 2026-12-17 by the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §5.5 and §8 F7, MJ42). Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.

## The question

`c_include("<stdlib.h>", abs : (fn(x : f64) -> f64))` states a C function's type in Yo. The generated C includes the real header, so C's own conversions apply silently to arithmetic types. Should the compiler check the Yo declaration against the header, and where?

## Evidence

Probe `m3.yo` (wrong parameter and result types):

```yo ignore
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ abs : c_abs } :: c_include("<stdlib.h>", abs : (fn(x : f64) -> f64));
main :: (fn() -> unit)({
  r := unsafe(c_abs(f64(-2.5)));
  println(&r);
});
export(main);
```

`yo compile tmp/fixme.yo --std-path ./std -o fixme && ./fixme` compiles (rc 0) and prints `2`; the true answer for `|-2.5|` is `2.5`. clang prints two warnings, `-Wabsolute-value` ("using integer absolute value function 'abs' when argument is of floating point type") and `-Wliteral-conversion` (-2.5 to -2), and both exist only because the argument is a literal.

Probe `m3b.yo` (wrong arity):

```yo ignore
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ strlen : c_strlen } :: c_include("<string.h>", strlen : (fn(s : *char, n : usize) -> usize));
main :: (fn() -> unit)({
  r := unsafe(c_strlen((*char)("hello"), usize(2)));
  println(&r);
});
export(main);
```

```text
.../mojo_m3b.c:2443:68: error: too many arguments to function call, expected single argument '__s', have 2 arguments
8 warnings and 1 error generated.
yo: error: compile: C compiler failed (exit 1) on .../mojo_m3b.c
```

The report is a line of generated C, not the Yo declaration. `docs/en-US/FFI.md` promises the check for pointers; C's arithmetic conversions make it silent for numbers, in both directions.

## Options

1. **Leave it**: `c_include` is `unsafe`, the author owns the declaration.
2. **Check in the generated C**, since Yo has the header in the translation unit (Mojo cannot: it has no header). The study's shape, to be probed:
   - a static assertion that the type of the call expression is the declared C type (`__typeof__`, available on every supported C compiler);
   - `-Wconversion` and `-Wfloat-conversion` raised to errors for the call statement only;
   - the assertion's message names the Yo declaration's file and line, so the agent is not sent to generated C.
   An exact match on the whole function type (`_Generic` over a function pointer) is too strict: `*char` against `const char *` would fail, and `std/libc` declarations would need the exceptions.

## Recommendation

Option 2, behind a probe: the result-type static assertion first (it is the cheapest and catches `abs` above), then the conversion errors on the call statement, with the message pointing at the Yo declaration. Treat a wrong-arity C error the same way (map the C error line back to the declaration). Record the decision as a row in `plans/DECISIONS.tsv` when adopted.
