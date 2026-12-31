# A record destructure `{ a, b } := page` after an `io.await` in an async body writes C locals; its reads use the frame slots, which stay zero

**Severity:** S1 — silently wrong values (zeroed fields) in a valid program, no diagnostic.

Found by the ASYNC_GENERATORS AG-0b eval kit (2026-12-16): the reference hand-written `Stream` for the
`pages` task destructured an awaited `Page(rows, more)` with `{ rows, more } := page;` and read an empty
list and `false`. The same destructure written as a tuple `(x, y) := (page.a, page.b)` or as two
`:=` bindings from the fields works.

## Reproducer

`issues/repros/2026-12-16-a-record-destructure-after-an-await-in-an-async-body.yo` (seed v0.2.89 and the
v0.2.90 integration tree alike):

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
Pair :: struct(a : i32, b : bool);
run :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    page := Pair(a : i32(7), b : true);
    { a, b } := page;
    println(`a ${a} b ${b}`);
    a
  })
);
main :: (fn(io : Io) -> unit)({
  io.await(run(io));
});
export(main);
```

```bash
yo compile issues/repros/2026-12-16-a-record-destructure-after-an-await-in-an-async-body.yo --std-path ./std -o tmp/r && tmp/r
```

## Verbatim output

```text
a 0 b false
```

Expected `a 7 b true`. With the `io.await(yield_now(io));` line removed the body is no state machine and the
program prints `a 7 b true`. A move-only `Page(rows : ArrayList(i32), more : bool)` awaited from another
future shows the same (`rows 0 more false`), and the frame's `rows` slot is then dropped as if it held a value.

## Root cause

In the emitted C of the async body the destructure declares fresh locals, and the reads render the frame
slots (`--emit-c`):

```c
int32_t __yo_v_a = __yo_v_page.__yo_v_a; // Destructuring a
bool __yo_v_b = __yo_v_page.__yo_v_b; // Destructuring b
...
yo_id_...(sm->var_a_14374668760829442511 /* a */, ... sm->var_b_14374674258387583566 /* b */ ...)
```

`_emit_destructurings` (`src/codegen/exprs/init-assignment.yo`) is meant to write a name's task slot when it has
one (`_sm_binding_slot(_binding_atom_key(pattern, name), bind_env, ...)`; its comment names the tuple case
`(n, from) := got` after an await in `tests/net/udp.test.yo`). For a brace pattern `{ a, b }` that lookup
returns `.None`, so `get_variable_type_string` declares a C local. Not narrowed further: whether the
key (`_binding_atom_key` walks only `.Atom` and `.FnCall` nodes) or the scope record the slot is looked up in
differs for the record pattern.

## Root cause, narrowed (2026-12-16)

The key is right; the scope record is wrong. `YO_SCOPE_RELEASE=off` prints `a 7 b true`, and
`YO_SCOPE_RELEASE=shadow` reports the lookup (`mismatch=2`, `[scope-release-sample] key=… name=a truth=1
rec=0`).

- **The pattern.** The parser writes the shorthand `{ a, b }` as `_(a : a, b : b)`, with ONE atom node as
  both the label and the bound name of each pair (`parse_curly_bracket_expr`, `src/parser.yo`).
  `_binding_atom_key` finds that node. An explicit `{ a : a, b : b }` has two nodes and works.
- **Two infos on one id.** The destructurer (`handle_member_destructuring`,
  `src/evaluator/exprs/destructuring-assignment.yo`, branch 2) records an info for the label and another
  for the rename. Here both land on the same id, so the body's release log holds that id twice. Then it
  notes the binding: `scope_release_note_binding(id, env, "a")`.
- **The release.** `scope_release_body` (`src/expr-info.yo`) walks the log. The first info of the id
  took the note (`g_scope_bound.remove(&id)`) and recorded `a` as the id's inner variable. The second info
  of the same id then replaced the id's records (`_scope_take_inner(id)`, "this release replaces the
  earlier records"). It found no note, so the new record had no `a`.
- **Codegen.** `_sm_binding_slot` → `sm_slot_of` → `scope_variables(key, husk, "a")` answered from the
  husk (the body's entry env), where `a` does not exist. So the destructure declared a C local, while
  every read resolved `a` through its own atom's `source_variable` and rendered the slot.

### A second cause in `gen` and `coro` bodies

With the release fixed, a `coro` body still printed `a 0 b false`, even with `YO_SCOPE_RELEASE=off` and
even for an explicit `{ a : a }`. In a `gen` body, plain-value names stayed C locals of the step too.

The live walk (`compute_cross_boundary_variables`, `src/codegen/async/state-machine.yo`) handled a `:=`
by declaring the pattern's first argument as the one bound name. A shorthand `{ a, b }` (`_(a : a, …)`)
has no name there, and a tuple `(a, b)` names only its first element. The other names were never
declared.

A yield-only body's walk is `precise`. In it, every atom's result temp is noted (`_lv_note_temp`), and
a read atom carries its own name as `variable_name`. The field decision found no declared variable for
`a`, took the "temp" named `a`, whose range ends at the read, and gave `a` no frame field. An `io.async`
body's walk is not precise, so an undeclared name kept its field.

A move-only part (`{ rows, more }`) escaped this through its scope-end drop. Plain values did not: a
`gen` read a dead C local (garbage, or the old bytes by chance), and a `coro` read zeroes.

Shapes checked against the seed and a pre-fix tree binary:

| Shape | Before |
| --- | --- |
| `{ a, b } := p` after an await (the reproducer) | `a 0 b false` |
| `{ a, b } := p` before the first await, read after it | wrong (`-1`: `b` read `false`) |
| `{ a, b } := p` in a `while` body with an await | wrong on every iteration |
| `{ rows, more } := page` of an awaited move-only record | wrong |
| `{ a, b } := p` or `{ a : a, b : b } := p` in a `coro` body across its `yield` | `a 0 b false` (both causes) |
| `{ rows, more } := page` in a `gen` body across a `yield` | rows lost (uninitialized local) |
| `{ a, b } := p` of plain values in a `gen` body across a `yield` | dead C local (the live walk) |
| tuple `(a, b) := t`, rename `{ a : x }`, explicit `{ a : a }` | correct (two nodes) |
| `match` arm `.Some(p)`, `.Rect({ width, height })`, nested `.Some(Pair(a, b))` across an await | correct (match notes its own binding atoms) |

## Fix

Two changes.

**The release.** `scope_release_body` (`src/expr-info.yo`) reads an id's binding note without taking it
(`g_scope_bound.get`), so every info of that id released in the pass answers it. It removes the notes it
used once the pass ends. Two infos for one id are both released with the bound variable, and the
destructure finds the task slot or frame field.

The fix is in the release, not in the destructurer. A binding note belongs to an id, and nothing stops
another binder from logging one id twice in a body.

**The live walk.** The `:=` arm declares every name of the node's runtime destructurings, each resolved at
its binding atom. The emitter and the walk share that lookup, `pattern_binding_atom_key`
(`src/codegen/async/state-machine-naming.yo`, formerly `_binding_atom_key` in
`init-assignment.yo`).

## Regression test

- `tests/async-await.test.yo`, four cases before section 11: a shorthand record destructure after an
  await, before an await, in a loop body, and of an awaited move-only record.
- `tests/coroutines.test.yo`: "a shorthand record destructure in a coro body is read after the yield".
- `tests/generators.test.yo`: "a shorthand record destructure in a gen body is read after the next
  yield" (a move-only part) and "a shorthand record destructure of plain values in a gen body is read
  after the next yield". The second steps another generator in between, so the dead local's stack bytes
  are overwritten. It fails on a build with only the release fix.

All seven fail on a pre-fix tree binary and pass after both changes. The coroutine case was checked as an extract,
because the pre-fix binary did not compile the filtered `coroutines.test.yo` batch even unmodified.

The async cases sit before the file's first swallowed def-time trial. Placed at the end of the file, they
passed before the fix, because no body after that trial is released
(`issues/fixed/2026-12-16-a-swallowed-error-in-a-function-body-turns-off-the-scope-release-for-the-rest-of-the-module.md`).
