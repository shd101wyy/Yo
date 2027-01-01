# `--proved-checks erase` stops at a program without checks of its own

**Severity:** S3

**Fixed** (v0.2.99), before any release offered `erase`. Test: `none.yo` in `tests/cli-cases/compile-erases-proved-checks`.

```yo
N :: i32(3);
export(N);
```

```
$ yo compile none.yo --proved-checks erase --skip-c-compiler
requires failed: proved.len() == (bodies.all).len() (at src/verifier/erasable.yo:76:104)
```

It was found with raylib-yo, whose root module is bindings alone.

## Root cause

`erasable_checks` asks for one list of proved places for each lowered body. `prove_checks` returned `no_proofs()`, whose
lists are empty, when no body of the program itself had to be proved, while the bodies of the standard library were
there. `prove_checks` now makes the lists first and says so in an `ensures`.
