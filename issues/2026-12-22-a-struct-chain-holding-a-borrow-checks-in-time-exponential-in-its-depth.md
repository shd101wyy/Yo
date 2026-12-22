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

Profiled on the 13-level chain (develop `21176debac`'s checker with flat `parents`, `issues/fixed/2026-12-22-the-origin-walks-stop-at-a-fixed-depth-and-drop-the-loans-below-it.md`): half of the time is `local_borrow_info_of`, which walks the whole borrow registry (`g_local_borrows`) and copies each entry it looks at, and the entry copies it makes. So the registry itself grows with each level: `s13 := S13(v13 : s12)` registers one entry per root of `s12`, and `s12`'s roots are the places of all the entries `s12` registered. Which two roots double was not traced.

The flat `parents` did not change it: 12 levels take 176 s of user time with them and 167 s without.

`issues/2026-10-23-nested-option-type-check-is-exponential.md` is the same symptom on nested `Option`s without a borrow.
