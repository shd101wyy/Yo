# A `return` nested in a `cond`/`match`'s final arm leaks the local a sibling arm moved

**Severity:** S1 — a leak of the local on every call that takes that exit (the precedent:
`issues/fixed/2026-10-23-an-exit-in-a-nested-branchs-other-arm-skips-the-drop-of-a-local-the-branch-moves.md`).
When one arm of a `cond`/`match` moves a local of the enclosing function and the FINAL arm's value holds a
`return` (a `try(...)` is one), that exit drops nothing: the local and what it owns are never released.

**Status: FIXED (2026-12-08)** by lane v86-bugs (branch `v0286/fix-final-arm-return-leak`): the
keeping arm's own drop reaches every `return` inside the arm, final or not (`## Fix` below).

- Filed: 2026-12-07 by lane v85-tryarm. Found with the v0.2.84 seed while fixing
  `issues/fixed/2026-12-06-a-try-in-a-cond-arm-drops-a-local-twice-when-a-sibling-arm-moves-it.md`, which is the
  opposite defect (two drops instead of none) in the other arms of the same `cond`. Status at filing: open. The root cause
  is not isolated (see "What is not known"); no fix is claimed.

## Reproducer (`issues/repros/2026-12-07-a-return-nested-in-a-cond-s-final-arm-leaks-the-local-a-sibling-arm-moved.yo`)

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

Token :: struct(kind : i32, text : Rc(String));
keep :: (fn(t : Token) -> i32)(t.kind);
f :: (fn(kind : i32) -> Result(i32, String))({
  tok := Token(kind : kind, text : Rc.new(String.from("x")));
  cond(
    (tok.kind == i32(0)) => .Ok(keep(tok)),
    true => .Ok(try(g(kind)))
  )
});
g :: (fn(kind : i32) -> Result(i32, String))(.Err(String.from("boom")));
main :: (fn() -> unit)({
  r := f(i32(1));
  if(r.is_err(), {
    println(String.from("err"));
  }, {
    println(String.from("ok"));
  });
});
export(main);
```

It is the double-drop issue's reproducer with its middle arm removed, so that the `try` sits in the final
`true` arm. `yo check` passes. Under the sanitizers the run's only complaint is LeakSanitizer's report.

`yo compile <reproducer> --optimize 2 --sanitize address --allocator system`, run once (LeakSanitizer on),
v0.2.84, rc 1:

```text
==1720038==ERROR: LeakSanitizer: detected memory leaks

Direct leak of 32 byte(s) in 1 object(s) allocated from:
    #0 0x754c28f2b60f in malloc ../../../../src/libsanitizer/asan/asan_malloc_linux.cpp:67
    #1 0x606f2e5b3386 in __yo_user_main (/home/yiyiwang/Workspace/Yo-wt/v85-tryarm-logs/leak-seed/leak-min.asan+0x4386) (BuildId: 5f533dd04e7ccf934ee11aed58439d48f3372075)
    #2 0x606f2e5b4c19 in __yo_main_thread_entry (/home/yiyiwang/Workspace/Yo-wt/v85-tryarm-logs/leak-seed/leak-min.asan+0x5c19) (BuildId: 5f533dd04e7ccf934ee11aed58439d48f3372075)
    #3 0x754c28e63a80 in asan_thread_start ../../../../src/libsanitizer/asan/asan_interceptors.cpp:246
    #4 0x754c280a3db9  (/usr/lib/x86_64-linux-gnu/libc.so.6+0xa3db9) (BuildId: 9851d79b1f32e900a27f8d0a68e29d750303f0c6)

Indirect leak of 1 byte(s) in 1 object(s) allocated from:
    #0 0x754c28f2b60f in malloc ../../../../src/libsanitizer/asan/asan_malloc_linux.cpp:67
    #1 0x606f2e5b23bc in __yo_fs_17464936163043592768.isra.0 (/home/yiyiwang/Workspace/Yo-wt/v85-tryarm-logs/leak-seed/leak-min.asan+0x33bc) (BuildId: 5f533dd04e7ccf934ee11aed58439d48f3372075)
    #2 0x606f2e5b31ff in __yo_user_main (/home/yiyiwang/Workspace/Yo-wt/v85-tryarm-logs/leak-seed/leak-min.asan+0x41ff) (BuildId: 5f533dd04e7ccf934ee11aed58439d48f3372075)
    #3 0x606f2e5b4c19 in __yo_main_thread_entry (/home/yiyiwang/Workspace/Yo-wt/v85-tryarm-logs/leak-seed/leak-min.asan+0x5c19) (BuildId: 5f533dd04e7ccf934ee11aed58439d48f3372075)
    #4 0x754c28e63a80 in asan_thread_start ../../../../src/libsanitizer/asan/asan_interceptors.cpp:246
    #5 0x754c280a3db9  (/usr/lib/x86_64-linux-gnu/libc.so.6+0xa3db9) (BuildId: 9851d79b1f32e900a27f8d0a68e29d750303f0c6)

