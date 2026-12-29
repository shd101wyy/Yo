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

In safe code the borrow checker enforces what the generator assumed. For a callee that holds `unsafe(...)` nothing
does, and nothing said so in the report. The same assumption was made in other places, and each gave a false `proved`
of its own. `tests/prove-yir/aliases.yo` has seventeen programs that fail at run time, and develop reported sixteen of
them `proved`:

| Programs | What was assumed |
| --- | --- |
| `direct`, `through_another`, `extern`, `closure`, `value`, `global` | a call writes only what its arguments' types reach |
| `shared` | the same, for a place that a `&` in a struct names |
| `drop` | a destructor writes only what the dropped value's type reaches |
| `turns` | the same three at the head of a loop |
| `handed_out` | a `&mut` that a callee returned names a place of its own |
| `seen`, `lent`, `local`, `given` | what a reference that a callee returned points at changes only through that reference |
| `owned`, `owned_local` | the memory in a `Box` changes only through its owner |

`dyn` is the seventeenth: a call through a `Dyn` was already taken to write anything.

## Fix

The rules are in [`PROOF_KERNEL`](../../plans/backlog/PROOF_KERNEL.md) §11.3, "Raw pointers", with the reason for each.
A callee that may write through a raw pointer, itself or in what it calls, may write everything that was ever lent and
all memory that a value owns.

One program stays outside: two references that a function is handed, one of them made from a raw pointer to the other's
place (`tests/prove-yir/promised.yo`). There the author of the `unsafe(...)` broke the promise
`LOAN_FACTS_PASS.raw-pointer-aliasing` (`plans/DECISIONS.tsv`), and the manual says that a proof trusts it.

**Tests:** `tests/prove-yir/aliases.yo` (judged by Z3 in `tests/internal/prove-yir.test.yo`) and
`tests/cli-cases/test-prove-checks-does-not-prove-over-unsafe-code` (net N4: each test fails by a check that is not
proved).
