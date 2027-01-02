# The tree checker refuses two right programs that the loans pass accepts

**Severity:** S3 (right programs are refused)

**Found:** 2027-01-02 by the borrow reader, on af7f3143c6 (the sum of v0.2.100). With `YO_BORROW_FACTS=pass` both are accepted; by default both
checkers decide, and the tree checker refuses them. v0.2.99 refuses both with the same messages.

## A closure that lends what a captured reference points to

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
lend :: (fn(a : &String) -> Impl(Fn() -> &String))({ a }() => &a.*);
main :: (fn() -> unit)({
  s := `one`;
  f := lend(&s);
  println(f());
});
export(main);
```

```text
error[E0912]: A projection yields a place reached from one of its `&`/`&mut` parameters, and `a` is a local: its storage ends with the call.
 --> clos.yo:3:65
```

`a` is a captured `&String`. The closure holds the reference, and the place it lends is the caller's `s`. The pass refuses the wrong
twin, where `s` is declared in a block that ends before `f()`, with E0911.

## A parameter's origin named by a later parameter

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
keep :: (fn(a : &String, l : &mut ArrayList(&(String, a))) -> unit)(l.push(a));
Holder :: struct(f : (fn(a : &String, l : &mut ArrayList(&(String, a))) -> unit));
main :: (fn() -> unit)({
  s := `one`;
  h := Holder(f : keep);
  mut(l) := ArrayList(&String).new();
  (h.f)(&s, &mut l);
  for(&l, x => println(x.*));
});
export(main);
```

```text
error[E0923]: `a` carries the origin of `a`, outside `a`: the origin `a` is fixed to `a` by `l`, and an origin reached through a `&mut` pointee or under an `UnsafeCell` is invariant: widening it would let that argument hold a reference past this call.
 --> store.yo:4:76
```

The type of `l` says that its elements borrow from `a`, and `a` is what is pushed.

## Direction

Nothing to repair in the tree checker: both end when it is removed (`plans/backlog/LOAN_FACTS_PASS.md` §8.5). Its removal should turn these
programs into tests that are accepted.

## What to write instead

For the first, the closure gives an owned value (`a.clone()`). For the second, one declared origin in both slots:
`fn(generic(p : Origin), a : &(String, p), l : &mut ArrayList(&(String, p))) -> unit`.
