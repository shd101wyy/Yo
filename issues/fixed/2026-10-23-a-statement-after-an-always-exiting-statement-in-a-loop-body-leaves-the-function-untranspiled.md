# A statement after an always-exiting statement in a loop body leaves the function untranspiled

**Severity:** S2 — a loop body that has a statement after one that always
exits (`cond(k => break, true => break); i = (i + 1);`, or
`cond(true => break); …`) makes the enclosing function's body untranspilable:
the C build fails, or, depending on how the body is reached, the program
builds and aborts with `yo: FATAL: reached yo_id_…, whose body failed to
transpile` when the function is called. The workaround is to delete the dead
statements. The same dead statement in an `io.async` body fails the C build,
and a borrowed-element `for(&mut xs, x => { …; return(v); })` aborts even with
the `return` last (both below).

**Status:** FIXED (2026-12-08) by lane v86-bugs (branch `v0286/fix-dead-statement-after-exit`):
codegen generates a block's statements up to the first one that always exits (`## Fix` below).

**Found:** 2026-10-23, in the adversarial review of
`issues/fixed/2026-10-22-a-cond-with-a-compile-time-condition-returns-a-borrowed-handle-without-a-dup.md`.
The v0.2.68 seed and develop `265faa941` both have it. `yo check` reports
nothing.

## Reproducer

`issues/repros/2026-10-23-a-statement-after-an-always-exiting-statement-in-a-loop-body-leaves-the-function-untranspiled.yo`:

```yo
{ println } :: import("std/fmt");
v1 :: (fn(k : bool) -> i32)({
  mut(i) := i32(0);
  while(i < i32(3), {
    cond(
      k => break,
      true => break
    );
    i = (i + i32(1));
  });
  i
});
main :: (fn() -> unit)({
  println(v1(true));
});
export(main);
```

```text
error: call to 'yo_id_…' declared with 'error' attribute: yo: the body of yo_id_… failed to transpile — its definition-time evaluation failed and was swallowed (run yo check with YO_DEBUG_SWALLOW=1); this call would abort at runtime
```

With `cond(true => break)` in place of the runtime `cond`, the same program
builds and aborts at the call. With the always-exiting statement LAST in a
`while` body, both spellings are correct.

### A `for(&mut xs, …)` body fails with the exiting statement last

`issues/repros/2026-10-23-a-statement-after-an-always-exiting-statement-in-a-loop-body-leaves-the-function-untranspiled-for-body.yo`
(found in the second review round): `for(&mut xs, x => { v := x; return(v); })`
builds and aborts with `yo: FATAL: reached yo_id_…, whose body failed to
transpile` (rc 134), although the `return` is the body's last statement. The
collapsed `cond(true => return(v))` and the same loop over an `ArrayList(i32)`
fail the same way; a runtime `cond(k => return(v), true => ())` and an index
loop `for(xs.indices(), i => { return(xs(i)); })` are correct. The
borrowed-element `for` is a macro whose expansion most likely places its
cursor advance AFTER the user's body, so the user's last statement is not the
expanded body's last: the same dead statement after an exit.

### The `io.async` body twin

`issues/repros/2026-10-23-a-statement-after-an-always-exiting-statement-in-a-loop-body-leaves-the-function-untranspiled-async-tail.yo`:
an `io.async` body with a statement after a `cond` whose arms all return
(`cond(k => return(q), true => return(q)); R(n : i32(0))`, after an await)
fails at C compile time, with no loop involved:

```text
error: expected expression
```

after `sm->result = // Failed to transpile R(n : i32(0));`. A collapsed
`cond(true => return(x)); R(n : i32(0))` after an await fails the same way
(`assigning to … from incompatible type 'void'`). The state-machine tail
emitter generates the unevaluated dead tail as the body's result.

## Analysis

