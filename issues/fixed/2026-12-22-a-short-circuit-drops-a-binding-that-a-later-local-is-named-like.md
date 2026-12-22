# A short circuit drops a binding that a later local is named like: use after free

**Severity:** S1. Safe code frees memory twice, reads a value it has dropped, or never drops one. No contract and no
reused name is needed.

- Filed 2026-12-22 as "an early return drops the `ensures` binding that a later local of the body is named
  like"; the contract turned out to be one way to reach it.
- Found: `src/kernel/check.yo`, `_reduce_nat` (the C compiler refused the file).
- Status: fixed 2026-12-22 (v0.2.92). Releases v0.2.75, v0.2.80, v0.2.83, v0.2.85, v0.2.90 and v0.2.91 have it;
  earlier ones were not measured.

## The shapes

**A borrowed capture, one variable, no reused name.** An operand that runs a closure capturing `{ &name }` dropped
`name` inside that operand. A later use read the dropped value (`capture.yo` prints an empty name; ASan is silent,
because `drop` leaves the `String` empty). When the operand was skipped, `name` leaked.

**A reused name.**

1. A reference binding `x`: a `match` arm (`.Some(x) => …`), `x := &place`, or a contract clause's binding.
2. A `&&` or `||` in its scope whose operand reads `x.*`, and which the generator lowers to an `if` chain.
3. Later, once that scope is closed, a local with the same name `x` that owns something.

The local's drop is emitted right after the short circuit, on the binding. With equal types the program frees a
value it still uses; with different ones the C compiler refuses the file (`incompatible pointer types`). At the
local's own scope end its drop is skipped, so it leaks.

**Another function.** The generator remembers the names it dropped this way in one set for the whole compile, and a
scope end that finds its local's name there skips the drop. A name left over from one function made a local of that
name in a later function leak, with no short circuit in it.

Workarounds for v0.2.91 and earlier: for a capture, evaluate the closure call into a local of its own before the `&&`
or `||`; for a reused name, give the two variables different names. Neither one stops the leak a leftover name causes
in another function.

## Reproducers

`issues/repros/2026-12-22-a-short-circuit-drops-a-binding-that-a-later-local-is-named-like/match.yo`:

```yo
f :: (fn(q : &Result(Box(u32), u32), a : u32) -> bool)({
  c := match(q, .Ok(x) => ((x.*.* == u32(9)) || (a > u32(0))), .Err(_) => true);
  x := Box(u32).new(a);
  println(`${x.*}`);
  c
});
```

```text
$ yo compile match.yo --optimize 1 --sanitize address -o m && ./m
ERROR: AddressSanitizer: heap-use-after-free
```

`capture.yo`:

```yo
g :: (fn(cell : &RefCell(u32), a : bool) -> bool)({
  name := String.from("a name long enough to live on the heap");
  b := (
    a && !cell.with({ &name }(v) => (usize(v.*) == name.*.len()))
  );
  println(`name: ${name}`);
  b
});
```

`block.yo` is the same with a borrow in a block (the C does not compile). `ensures.yo` is the program first filed:
the clause of a run-time `ensures` binds `x`, an early `return` stands before the body's `x := …`, and the result
being returned is freed.

The emitted C (v0.2.91), inside the `case` that binds `x`:

```c
uint32_t* __yo_v_x = &(__yo_contract_ret_14.data.__yo_v_Ok.__yo_v_value);
bool __yo_sc_n0 = true;
if (!(…(*__yo_v_x)… == (9U))) { __yo_sc_n0 = ((__yo_v_a) > (0U)); }
yo_id_4683339436075136311000000(&((*__yo_v_x)));   // the drop of the later local `x`
```

## Root cause

`src/codegen/exprs/and-or.yo`. After an operand, `_emit_drops_for_conditional_branch` emits the pending drops of the
temporaries the operand created, so that they do not outlive its branch. It selects them by name, from the set
`_collect_created_var_names_from_expr` builds out of every node's `ExprInfo.variable_name`. For a call that is the
temporary holding its result. For `x.*` on a reference `x` it is `x`, a variable the operand only reads, and so it is for a captured `&x`. The pending
list holds the drops of all locals of the enclosing blocks, declared or not yet, so the later `x` matched.

## Where the compiler was hit

The compiler's own C, emitted from one tree by the compiler before the fix and by the fixed one: two functions of
`src/codegen/exprs/drop-dup.yo` never dropped their local `cn`, a `String` (`has_pending_emittable_drop` and
`generate_early_return_only_deferred_drop_expressions`). A leak, no early drop. The rest of that comparison is
another change's (the deleted operation cells) and the empty-slot drops of
`issues/fixed/2026-12-22-an-exit-inside-a-binding-s-initializer-drops-the-pattern-binding-of-the-same-name.md`. std
was compared only as far as the compiler uses it.

## Fix

The set holds minted temporaries only (`is_any_temp_variable_name`). Their names are unique, so for them the name is
the identity; the sets that remember which drops were emitted there (`short_circuit_handled_drop_var_names`,
`short_circuit_emitted_drop_targets`) take their members from the same selection.

Test: `tests/same-name-binding-drop.test.yo`. The same change found
`issues/fixed/2026-12-22-an-exit-inside-a-binding-s-initializer-drops-the-pattern-binding-of-the-same-name.md`.
