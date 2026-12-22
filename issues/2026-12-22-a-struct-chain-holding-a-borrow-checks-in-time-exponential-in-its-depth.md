# A chain of structs holding a borrow checks in time exponential in its depth

**Severity:** S3 — `yo check` of a 13-level chain of plain structs with a `&i32` at the bottom takes 199 s, and each level doubles to quadruples it; the same chain over an `i32` takes 10 s at every depth.

**Found:** 2026-12-22, by lane `v92-lookahead`.

## Reproducer

`S0 :: struct(r : &i32);`, `S1 :: struct(v1 : S0);` … `S13 :: struct(v13 : S12);`, then one local per level:

```yo ignore
s0 := S0(r : ys.index(usize(0)));
s1 := S1(v1 : s0);
// …
s13 := S13(v13 : s12);
grow(&mut ys);
println(s13.v13.v12.v11.v10.v9.v8.v7.v6.v5.v4.v3.v2.v1.r);
```

User CPU time of `yo check`, develop `9b0d753442`'s checker:

| levels | `&i32` at the bottom | `i32` at the bottom |
| --- | --- | --- |
| 10 | 12.6 s | 10.7 s |
| 11 | 22.2 s | 10.1 s |
| 12 | 95.0 s | 10.5 s |
| 13 | 199.3 s | 10.1 s |

## Root cause

Not profiled. The growth needs a borrow, so it is in the origin walks over types, which visit a struct's fields once per caller and per level without a memo. `issues/2026-10-23-nested-option-type-check-is-exponential.md` is the same symptom on nested `Option`s without a borrow, where the suspect is the prelude's impls.
