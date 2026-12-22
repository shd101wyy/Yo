# A short circuit drops a binding that a later local is named like: use after free

**Severity:** S1. Safe code frees memory twice, without a contract. The later local is also never dropped.

- Filed 2026-12-22 as "an early return drops the `ensures` binding that a later local of the body is named
  like"; the contract turned out to be one way to reach it.
- Found: `src/kernel/check.yo`, `_reduce_nat` (the C compiler refused the file).
- Status: fixed 2026-12-22 (v0.2.92). Releases v0.2.75, v0.2.80, v0.2.83, v0.2.85, v0.2.90 and v0.2.91 have it;
  earlier ones were not measured.

## The shape

1. A reference binding `x`: a `match` arm (`.Some(x) => …`), `x := &place`, or a contract clause's binding.
2. A `&&` or `||` in its scope whose operand reads `x.*`, and which the generator lowers to an `if` chain.
3. Later, once that scope is closed, a local with the same name `x` that owns something.

The local's drop is emitted right after the short circuit, on the binding. With equal types the program frees a
value it still uses; with different ones the C compiler refuses the file (`incompatible pointer types`). At the
local's own scope end its drop is skipped, so it leaks.

Workaround for v0.2.91 and earlier: give the two variables different names.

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
temporary holding its result. For `x.*` on a reference `x` it is `x`, a variable the operand only reads. The pending
list holds the drops of all locals of the enclosing blocks, declared or not yet, so the later `x` matched.

## Fix

The set holds minted temporaries only (`is_any_temp_variable_name`). Their names are unique, so for them the name is
the identity; the sets that remember which drops were emitted there (`short_circuit_handled_drop_var_names`,
`short_circuit_emitted_drop_targets`) take their members from the same selection.

Test: `tests/same-name-binding-drop.test.yo`. The same change found
`issues/fixed/2026-12-22-an-exit-inside-a-binding-s-initializer-drops-the-pattern-binding-of-the-same-name.md`.
