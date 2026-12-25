# A shared reference to a large struct copies the struct at every call

**Severity:** S3 — a method that reads through `self : &Self` of a struct with 17 fields costs a copy of all of
them at each call; the kernel spends about a fifth of its time on it. No program computes a wrong value.

## What happens

`name : &T` reaches C by value unless the borrow may outlive the call (decision 34,
`.github/instructions/c-codegen.instructions.md`, "`&T` parameters"). For `Store` (`src/kernel/store.yo`: ten lists, six
hash chains and a count, several hundred bytes) that is a `memcpy` for each term that is read:

```yo ignore
term : (fn(self : &Self, i : u32, ensures(r.kind <= T_BYTES)) -> (r : Term))(self._terms(usize(i))),
```

```c
static inline Term term(Store self, uint32_t i) { … }
/* `spine(st : &Store, t)`, which itself got `st` by value: */
Term n = term(st, f);   /* copies the Store */
```

`static inline` does not help: the contract check makes `term` too large for clang to inline at `-O2`.

## Measured

`sample` over 20 s of `yo check ./std --report` on the Mac mini (2026-12-26, f8bf218fbe), in the phase that proves the
checks: `_platform_memmove` has 2,530 of about 14,000 samples. Its callers are the kernel's readers of terms
(`whnf`, `instantiate`, `spine`).

## Direction

Pass `T *` when `T` is larger than a few words and the callee cannot be given an alias that writes it, which the
loan rules already forbid for a `&T`. `fn_param_is_ptr_borrow` (`src/types/utils.yo`) is the one place that decides. The
printer over YIR has the same rule to write down, so the change belongs with it.
