# A link written `Self` in a struct over an origin gets two C types

**Severity:** S2 — a right program passes `yo check` and its C does not compile. `--backend llvm` runs it.

**Still there** (2026-12-31, yo-b1d): the C does not compile; `--backend llvm` prints `1`.

Found 2026-12-31 with a compiler of the v0.2.99 branch (e298e7ce56), Linux x86_64, clang. It was named beside
`issues/fixed/2026-12-25-a-reference-field-read-through-a-recursive-link-of-an-origin-constructor-emits-invalid-c.md`, which is about another fault.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
L :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(a : &(String, p), next : Option(Box(Self))));
main :: (fn() -> unit)({
  x := String.from("x");
  y := String.from("yy");
  f := L((x, y))(a : &x, next : .None);
  g := L((x, y))(a : &y, next : .Some(Box.new(f)));
  println(match(&g.next, .Some(k) => k.*.*.a.*.len(), .None => usize(0)));
});
export(main);
```

```text
error: incompatible pointer types assigning to '__yo_t_3291998440402827785' (aka 'struct __yo_t_16204808390418902036_struct *') from '__yo_t_15818572825432184194' (aka 'struct __yo_t_7919752169690605437_struct *') [-Werror,-Wincompatible-pointer-types]
```

With `--backend llvm` it prints `1`. A field that is no reference does not change it: with `a : i32` and `b : &(String, p)`, and `a` read, the C fails the same way. The link written `Box(L(p))` compiles.

## Root cause

Not traced. The two C types are two `Box`es of one struct: one holds the instance the program names, the other what `Self` stood for while the struct was built. `issues/fixed/2026-12-19-an-origin-parameterized-recursive-enum-with-a-reference-payload-gets-two-c-types.md` is the enum's twin, repaired in `type_key` (`src/types/type-key.yo`).
