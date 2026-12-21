# A run-time `ensures` drops the temporaries of a short-circuit right operand twice

**Severity:** S1 — a valid program with a run-time `ensures` of the form `ensures(r == (a && f(&g(&h(k)))))` frees memory twice. The owning temporaries that the `&&`'s right operand makes are each dropped twice in the emitted check. With an `Rc` temporary, the double decrement frees the payload while it is still reachable, and the program reads freed memory. Under mimalloc this shows as a corrupt page queue: a hang or SIGSEGV in `_mi_thread_done` at thread exit.

**Found:** 2026-12-21, by lane `v91-k1`. K1's `local_shared_borrow_of_holder` (`src/evaluator/utils.yo`) stated its `ensures` in this shape. The compiler's own double drop corrupted its heap on every `check` that stored into a cell through a local `&` borrow (`issues/fixed/2026-12-20-yo-check-hangs-in-mimalloc-thread-teardown-on-a-layout-dependent-input.md`). Reproduces with the v0.2.90 seed, so it is on develop.

## Reproducer

`issues/repros/2026-12-21-ensures-short-circuit-double-drop.yo`:

```yo
{ println } :: import("std/fmt");
_Box :: struct(n : i32);
_mk :: (fn(k : &i32) -> Rc(_Box))(Rc.new(_Box(n : k.*)));
_wrap :: (fn(b : &Rc(_Box)) -> Rc(_Box))(Rc.clone(b));
_small :: (fn(b : &Rc(_Box)) -> bool)(b.*.*.n < i32(5));
_pred :: (
  fn(
    k : &i32,
    ensures(r == ((k.* > i32(0)) && !_small(&_wrap(&_mk(k)))))
  ) -> (r : bool)
)(
  (k.* > i32(0)) && !_small(&_wrap(&_mk(k)))
);
main :: (fn() -> unit)({
  mut(n) := usize(0);
  mut(i) := i32(0);
  while(i < i32(20), {
    if(_pred(&i), {
      n = (n + usize(1));
    });
    i = (i + i32(1));
  });
  println(`${n}`);
});
export(main);
```

```text
$ yo compile issues/repros/2026-12-21-ensures-short-circuit-double-drop.yo --sanitize address --optimize 1 --cc clang -o r && ./r
==841909==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff65e0030 at pc 0x5555556cff17 bp 0x7bfff3ffebf0 sp 0x7bfff3ffebe8
```

The same run with v0.2.90 (the seed) and with K1's stage 1 gives the same error. Variants that run clean:
- The same `ensures` without the `&&`: `ensures(r == !_small(&_wrap(&_mk(k))))`.
- The same test written as a `cond`: `ensures(r == cond((k.* > i32(0)) => !_small(&_wrap(&_mk(k))), true => false))`.
- The function body: its own `&&` drops each temporary once.

## Where

The emitted C of `local_shared_borrow_of_holder` (ASan stage 1, `src/main-system.yo`) shows the run-time check block. Inside the `if` that guards the `&&`'s right operand, the two `TypeValue` temporaries (`variable_slot_type(v)`, `t_slot_pointee(...)`) are each dropped twice:

```c
__yo_sc_local_shared_borrow_of_holder_r3c97_n0 = (!(_file____home_temp_80831375207576897295));
yo_id_4683339436075136311000970(&(_file____home_temp_86058882296181314585));
yo_id_4683339436075136311000970(&(_file____home_temp_74226180049096581005));
yo_id_4683339436075136311000970(&(_file____home_temp_86058882296181314585));
yo_id_4683339436075136311000970(&(_file____home_temp_74226...
```

The body's emission of the same `&&`, just above in the same function, drops each temporary once.

## Root cause

Not yet traced in the code. `_emit_drops_for_conditional_branch` (`src/codegen/exprs/and-or.yo`) emits a branch's temporary drops from two sources: the pending deferred drops, and the node's own list. Its emitted-targets set (`_mark_sc_target_emitted`) and the handled set should keep the second source from emitting a target that the first already dropped. In the contract's emission that dedupe does not hold. The likely cause is that the `ensures` is emitted with its own generation state (the emitted-targets set, `short_circuit_root_node` or the pending list), so both sources see the targets as fresh. The next step is to emit the reproducer's C (`--emit-c --skip-c-compiler`) and trace which two calls write the duplicated lines.

## Workaround in K1

`local_shared_borrow_of_holder` states its `ensures` as a `cond`, and a comment cites this issue. The K1 rows `k1-cycle-pos`, `k1-cycle-reset-pos` and `k1-cycle-reset-live` were crashing or hanging in `check`; they are the regression check for the workaround. A test for this issue (the reproducer under ASan) lands with the codegen fix.
