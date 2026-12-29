# A check is reported `proved` over a callee that writes through its own raw pointer, and it fails at run time

**Severity:** S1 (a false "proved"). No program changes today, because a proved check still runs. From
PROOF_KERNEL's step KE it would be erased.

**Found:** 2026-12-29, develop 7aab056336, while writing the loop rule of KY. v0.2.95, the first release with `--report`, has
the same lines in its source; the reproducer was not run on it.

## Reproducer

```yo
{ println } :: import("std/fmt");
Keeper :: struct(_p : *usize);
poke_far :: (fn(k : &Keeper) -> unit)({
  mut(nine) := usize(9);
  unsafe({
    from := addr_of(nine);
    k._p.* = from.*;
  });
});
kept_far :: (fn(k : &Keeper, y : &mut usize, ensures(r == usize(1))) -> (r : usize))({
  y.* = usize(1);
  poke_far(k);
  y.*
});
main :: (fn() -> unit)({
  mut(z) := usize(0);
  k := unsafe(Keeper(_p : addr_of(z)));
  println(`${kept_far(&k, &mut z)}`);
});
export(main);
```

`yo check <file> --report` says:

```text
kept_far: ensures: proved
```

and the compiled program ends with

```text
ensures failed: r == usize(1) (at through-shared.yo:22:56)
```

## Root cause

`src/verifier/yir/gen.yo` does not enter `poke_far`, because its body takes an address. For a call that it does not
enter it forgets what the ARGUMENTS reach (`hand_over`, `reach_of` in `value.yo`). A raw pointer that is a field
of a named type counts as that type's own business and reaches nothing. So `y.*` keeps its value over the call.

The program's `unsafe(...)` lets a raw pointer and a `&mut` name one place. Whether that breaks a rule is written
nowhere: [`LLVM_BACKEND`](../plans/backlog/LLVM_BACKEND.md) LB-D8 says that the rule `unsafe` code must keep gets a
row of its own before `noalias` is written. In safe code the borrow checker enforces what the generator assumes. For a callee that holds
`unsafe(...)` nothing does, and nothing said so in the report.

The head of a loop (`_static_reach`) and a `drop` with glue use the same assumption.

## Fix

A callee that may write through a raw pointer, itself or in what it calls, may write everything that was ever lent. The
generator must forget all of it at such a call, at such a drop, and at the head of a loop that has one. When the
rule for `unsafe` code is decided, and something enforces it, this can be taken back in part.
