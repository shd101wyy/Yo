# A shared reborrow of a `&mut` reference field is E0601 in a struct field or a variant payload

**Severity:** S2: a valid program is refused.

**Still there** (2026-12-31, yo-b1d, C backend and `--backend llvm`). The program is `repros/2026-12-23-a-shared-reborrow-of-a-mut-reference-field-is-e0601-in-a-struct-field.yo` (E0601).

- Filed: 2026-12-23, by lane `v0293/mut-reborrow`, on a build of develop `2f247cc007`.
- Status: open.

## Reproducer

```yo ignore
W :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(m : &mut(L, p)));
S :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(m : &(L, p)));
view :: (fn(generic(q : Origin), x : &W(q)) -> S(x))(S(x)(m : &x.m.*));
```

```text
error[E0601]: Incompatible types for field "m":
- Expected: &L
- Given  : &mut L
```

`y.* = .Some(&x.m.*)` into an `Option(&L)` is E0601 for "value" the same way. `S(x)(m : &x.*.*)` through `x : &mut &mut(L)` is accepted, and so is a place below the field, `&x.m.f`.

## Root cause

Not traced. `x.m.*` is rewritten to the field node `x.m`, whose recorded reference type is the field's own `&mut L`, and the `&` written over it does not appear in the type the slot compares.
