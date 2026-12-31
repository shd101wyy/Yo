# A `cond` of reference fields inside a variant is invalid C

**Severity:** S2: a right program passes `yo check` and its C does not compile.

**Status:** FIXED in v0.2.99.

Found 2026-12-27 on the tree of the v0.2.95 cut. v0.2.94 gives the same errors.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: struct(r : &i32);
main :: (fn() -> unit)({
  a := i32(1);
  b := i32(2);
  k := H(r : &a);
  j := H(r : &b);
  o := Option(&i32).Some(cond((b == i32(1)) => k.r, true => j.r));
  match(o, .Some(r) => println(r), .None => ());
});
export(main);
```

`yo check` exits 0. `yo compile --cc clang` (the file name is shortened):

```text
x.bin.c:2517:45: error: incompatible integer to pointer conversion assigning to 'const int32_t *' (aka 'const int *') from 'int32_t' (aka 'int'); take the address with & [-Wint-conversion]
yo: error: compile: C compiler failed (exit 1)
```

The line is `<temp> = (*((int32_t*)__yo_v_k.__yo_v_r));`, and the other arm's line, for `j.r`, has the same error.

## Root cause

Not found. The C shows each arm reading the value the field refers to into a temporary that has the pointer type.

Without the variant, `r := cond(… => k.r, true => j.r)` is refused (E0926 at `println(r)`).

## What to write until then

Assign in each arm:

```yo
{ println } :: import("std/fmt");
H :: struct(r : &i32);
main :: (fn() -> unit)({
  a := i32(1);
  b := i32(2);
  k := H(r : &a);
  j := H(r : &b);
  (mut(o) : Option(&i32)) = .None;
  cond(
    (b == i32(1)) => {
      o = .Some(k.r);
    },
    true => {
      o = .Some(j.r);
    }
  );
  match(o, .Some(r) => println(r), .None => ());
});
export(main);
```

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a cond and a match of reference fields inside a variant".
