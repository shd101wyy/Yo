# A name that an `ensures` binds in a `match` and a local of the body share gives invalid C

**Severity:** S2

**Status:** fixed in v0.2.98 by the new printer; the old one went in v0.2.99. Test: `tests/c-of-lowered-bodies.test.yo`.

The `ensures` binds `ps` to a borrow of the payload, and the body has an owned local `ps`. At a `return` (or a `try`) after
that local is declared, the call `_small(ps)` in the clause is emitted for a parameter that is passed by value. `yo check`
accepts the program and the C compiler refuses it. v0.2.95 and v0.2.96 do the same.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
_small :: (fn(ps : &ArrayList(i32)) -> bool)(ps.iter().all(p => (p.* > i32(0))));
build :: (fn(n : i32, ensures(match(&r, .Some(ps) => _small(ps), .None => true))) -> (r : Option(ArrayList(i32))))({
  mut(ps) := ArrayList(i32).new();
  if(n > i32(5), {
    return(.None);
  });
  ps.push(n);
  .Some(ps)
});
main :: (fn() -> unit)({
  println(build(i32(4)).is_some());
  println(build(i32(9)).is_some());
});
export(main);
```

```
error: passing '__yo_t_…_struct *' to parameter of incompatible type '__yo_t_…_struct'; dereference with *
  __yo_t_… __yo_v_ps_s0 = …&(__yo_contract_ret_e0.data.__yo_v_Some.…);
  bool … = yo_id_…(__yo_v_ps_s0);
```

With another name for the local, or for the binding, the program compiles and runs.

## Root cause

Not found. The clause is evaluated again at each exit, in the environment of the exit. The binding of the `match` there has a slot
of its own in the C (`__yo_v_ps_s0`), but the instance of `_small` that the call names was chosen for an argument of the local's
type, `ArrayList(i32)` and not `&ArrayList(i32)`.

## What to write instead

Give the binding in the clause a name that no local of the body has.