SUMMARY: AddressSanitizer: 33 byte(s) leaked in 2 allocation(s).
```

## The emitted C

The final arm, with the `try`'s error path (`--emit-c`, generated names shortened with `…`); the function is
`f`:

```c
  else {
    int32_t _file_…;
    { // begin block
      __yo_effect_escaped = 0;
      __yo_t_… _file_… = yo_id_…((int32_t)(__yo_v_kind));
      if (__yo_effect_escaped) {
        return (__yo_t_…){0};
      }
      __yo_t_… __yo_try_s_0 = _file_…;
      int32_t _file_…;
      {
        if (!((__yo_try_s_0).tag == __YO_T_16587687713910487851_OK)) goto __yo_m371865_0_a0;
        int32_t __yo_try_v_0 = __yo_try_s_0.data.__yo_v_Ok.__yo_v_value;
        _file_… = __yo_try_v_0;
        goto __yo_m371865_0_end;
      }
      __yo_m371865_0_a0: ;
      {
        __yo_t_… __yo_try_e_0 = __yo_try_s_0.data.__yo_v_Err.__yo_v_error;
        __yo_t_… _file_… = (__yo_t_…){ .tag = __YO_T_16587687713910487851_ERR, .data = { .__yo_v_Err = { .__yo_v_error = __yo_try_e_0 } } };
        __yo_t_… _file_… = _file_…;
        return _file_…;
        goto __yo_m371865_0_end;
      }
      __yo_m371865_0_end: ;
      _file_… = _file_…;
    } // end begin block
    __yo_t_… _file_… = (__yo_t_…){ .tag = __YO_T_16587687713910487851_OK, .data = { .__yo_v_Ok = { .__yo_v_value = _file_… } } };
yo_id_…(&((__yo_v_tok).__yo_v_text));
    _file_… = _file_…;
  }
  return _file_…;
```

`yo_id_…(&((__yo_v_tok).__yo_v_text));` is the arm's own drop of `tok.text`. It is emitted once, at the arm's
normal end; the `return _file_…;` inside the arm emits no drop from any channel. In the double-drop issue's
reproducer, where a third arm follows this one, the same `return` has two.

## What is known

Each program below was compiled with the v0.2.84 seed (`--sanitize address --allocator system`,
LeakSanitizer on) and run once. `tok` is as in the reproducer and `g` always fails; the first arm is
`(tok.kind == i32(0)) => .Ok(keep(tok))` in a `cond` or `0 => .Ok(keep(tok))` in a `match`.

| The final arm | Leaked |
| --- | --- |
| `true => .Ok(try(g(kind)))` (the reproducer, called once) | 33 bytes in 2 allocations |
| `_ => .Ok(try(g(kind)))` in a `match` | 66 bytes in 4 allocations |
| `true => .Ok(try(g(tok.kind)))` (the `try`'s operand reads the local) | 66 bytes in 4 allocations |
| `true => .Ok({ s := g(kind); match(s, .Ok(v) => v, .Err(e) => return(.Err(e))) })` (the `return` written by hand) | 66 bytes in 4 allocations |
| `true => { v := try(g(kind)); .Ok(v) }` (a block arm, the `try` bound by a statement) | nothing |
| `true => return(.Err(String.from("boom")))` (the final arm IS the exit) | nothing |

The last five call `f` three times (`kind` 0, 1, 2): two exits leak, twice 33 bytes in 2 allocations.

So the leak is not specific to `try`: a `return` NESTED in the final arm's value leaks, in a bare arm and in a
block that a call wraps. The same nested `return` in an arm that is not the last one has the arm's own drop
from the scope channel's pending list (that is the double-drop issue's shape).

## What is not known

Which of the drop channels at a `return` should release `tok` here, and why none does. The arm's own drop
reaches a nested `return` through the scope channel's pending list when a LATER arm exists, and does not when
the arm is the final one; whether the final arm's drop never reaches that list, or the evaluator's early-return
pass treats the final arm differently, was not read from the code.

Until it is fixed, a `try` (or any nested `return`) in a final `true`/`_` arm beside an arm that moves a local
is not safe to write: in another arm it freed the local twice
(`issues/fixed/2026-12-06-a-try-in-a-cond-arm-drops-a-local-twice-when-a-sibling-arm-moves-it.md`), in the
final one it leaks it.

## Root cause

Both questions above have one answer: the scope channel's pending list does carry the arm's own drop
to the nested `return` (`cond.yo`'s `_emit_value_arm` feeds it for the final arm as for any other),
and codegen's pending flush threw it away. `_keep_pending_drop` (`src/codegen/exprs/return.yo`) asks
`_variable_moved_before_cleanup_point` whether `tok` is moved at the exit, and that reads `tok`'s
`consumed_at_token`. The join that elaborates the arms' drops (`_drop_in_arms_that_keep`, and the
"Case 3" join in `src/evaluator/utils.yo`) marks `tok` moved "where the branch ends": the branch's
LAST token, `_last_token_of(cond)`, which is the last atom in the `cond`, not its closing parenthesis.
In a final arm whose value holds the `return`, that atom is inside the `return` (`e` in
`return(.Err(e))`), or before it (a `try` places its expansion's `return` just past its operand's
last token, `kind` + 4). The exit's last token is then at or after the "move", the drop was judged
already released, and the exit released nothing. In a non-final arm the branch's last token is in a
later arm, after the exit: that is why only the final arm leaked, and why `.Ok(try(g(kind)) + i32(0))`
(an atom after the `try`) did not.

## Fix

The drops `_drop_in_arms_that_keep` adds to a keeping arm are marked (`mark_arm_keep_drop` /
`is_arm_keep_drop`, `src/expr-info.yo`, beside the `FnOnce` capture-drop marker). Such a drop is on
the pending list only while its arm is generated, so the exit asking about it is inside the arm, where
the value is still owned. For a marked drop, `_variable_moved_before_cleanup_point` does not count a
move recorded at the branch's end (`variable_consumed_at_branch_end`, `src/env.yo`: the
`consumed_at_token` is the join's `arm_move_end`); a move the flow log kept inside the arm
(`variable_moved_at_cleanup_point`) still counts. Nothing else changes: the early-return-only drop
already yields to a drop this channel releases (#2330), so the exit releases `tok` once.

The parser clones of E-4d (`parse_primary`, `parse_primary_end`) can go once a seed carries this fix
and #2330's.

## Verification

Branch `v0286/fix-final-arm-return-leak`, rebased on develop `e02b4b9b1` (fix commit `cb6da4fd2` before the
rebase). Stage 1 of the rebased head built by the v0.2.85 seed (`nix develop … yo build --std-path ./std
--cc clang`, rc 0). Logs under `~/Workspace/Yo-wt/v86-bugs-logs/r-fix1/` (the same gate on `81e9bd694` with
the v0.2.84 seed, all green, under `fix1/`).

- The reproducer, compiled by the stage 1 (`--optimize 2 --sanitize address --allocator system`,
  LeakSanitizer on): prints `err`, rc 0, no report; plain `--optimize 2`: rc 0. The v0.2.84 seed: 33 bytes
  leaked in 2 allocations.
- `tests/try-in-a-cond-arm-drop.test.yo` with the stage 1: 9 passed. With the v0.2.84 seed: the two new
  final-arm tests fail (`the final arm's try: dropped once`: the drop counter reads 0), beside the three
  #2330 tests that seed predates; the new controls (a block arm binding the `try`, a final arm that is the
  exit) pass.
