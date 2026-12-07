# A unit-typed enum-constructor argument is not generated: `.Ok(side())` drops the call

**Severity:** S1 — miscompilation: an expression that is the argument of an enum constructor
whose payload is `unit` (`.Ok(f())`, `Result(unit, E).Ok(f())`, `Option(unit).Some(f())`) is
not generated at all. Whatever it does — prints, writes, returns an error — does not happen.
The program passes `yo check`, compiles with rc 0 and runs without it.

- Filed: 2026-12-07 by lane v85-e4d (ERRORS_AS_VALUES E-4d). Reproduced with the v0.2.84 seed
  and with the stage-1 binary built from E-4d's tree, which has the same codegen.
  **Status: FIXED (2026-12-07).**
- It predates E-4d: `src/codegen/exprs/other-fn-call.yo` is unchanged on that branch. No
  published compiler showed it because `src/` did not spell the shape. On E-4d's base commit
  `33dd35a9b` none of the 123 `.Ok(<call>)` sites in `src/` calls a function declared
  `-> unit` or `-> Result(unit, _)` (callees resolved by name); E-4d's conversion writes
  `.Ok(try(f(...)))` for every converted `f`, and its tip has 16 such call sites and two
  `.Ok(if(…))` sites, each a lost call in a seed-built binary (a later scan of every `.Ok(`/`Some(` argument
  found 38: 22 calls and 16 `.Ok(if(…))`, most spanning lines). E-4d lands in v0.2.85 with all 38 respelled so
  that no constructor argument has type `unit`, because the v0.2.84 seed that builds the release still has
  this defect
  (`issues/fixed/2026-12-07-after-e-4d-a-comptime-trial-no-longer-observes-an-error-raised-in-a-function-bodys-definition-time-evaluation.md`).
- `tests/unit-value-side-effects.test.yo` covers the neighbouring positions (a binding, a
  tuple element, a valued block;
  `issues/fixed/2026-11-20-a-side-effecting-builtin-is-deleted-when-its-unit-value-is-bound-or-folded.md`).
  The constructor argument was not among them.

## Reproducer (`issues/repros/2026-12-07-a-unit-typed-enum-constructor-argument-is-not-generated.yo`)

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

side :: (fn() -> unit)({
  println(String.from("side"));
});
g :: (fn() -> Result(unit, i32))(.Ok(side()));
h :: (fn() -> Option(unit))(Option(unit).Some(side()));
k :: (fn() -> unit)(side());

main :: (fn() -> unit)({
  println(String.from("g:"));
  println(g().is_ok().to_string());
  println(String.from("h:"));
  match(h(), .Some(u) => println(String.from("some")), .None => println(String.from("none")));
  println(String.from("k:"));
  k();
});
export(main);
```

`yo check` rc 0, `yo compile` rc 0. Correct codegen prints `side` after each of `g:`, `h:` and
`k:`. The v0.2.84 seed prints, rc 0 (the stage-1 binary of E-4d's tree prints the same):

```text
g:
true
h:
some
k:
side
```

`g`'s and `h`'s arguments never ran; `k`'s did, so the argument of a plain function call is
generated.

The seed's C (`--emit-c --skip-c-compiler`), `g` then `k`:

```c
static inline __yo_t_8448988041793528294 yo_id_14865547734510415765000000() {
  __yo_t_8448988041793528294 _file____tmp__temp_118678877814692453260 = (__yo_t_8448988041793528294){ .tag = __YO_T_8448988041793528294_OK };
  return _file____tmp__temp_118678877814692453260;
}
static inline void yo_id_2607216634368485537000000() {
  __yo_effect_escaped = 0;
  yo_id_14846247978780910136000000();
  if (__yo_effect_escaped) {
    return;
  }
}
```

`g` builds the tag and returns; `h` is the same two lines with `_SOME`. No call anywhere.

## Root cause

`_generate_runtime_enum_construct` (`src/codegen/exprs/other-fn-call.yo:1628`; line numbers as at the filing) walks the
variant's runtime arguments and skips a `unit` field whole:

```yo ignore
              fty := match(vftys.get(i), .Some(t) => t, .None => Rc.new(TypeValueNode.Unit));
              if(!is_unit_type(&fty), {
```

(`other-fn-call.yo:1663-1664`; the function's doc comment reads "unit fields are skipped".)
A unit field has no C parameter, so nothing is passed — but the argument's expression is
never generated either, so its call, its error path and every statement it would have emitted
are lost. The struct constructor in the same file does it right
(`other-fn-call.yo:2713-2743`): "The argument expression is still GENERATED — a call that
returns unit has side effects — and any code it hands back is emitted as a statement." The
enum path needs the same.

Every expression shape is affected. With the seed, each arm below loses the block and the
program prints `true` where a correct compiler returns the error and prints `false`
(`boom :: (fn() -> Result(unit, i32))(.Err(i32(1)))`, the arm of a `match` whose other arm is
`.None => .Ok(())`):

| The `match` arm                                                  | Seed prints |
| ---------------------------------------------------------------- | ----------- |
| `.Some(info) => .Ok(try(boom()))`                                | `true`      |
| `.Some(info) => .Ok(if(c, { try(boom()); }))`                    | `true`      |
| `.Some(info) => Result(unit, i32).Ok(if(c, { try(boom()); }))`   | `true`      |
| `.Some(info) => .Ok(if(c, { try(boom()); }, { () }))`            | `true`      |
| `.Some(info) => .Ok({ if(c, { try(boom()); }); })`               | `true`      |
| `.Some(info) => .Ok(if(c, { println(String.from("in-if")); }))`  | `true`, and no `in-if` |
| `.Some(info) => { if(c, { try(boom()); }); .Ok(()) }`            | `false`     |

Only the last row, the block in statement position, is right. A non-unit payload is right
too: `Option(i32).Some(if(c, { println(String.from("in-if")); i32(1) }, { i32(2) }))` prints
`in-if`.

## Regression test (written while the doc was open)

Two tests at the end of `tests/unit-value-side-effects.test.yo`: "A call that is the unit
payload of `.Ok(...)` still runs" and "A call that is the unit payload of `Some(...)` still
runs". Until the fix, with yo 0.2.84 and with the stage-1 binary of E-4d's tree:

```text
$ yo test ./tests/unit-value-side-effects.test.yo --parallel 1
12 passed 2 failed
```

The file is red on every compiler that has this codegen.

## Fix

`_generate_runtime_enum_construct` now does what the struct constructor in the same file does for a zero-sized field: a
`unit` field's argument is not passed (the C union has no member for it), but its expression is still GENERATED, and any
code it hands back is emitted as a statement before the construction. A unit value is never copied into a sequencing local
(`operand_hold_type`), so there is nothing to sequence; the other arguments are sequenced against it as before — the unit
argument is in the operand list `sequence_operand` scans for a later operand that may write. The two fast paths are not
affected: a nullable-pointer enum has one pointer payload, and an enum collapses to a C enum only when every variant is
fieldless.

The fix is in the compiler this tree builds, and in the binary the v0.2.84 seed builds from it (the released v0.2.85), so
programs compiled by yo 0.2.85 are right. The v0.2.84 seed keeps the defect: it builds a tree that spells the shape with those
calls dropped.
