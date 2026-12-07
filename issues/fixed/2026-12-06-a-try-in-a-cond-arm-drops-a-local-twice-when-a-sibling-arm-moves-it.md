# A `try` in a `cond` arm drops a local twice on its error path when a sibling arm moves it

**Severity:** S1 — memory unsafety in generated code: on the error path of a `try` that is the value of
a `cond`/`match` arm, the compiler emits two drops of a local that another arm of the same `cond` moves.
The 27-line program below passes `yo check`, compiles with rc 0 and aborts when run (glibc:
`tcache_thread_shutdown(): unaligned tcache chunk detected`, rc 134, 5 of 5 runs with
`--allocator system` and 5 of 5 with the default; under `--sanitize address`: heap-use-after-free in
`__yo_decr_rc`). In the compiler it is
the path of every parse error through a `(`, `[`, `{` or template group: a stage-1 binary built from
the first E-4d tree answered `yo check main.yo` on an unclosed `{` with rc 139.

**Status: FIXED (2026-12-07).** Fixed by lane v85-tryarm (branch `v0285/fix-try-arm-drop`,
`714d8ca56`): the early-return-only drop now yields to a drop the scope channel releases at the same
exit — one release per value (`## Fix` below).

- Filed: 2026-12-06 by lane v85-e4d (ERRORS_AS_VALUES E-4d). Reproduced with the v0.2.84 seed, so it
  predates E-4d; `try` is what E-4 uses for every failure, which is how it reached the parser. The
  compiler this tree builds has it too: the stage-1 binary of `b2210dac9` (E-4c-2's tip, with this
  tree's `--std-path`) compiles the reproducer to the same two drops (ASan: heap-use-after-free).
- E-4d works around it at its two parser sites by cloning instead of moving (`parse_primary` and
  `parse_primary_end`); the codegen is not changed there. The workaround stays for v0.2.85 (see
  `## Workaround` below).

## Reproducer (`issues/repros/2026-12-06-a-try-in-a-cond-arm-drops-a-local-twice-when-a-sibling-arm-moves-it.yo`)

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

Token :: struct(kind : i32, text : Rc(String));
keep :: (fn(t : Token) -> i32)(t.kind);
g :: (fn(kind : i32) -> Result(i32, String))(.Err(String.from("boom")));
f :: (fn(kind : i32) -> Result(i32, String))({
  tok := Token(kind : kind, text : Rc.new(String.from("x")));
  cond(
    (tok.kind == i32(0)) => .Ok(keep(tok)),
    (tok.kind == i32(1)) => .Ok(try(g(kind))),
    true => .Ok(0)
  )
});
main :: (fn() -> unit)({
  mut(i) := i32(0);
  while(i < i32(3), {
    r := f(i);
    if(r.is_err(), {
      println(String.from("err"));
    }, {
      println(String.from("ok"));
    });
    i = (i + i32(1));
  });
});
export(main);
```

`yo check r.yo` prints `check: r.yo — evaluator OK`.
`yo compile r.yo --optimize 2` exits 0. Running it: the first `try` that fails drops `tok.text`'s cell
twice, so the count is 0 one drop early; the abort comes at exit.

`yo compile r.yo --optimize 2 --sanitize address --allocator system`, `ASAN_OPTIONS=detect_leaks=0`:

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x73cedf5e18a0 at pc 0x5598f32dc5e5 bp 0x739edd7fe630 sp 0x739edd7fe620
READ of size 4 at 0x73cedf5e18a0 thread T1
    #0 0x5598f32dc5e4 in __yo_decr_rc (/tmp/e4d/reprof/r+0x45e4) (BuildId: …)
    #1 0x5598f32dd891 in __yo_user_main (/tmp/e4d/reprof/r+0x5891) (BuildId: …)
    #2 0x5598f32dea29 in __yo_main_thread_entry (/tmp/e4d/reprof/r+0x6a29) (BuildId: …)
    #3 … asan_thread_start …
0x73cedf5e18a0 is located 0 bytes inside of 32-byte region [0x73cedf5e18a0,0x73cedf5e18c0)
freed by thread T1 here:
    #0 0x7aef01d2a3ff in free ../../../../src/libsanitizer/asan/asan_malloc_linux.cpp:51
    #1 0x5598f32dd25c in __yo_decr_rc (/tmp/e4d/reprof/r+0x425c) (BuildId: …)
    #2 0x5598f32dd878 in __yo_user_main (/tmp/e4d/reprof/r+0x5878) (BuildId: …)
    …
SUMMARY: AddressSanitizer: heap-use-after-free (/tmp/e4d/reprof/r+0x45e4) (BuildId: …) in __yo_decr_rc
```

## The emitted C

The `try` arm's error path (`--emit-c`, temp names shortened):

```c
          __yo_t_… _file_…611 = (__yo_t_…){ .tag = __YO_T_…_ERR, .data = { .__yo_v_Err = … } };
          __yo_t_… _file_…612 = _file_…611;
yo_id_4683339436075136311000002(&((__yo_v_tok).__yo_v_text));
          // Drop local variables before early return
yo_id_4683339436075136311000002(&((__yo_v_tok).__yo_v_text));
          return _file_…612;
```

`yo_id_4683339436075136311000002` is the drop of `tok.text`. The same arm's normal path and the
`true` arm each drop it once, after their value.

## Root cause

With `YO_DEBUG_SCOPE_DROPS=1` the seed prints, for this function:

```text
[sd] mod=r.yo var=tok owning=true ty_rc=true mod=false ref=false same=false consumed=true e7=false
[sd-fl] carrier=.Ok(try(g(kind))) target=tok
[sd-fl] carrier=.Ok(0) target=tok
```

The arm that moves `tok` makes the `cond` consume it, so every sibling arm's VALUE carries an
end-of-arm drop of `tok`. A sibling arm whose value holds a `try` generates the `try`'s error path
(the expansion's `return(.Err(e))`) inside that value: the arm's own drop is flushed first (the line
without a comment), then `generate_pending_deferred_drops` (`src/codegen/exprs/return.yo`) emits the
function's pending drops under its comment, and `tok` is on that list too. The emitted-once guard
(`FunctionGenerationContext.emitted_deferred_drop_ids`, `src/codegen/functions/context.yo`) is keyed
by the drop node's id, and the two drops are two nodes; the `already` set in
`generate_pending_deferred_drops` only holds the return expression's own
`deferred_drop_expressions()`. Which of the two emissions is the wrong one is not settled here.

Two observations for whoever fixes it. The first drop is emitted BEFORE the `return`'s pending drops
(the line order above), so it is not the arm block's final flush after a `return` that
`issues/fixed/2026-12-04-a-match-arm-block-ending-in-return-drops-its-bindings-twice.md` removed; and
the trace shows one flush of the carrier `.Ok(try(g(kind)))`, which accounts for the drop after the
arm's value on the normal path. No traced flush writes the first line.

## Controls (the same seed, each with one drop before the `return` and no ASan report)

1. No arm moves `tok` (the `keep(tok)` arm clones instead): clean.
2. The `try` written out by hand in the same position,
   `.Ok({ s := g(kind); match(s, .Ok(v) => v, .Err(e) => return(.Err(e))) })`: clean.
3. The `try` bound by a statement, `{ v := try(g(kind)); .Ok(v) }`: clean.
4. An explicit `return` in the sibling arm, directly or nested in an `if` or a `match`: clean.
5. Only two bare arms (the move arm and `true => .Ok(try(g(kind)))`), or arms written as blocks
   (`if(c, { .Ok(keep(tok)) }, { .Ok(try(g(kind))) })`): clean. With block arms the reproducer needs
   the shape `src/parser.yo`'s `parse_primary_end` had: a block arm that moves the local deep inside
   and a sibling block arm with a statement `x := try(…)` followed by more statements.

## Where a scan finds it

A scan of an emitted `yo.c` for a drop glue called twice on one lvalue before one `return`
(`static inline void yo_id_N(T* __yo_v_self)` definitions and their column-0 calls):

- v0.2.84, the reproducer: 1 site.
- The compiler built from `b2210dac9` (E-4c-2's tip, before E-4d): 13 sites in 6 functions. Four are
  this shape, in code E-4b and E-4c converted: `src/doc-command.yo` (`full`, the directory walk at
  line 159: `.Directory => try(recur(&full, files, io))` beside `files.push(full)`, two functions) and
  `src/context-command.yo` (`value`, the option parse at line 292, two returns). The other nine are
  older and sit in the `if (__yo_effect_escaped)` blocks after a call, the unwind propagation only a
  `throw` reaches and `src/` has none after E-4d (a local listed twice under one comment; a `String`
  temp dropped on both sides of one). None of the thirteen is known to fail: `yo context --doc` answers
  its usage error with rc 2.
- The first E-4d tree (`9e9f2b2e8`): 19 sites — those 13 and 6 in `parse_primary` (4) and
  `parse_primary_end` (2). After the workaround: 0 in `src/parser.yo` emitted alone (6 before).

## Workaround

E-4d's two parser sites (`parse_primary`, `parse_primary_end`) clone instead of moving, and the clones
stay for v0.2.85: the release's compiler binary is built by the v0.2.84 seed, which still emits the
double drop, and beside a moving arm a `try` is now unsafe in the other direction too — in the FINAL
arm it leaks what this issue freed twice
(`issues/fixed/2026-12-07-a-return-nested-in-a-cond-s-final-arm-leaks-the-local-a-sibling-arm-moved.md`).
Once a compiler with this fix builds the tree and that leak is fixed, the clones can go. The regression
test is `tests/try-in-a-cond-arm-drop.test.yo` (the reproducer, the `match` shape, the two block-arm
shapes and the controls); it aborts without ASan too.

## Fix

The wrong emission was the FIRST, uncommented line: the early-return-only drop (M3,
`generate_early_return_only_deferred_drop_expressions`, `src/codegen/exprs/drop-dup.yo`), which runs
before the pending flush and emits no comment. The line under
`// Drop local variables before early return` is the arm's own drop riding the scope channel's pending
list — `cond.yo`'s `_emit_value_arm` feeds it for every `return` inside a keeping arm, and
`UndoneMove.arm_drop`'s doc names it THE release at such a `return`. M3 attaches anyway because `try`
places its expansion's nodes just past the operand's last AST token: a `try` at the END of an arm value
puts its `return` past `_last_token_of(body)`, so the evaluator's before-the-move window covers it.

The fix (`714d8ca56`, codegen only): at a `return`, codegen computes what the scope channel releases
at that exit, and an early-return-only drop of one of those values is not emitted — one release per
value.

- `src/codegen/exprs/return.yo`: `_pending_drops_to_emit` is the selection
  `generate_pending_deferred_drops` made, factored out (the same `already`/`additional_skip`
  environment check and the emitted-once guard over `emitted_deferred_drop_ids`);
  `_drops_released_at_return` returns the return node's own deferred drops plus that selection;
  `generate_return` passes it to the early-return-only emitter on both of its paths (the
  directly-consumed-own-parameter skip is now computed once, before the first flush, so both flushes
  see it).
- `src/codegen/exprs/drop-dup.yo`: `generate_early_return_only_deferred_drop_expressions` takes
  `(released : &Option(ArrayList(AstExpr))) ?= None` and skips a drop whose target Variable is one of
  them (`_releases_a_released_value`; two drops are of one value when the Variable each target atom
  resolves to is one, by name only when a target resolves to no Variable — a later binding of the same
  name is another value). The `break`/`continue` callers are unchanged (the default keeps their
  emission).

## Verification

Branch `v0285/fix-try-arm-drop`, fix commit `714d8ca56`; `src/` and `std/` are byte-identical from that
commit to the branch's final tip (the later commits touch only `tests/`, `issues/` and `plans/`), so
the stage-1 binary the seed built of it (`yo-714d8ca56`) is the final tip's binary. Logs under
`~/Workspace/Yo-wt/v85-tryarm-logs/`.

- The seed (v0.2.84) `yo check ./src --std-path ./std`: rc 0, 271/271 files (`seedcheck-final/`).
- Stage-1 build by the seed (`nix develop … yo build --std-path ./std --cc clang`): rc 0
  (`build-final/`).
- `yo check ./std --std-path ./std` with the binary: rc 1, 196/197 files — the one failure is
  `std/heap/logging.test.yo` (E0610 `push_string`), which the seed fails identically on the file alone:
  pre-existing at the branch's base, not this fix
  (`issues/fixed/2026-12-07-std-heap-logging-test-yo-calls-string-push-string-which-does-not-exist.md`: round A's union
  fixed the file before this row was picked, so the merged tree's `check ./std` is 197/197).
- `yo compile src/main.yo --std-path ./std --emit-c-to … --skip-c-compiler` with the binary: rc 0
  (the compiler's own `yo.c`, three pre-existing unused-variable warnings; `yo-c-after/`).
- The regression file `tests/try-in-a-cond-arm-drop.test.yo`: the seed rc 1 (3 failed / 3 passed, the
  three abort cases exit 256); the fixed binary rc 0, 6/6 (`testfile/before.txt`, `after.txt`).
- The reproducer, compiled by the fixed binary (`--optimize 2 --cc clang`): 5 of 5 plain runs rc 0
  (default allocator; `wrap-gates/`), 3 of 3 with `--allocator system` rc 0, and under
  `--sanitize address --allocator system` rc 0 with `ASAN_OPTIONS=detect_leaks=0` and with
  `detect_leaks=1` (`gates/`). Before the fix, the seed: rc 134 x3 (tcache abort) and ASan
  heap-use-after-free (`repro-seed/`).
- The second shape (`tmp/probes/shape2a.yo`, the `parse_primary_end` shape — a block arm moving the
  local deep inside, a sibling block arm with `x := try(…)` then more statements): with the fixed
  binary plain x3 rc 0, system x3 rc 0, ASan rc 0 both leak modes (`gates/`); the seed rc 134 x3 and
  ASan heap-use-after-free (`shape2-seed/`).
- The scan (a drop glue called twice on one lvalue before one `return`) over the compiler's own
  emitted C: the seed's emit of this tree 19 sites in 6 functions; the fixed binary's emit 15 sites in
  3 functions. The four removed are the four `try`-shape sites "Where a scan finds it" names
  (`src/doc-command.yo` `full` x2, `src/context-command.yo` `value` x2). The fifteen that remain sit in
  `if (__yo_effect_escaped)` unwind-propagation blocks (twelve in `src/types/compatibility.yo`'s
  variance walk, three at funcval-call sites) — the older shape that section already lists, which only
  a `throw` reaches and `src/` has none after E-4d.
- Language files with the fixed binary, one `yo test` call each (`--parallel 1`), all rc 0:
  `try-in-a-cond-arm-drop`, `try`, `errors-as-values-styles`, `contracts-every-return`, `async-await`,
  `error`, `error-ergonomics`, `nested-fn-early-return-drop`, `shadowed-binding-early-return-drop`,
  `loop-body-return-drops`, `short-circuit-drops`, `return-call-clone-arg-drop`, `move-only`, `rc`,
  `match-guards`, `deferred-dup-return-single-eval`. (On the branch's base, the rehearsal preview
  `fdbfc1a77`, `tests/async/fusion.test.yo` fails under the seed, the base's own binary and the fixed
  binary alike — 0 of 25 run, `Failed to infer enum variant type`; the merged tree carries the later
  sweep of that file and passes it, 25/25 with round A's stage 1.)
- The final-arm leak is NOT fixed by this change, as intended: its reproducer still leaks under the
  fixed binary (`gates/leakmin.lsan-run.txt`, LSan rc 1;
  `issues/fixed/2026-12-07-a-return-nested-in-a-cond-s-final-arm-leaks-the-local-a-sibling-arm-moved.md`).
- `yo fmt --check` (the branch's binary) on every `.yo` file the branch created or modified: rc 0.
- `scripts/check-embedded-yo.sh <the branch's binary>`: `EMBEDDED_YO: sites=12 failures=0`, rc 0;
  `scripts/check-issue-refs.sh`: rc 0; `python3 scripts/check-docs.py --checks pack,links,parity`: no
  findings.