- Stage 1 `yo check ./src --std-path ./std`: 270/270; `yo check ./std --std-path ./std`: 197/197;
  `yo compile src/main.yo --std-path ./std --skip-c-compiler`: rc 0 (three pre-existing unused-variable
  warnings, none in a changed file). Seed (v0.2.85) `yo check ./src --std-path ./std`: 270/270.
- Language files with the stage 1, one `yo test` call each, all rc 0: `try`, `errors-as-values-styles`,
  `contracts-every-return`, `error`, `error-ergonomics`, `nested-fn-early-return-drop`,
  `shadowed-binding-early-return-drop`, `loop-body-return-drops`, `short-circuit-drops`,
  `return-call-clone-arg-drop`, `move-only` (99), `match-guards`, `deferred-dup-return-single-eval`,
  `closure-capture-cond-arm`, `closure-capture-conditional-move`, `destructuring-consumes`, `rc` (168),
  `async-await` (301).
- `tests/internal/expr-info.test.yo` 23 passed, `tests/internal/binding.test.yo` 7 passed (stage 1).
- `yo fmt --check` with the stage 1 on every changed `.yo` and `.md` file: rc 0;
  `scripts/check-issue-refs.sh`: rc 0; `scripts/check-embedded-yo.sh <stage 1>`: sites=12 failures=0.

Rebased again on develop `0635d07a0` (after E-5b deleted the `unwind` paths in `return.yo`; the
pending-drop flush this fix changes, `_keep_pending_drop`, is still what `generate_return` runs), with a
stage 1 of this branch merged with `v0286/fix-lambda-member-ensures` and
`v0286/fix-literal-nested-runtime-field` (a local merge, clean): `yo check ./src` 269/269, `./std`
197/197, `yo compile src/main.yo --skip-c-compiler` rc 0, seed `yo check ./src` 269/269;
`try-in-a-cond-arm-drop` 9 passed and the 18 files above all rc 0 (`async-await` 294 after E-5b);
`tests/internal/expr-info.test.yo` 23, `binding.test.yo` 7 passed; the reproducer and its `+ i32(0)`
variant clean under ASan; fmt, issue refs and embedded programs (12 sites, 0 failures) clean.
