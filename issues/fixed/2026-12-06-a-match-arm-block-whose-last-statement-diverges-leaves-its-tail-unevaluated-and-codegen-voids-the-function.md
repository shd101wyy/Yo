# A `match` arm block whose last statement diverges on every path leaves its tail unevaluated, and codegen voids the whole function

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a valid program passes `yo check` and `yo compile --skip-c-compiler` (rc=0), but the
emitted C replaces the whole enclosing function with an abort stub that carries
`__attribute__((error(...)))`: the C step then fails every caller with a message about a swallowed
definition-time error that never happened, and a binary built without that step aborts on the first call.

- Filed: 2026-12-06 by lane v85-e4d (ERRORS_AS_VALUES E-4d), as the one abort stub the converted
  evaluator's C had over the base's two: `src/evaluator/types/trait.yo`'s
  `_parse_trait_where_clauses`, marker `// Failed to transpile new_expr_info(env_mut, Rc.new(TypeValueNode.Unit))`.
- Reproduced with the v0.2.84 seed on the program below, so it predates E-4d. Status: open.
- E-4d avoids the shape in `trait.yo` by writing the two exits before the `match`; nothing else changes.

## Reproducer (the v0.2.84 seed; `issues/repros/match-arm-diverging-statement-tail.yo`)

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

found :: (fn(xs : &ArrayList(i32)) -> i32)({
  mut(i) := usize(0);
  while(i < xs.len(), {
    x := xs.get_cloned(i);
    i = (i + usize(1));
    v := match(
      x,
      .Some(n) => n,
      .None => {
        if(i == usize(1), {
          continue;
        }, {
          return(i32(-1));
        });
        i32(7)
      }
    );
    println(&v);
    return(v);
  });
  i32(0)
});

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(9));
  println(&found(&xs));
});
export(main);
```

`yo check c2.yo` prints `check: c2.yo — evaluator OK` (rc=0).

`yo compile c2.yo --skip-c-compiler --emit-c --optimize 2` exits 0 and writes, for `found`:

```c
__attribute__((error("yo: the body of yo_id_13758750639837305448000000 failed to transpile — its definition-time evaluation failed and was swallowed (run yo check with YO_DEBUG_SWALLOW=1); this call would abort at runtime")))
static inline int32_t yo_id_13758750639837305448000000(__yo_t_6329992541328489893 __yo_v_xs) {
  __yo_abort(); /* untranspilable body in a value-returning fn: aborting beats falling off the end (UB) */
```

`YO_DEBUG_SWALLOW=1` on the same compile prints
`[ftt-marker] yo_id_…: _file____tmp__temp_… = // Failed to transpile i32(7);` and
`[ftt-stub] kind=value fn=yo_id_… site=…:c2.yo:5:2 spec=false recorded=false`, and no `[swallow]` line
for the function: nothing was swallowed. `scripts/count-transpile-failures.sh` scores the file
`0 real (… string-literal floor, 1 abort-stub)`.

## Root cause

The evaluator evaluates the arm block's statements in order. After the `if`, whose two arms `continue`
and `return`, the tail `i32(7)` is unreachable and gets no `ExprInfo`. Codegen has the case for a
function body's begin block — the same statements there emit
`__yo_abort(); // unreachable: a statement before the tail diverges on every path` — but not for the
arm of a `match`: it emits the arm's tail value as the arm's result, finds no `ExprInfo`, writes the
marker, and PR #275's rewrite then voids the whole function. The sites are not traced.

## Controls (the same seed, all rc=0, no marker)

1. The arm is a plain value: `.None => i32(7)`.
2. The arm block ends in `continue` and has no tail: `.None => { println(&i); continue; }`.
3. The same two statements directly in a function body's begin block
   (`if(x, { return(i32(1)); }, { return(i32(2)); }); i32(3)`).

## Fix

Not fixed. The regression test is the program above as a `tests/` case: the emitted C has no
`// Failed to transpile` marker and the program prints `9`.

## Re-check, 2026-12-27

The program in today's syntax. It prints `9` twice.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

found :: (fn(xs : &ArrayList(i32)) -> i32)({
  mut(i) := usize(0);
  while(i < xs.len(), {
    x := match(xs.get(i), .Some(r) => Option(i32).Some(r.*), .None => Option(i32).None);
    i = (i + usize(1));
    v := match(
      x,
      .Some(n) => n,
      .None => {
        if(i == usize(1), {
          continue;
        }, {
          return(i32(-1));
        });
        i32(7)
      }
    );
    println(&v);
    return(v);
  });
  i32(0)
});

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(9));
  println(&found(&xs));
});
export(main);
```
