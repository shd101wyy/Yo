# A call through a bare generic constructor accepts a value for a `&self` parameter

**Severity:** S3: nothing wrong is computed, and one rule is applied in two ways.

- Filed: 2027-01-01, found by the docs sweep while checking the examples of `docs/en-US/SHARED_OWNERSHIP.md`, where `Rc.clone(a)` was written for `Rc.clone(&a)`.
- Status: open. Reproduced on the base of the v0.3.0 docs sweep (`5cfecd1a64`), both backends.

```yo
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), W(T), g : (fn(self : &Self) -> usize)(usize(1)));
main :: (fn() -> unit)({
  a := W(i32)(v : i32(1));
  _m := W.g(a); // accepted
  _n := W(i32).g(&a); // W(i32).g(a) is E0914
});
export(main);
```

`W(i32).g(a)` is E0914, ``Parameter "self" is a `&` borrow (`self : &T`): lend `a` with `&a` ``. `W.g(a)`, whose type argument is inferred, passes. So `Rc.clone(a)`, `Arc.clone(a)` and `Box.clone(b)` pass too, and std, the docs and the E0901 note use that form.

## Root cause

Not traced. The path that infers the constructor's type arguments does not run the call-site marker check.

## Fix direction

Run the check on that path, with a `yo fix` migration for the bare form. Or decide that an associated call may take a bare handle, and say so in the docs.
