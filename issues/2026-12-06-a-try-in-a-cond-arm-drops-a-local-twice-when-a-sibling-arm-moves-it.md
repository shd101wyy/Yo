# A `try` in a `cond` arm drops a local twice on its error path when a sibling arm moves it

**Severity:** S1 — memory unsafety in generated code: on the error path of a `try` that is the value of
a `cond`/`match` arm, the compiler emits two drops of a local that another arm of the same `cond` moves.
The 27-line program below passes `yo check`, compiles with rc 0 and aborts when run (glibc:
`tcache_thread_shutdown(): unaligned tcache chunk detected`, rc 134, 5 of 5 runs with
`--allocator system` and 5 of 5 with the default; under `--sanitize address`: heap-use-after-free in
`__yo_decr_rc`). In the compiler it is
the path of every parse error through a `(`, `[`, `{` or template group: a stage-1 binary built from
the first E-4d tree answered `yo check main.yo` on an unclosed `{` with rc 139.

- Filed: 2026-12-06 by lane v85-e4d (ERRORS_AS_VALUES E-4d). Reproduced with the v0.2.84 seed, so it
  predates E-4d; `try` is what E-4 uses for every failure, which is how it reached the parser. The
  compiler this tree builds has it too: the stage-1 binary of `b2210dac9` (E-4c-2's tip, with this
  tree's `--std-path`) compiles the reproducer to the same two drops (ASan: heap-use-after-free). Status:
  open.
- E-4d works around it at its two parser sites by cloning instead of moving (`parse_primary` and
  `parse_primary_end`); the codegen is not changed there.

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

Not fixed here. The regression test once it is: the reproducer as a `tests/` case; it aborts without ASan
too. Until then a `try` that is the value of an arm is safe only when no sibling arm moves a local of
the enclosing function (or the `try` is bound by a statement first).
