# Applying a plain struct to an origin reports E0901 with the help `derive(Origin, Copy, Clone)`

**Severity:** S3 — a wrong program is rejected, with a diagnostic that names the wrong fault and a repair that cannot work. No accepted program is affected.

- Filed: 2026-11-29, found while probing the coroutine design ([`plans/backlog/COROUTINES.md`](../plans/backlog/COROUTINES.md) §7; VERDICTS-98 probe `v_d`).
- Status: open.
- Seen on: the v0.2.80 seed and a develop-built binary (`yo 0.2.80`), 2026-11-29, with the same text.
- No duplicate: no doc under `issues/` names `derive(Origin`.

## Reproducer

`issues/repros/2026-11-29-a-plain-struct-applied-to-an-origin-reports-origin-as-move-only.yo`. `Keep` is a plain struct, not a constructor over an origin, and a signature applies it to one:

```yo ignore
Keep :: struct(kept : Option(&i64));

put_free :: (fn(generic(p : Origin), dst : &mut Keep(p), v : &(i64, p)) -> unit)({
  dst.kept = .Some(v);
});
```

## Output

```text
error[E0901]: use of moved value: cannot copy `p`, whose type `Origin` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed (a `&T` parameter or a `match`/`for` binding), and a borrow cannot give the value away. Take the parameter by value (`x : T`, without `&`) to own it.
   --> 2026-11-29-a-plain-struct-applied-to-an-origin-reports-origin-as-move-only.yo:12:54
   |
12 | put_free :: (fn(generic(p : Origin), dst : &mut Keep(p), v : &(i64, p)) -> unit)({
   |                                                      ^
help: `p` has type `Origin`, which is neither `Copy` nor `Clone`, so it is move-only (plans/VALUES_BY_DEFAULT.md decision 36): give the type `derive(Origin, Copy, Clone)` to copy it implicitly, or move it (`sink(p)`).
help: run `yo explain E0901` for more information
```

## Expected

An error at `Keep(p)` that says what is wrong: `Keep` is a struct type, not a type constructor, so it takes no argument. The repair is to declare the origin, `Keep :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(kept : Option(&(i64, p))));`, or to drop the argument.

## Root cause (first pass)

`Keep(p)` with `Keep` a struct type is read as a call of the struct's constructor with `p` as a value argument, and the move checker runs on that argument before anything rejects the call's shape. An origin is not a value, so "move-only", `derive(Origin, Copy, Clone)` and `sink(p)` are all beside the point. The check that a type applied in a type position is a constructor has to come first, and the move checker should not judge a `generic(p : Origin)` name at all.

## Test

The test lands with the fix: a cli golden for the reproducer's diagnostic.