The evaluator's `begin` loop (`src/evaluator/exprs/begin.yo`, "If this
expression carries control flow, it becomes the last expression") stops at a
statement that always exits and leaves the statements after it unevaluated.
The codegen `begin` emitter (`src/codegen/exprs/begin.yo`) mirrors that stop
only in its EXPRESSION form (a block with a result temp). The STATEMENT form
emits every statement. If the loop body takes that form (not yet confirmed),
it generates the unevaluated `i = (i + 1)`, which has no `ExprInfo`, and the
function gets the untranspiled-body stub. The likely fix is to give the statement form the same
stop (at a statement with no `ExprInfo` or one whose `control_flow` is set);
it needs the dup/drop emit-diff gate because every statement-form block goes
through that loop. The stop must also cover a macro-expanded `for(&mut …)`
body (the statements the expansion adds after the user's body) and the async
state-machine tail emitter (`src/codegen/async/`), which must stop at an
always-exiting statement the same way. The fix's tests cover all three
repros.

## Also seen (2026-12-04, lane v84-e4b, ERRORS_AS_VALUES E-4b)

The same stop, in a match arm: `yo fix --errors-as-values` turned the two
`e.exn.throw(...)` branches of an `if` in `src/resolver.yo`'s `choose_ref`
arm into `return(.Err(...))`, leaving the dead `ChosenRef.DefaultBranch`
after the `if` statement. `yo check ./src` passed; the stage-1 C build
failed inside the `io.async` state machine:

```text
yo.c:2201465:35: error: initializing '__yo_t_10799556986149790657' (aka 'struct __yo_t_10799556986149790657_struct') with an expression of incompatible type 'void'
 2201465 |       __yo_t_10799556986149790657 __yo_arm_5 = // Failed to transpile (ChosenRef.DefaultBranch);
```

A synchronous reproducer (v0.2.83: `yo check` OK, `yo compile` fails with
"the body of yo_id_… failed to transpile"; deleting `Pick.A` compiles and
prints `positive`):

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
Pick :: enum(A, B(n : i32));
choose :: (fn(x : i32) -> Result(Pick, String))({
  p := match(
    if(x > i32(5), Option(i32).Some(x), Option(i32).None),
    .Some(n) => Pick.B(n : n),
    .None => {
      if(x > i32(0), {
        return(.Err(String.from("positive")));
      }, {
        return(.Err(String.from("not positive")));
      });
      Pick.A
    }
  );
  .Ok(p)
});
main :: (fn() -> unit)({
  match(choose(i32(1)), .Ok(_) => println("ok"), .Err(m) => println(&m));
});
export(main);
```

E-4b binds the error once and returns it (`src/resolver.yo`); the compiler
defect stays open here.

## Fix

The analysis held: the evaluator's `begin` loop stops at a statement whose `control_flow` is set
and leaves the rest untyped, and codegen generated them. On develop `81e9bd694` four emitters did:
a `while` body (`generate_loop_body`, `src/codegen/exprs/while-loop.yo`), a statement-form block
(`generate_begin`, `src/codegen/exprs/begin.yo`), a `match` arm block (`generate_case_body`,
`src/codegen/exprs/match.yo`: its statement loop stopped, but the arm's final expression was
generated anyway, which is the E-4b shape) and an `io.async` body
(`src/codegen/async/state-machine.yo`: `*__yo_res = // Failed to transpile i32(0);`). The
borrowed-element `for(&mut xs, …)` shape no longer reproduces: RM-1 made `for` a builtin form (a
`return` last in its body compiles and returns), so it needs nothing here. The function body, the
expression-form block and the `cond` arm already stopped.

`live_block_statements` (`src/codegen/functions/context.yo`) cuts a block's statements after the
first one whose ExprInfo carries control flow. The four emitters, and the fused-wrapper statement
emitters in `src/codegen/exprs/async.yo`, generate only those: the C is that of the block with the
dead statements deleted, the workaround this doc names.

The test is `tests/dead-statement-after-exit.test.yo`: a `while` body (a runtime `cond` whose arms
both break, a compile-time `cond(true => break)`, an `if` whose branches both `continue`), a
statement block, the E-4b `match` arm and an `io.async` body after an await.

## Verification

Rebased on develop `e02b4b9b1`; stage 1 of the head built by the v0.2.85 seed (`--cc clang`, rc 0).

- `tests/dead-statement-after-exit.test.yo`: 4 passed (stage 1); the v0.2.85 seed fails all 4 (the
  batch does not compile).
- The `while`, `match` arm and `io.async` reproducers under `--sanitize address --allocator system`:
  correct output, no report.
- Stage 1 `yo check ./src --std-path ./std` 270/270, `yo check ./std --std-path ./std` 197/197,
  `yo compile src/main.yo --skip-c-compiler` rc 0; seed `yo check ./src --std-path ./std` 270/270.
- 22 language files on loop bodies, blocks, match arms and async bodies, one call each, all rc 0
  (`basic` 60, `match-nested` 29, `try-in-a-cond-arm-drop` 6, `move-only` 99, `async/fusion` 25,
  `async/sm-shapes-1..4` 33/33/33/34, `async-await` 301, …).
- `tests/internal/match-binding-shadow.test.yo` 3, `codegen-param-slots.test.yo` 4,
  `state-machine-naming.test.yo` 4 passed; `compile.test.yo` exceeded the 40-minute compile limit
  on the loaded box (not run).
- Tree `yo fmt --check`, `scripts/check-issue-refs.sh`, `scripts/check-embedded-yo.sh` (12 sites,
  0 failures).

Rebased again on develop `e0cb42dac` (after E-5b and AFA-7; one conflict, the statement form of
`begin.yo`, where E-5b deleted the `consumed_var_pending_drops` save: its side kept, plus the
`live_block_statements` cut; AFA-7 adds no block emitter that walks statements). Stage 1 of the
rebased head: `yo check ./src` 269/269, `./std` 197/197, `yo compile src/main.yo --skip-c-compiler`
rc 0, seed `yo check ./src` 269/269; the 22 language files above all rc 0 (`dead-statement-after-exit`
4, `async/sm-shapes-1..4`, `async-await` 294); `tests/internal/match-binding-shadow` 3,
`codegen-param-slots` 4, `state-machine-naming` 4 and `compile` 6 passed; the `while`, `match` arm and
`io.async` reproducers clean under ASan; fmt, issue refs and embedded programs (12 sites, 0 failures)
clean.
