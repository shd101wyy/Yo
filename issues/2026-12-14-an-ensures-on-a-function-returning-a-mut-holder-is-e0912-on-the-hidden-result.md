# An `ensures` on a function returning a `&mut`-holding value is E0912 on the hidden `__yo_contract_ret_0`

**Severity:** S2. A valid program is rejected, and the diagnostic names a compiler-synthesized binding the program never wrote.

Found 2026-12-14 by the coordinator while probing the second reader's F1 on `v0289/g15b` (`5c66fb965`). It reproduces on the
released v0.2.88 seed and on g15b's stage 1. Without the `ensures` clause the same function checks clean.

## Reproducer

`issues/repros/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912/main.yo`:

```yo
Writer :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(i32, p)));
f :: (fn(buf : &mut i32, ensures(buf.* == i32(5))) -> Writer(buf))({
  buf.* = i32(5);
  Writer(buf)(r : buf)
});
drain :: (fn(generic(p : Origin), w : Writer(p), ensures(true)) -> unit)({
  w.r.* = i32(-1);
});
export(Writer, f, drain);
```

`yo check` (v0.2.88):

```text
error[E0912]: Cannot return the local borrow `__yo_contract_ret_0`: it borrows `buf` with `&mut` and is second-class, so it may not cross the function boundary (no return, store, escaping capture or spawn).
  --> main.yo:2:68
help: read the value out first — copy it into an owned local (`v := __yo_contract_ret_0;`) and return that, or return the value of an operation on it (`return((__yo_contract_ret_0 + i32(0)))` for a scalar)
```

## Root cause (to confirm)

The contract wrapper binds the body's result to the hidden `__yo_contract_ret_0` to check `ensures` against it and then
returns that binding. For a result that carries a `&mut` origin the binding is a second-class local borrow (E0912), so the
return of the wrapper's own temporary is judged as a user's return of a local borrow. The wrapper's binding should carry the
result's declared origin (`Writer(buf)`), as the unwrapped body's tail does; the help text should never offer the hidden name.

## Test

A cli case with the reproducer: `yo check` rc 0 (and `yo compile` + run prints nothing and exits 0).
