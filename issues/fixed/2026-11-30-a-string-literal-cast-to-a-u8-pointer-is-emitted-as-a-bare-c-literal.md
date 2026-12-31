# A string literal cast to `*u8` is emitted as a bare C literal

**Severity:** S3: the C is warned about but correct. `p != (*u8)("")` compiles to `p != ""`, which clang flags twice
(`-Wstring-compare`, `-Wcompare-distinct-pointer-types`). The comparison means what the Yo says: the literal's address
is never `p`'s.

**Fixed (2026-12-31):** the C is `(uint8_t*)""` and clang gives no warning for it; the repairing commit was not identified. Pinned in `tests/str.test.yo`.

Filed 2026-11-30 by S3b-`str` PR B (lane s3b-b). The warning predates that PR: `tests/str.test.yo` line 23 has it on
develop.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  s := String.from("hi");
  match(
    s.ptr(),
    .Some(p) => println(`${(p != (*u8)("")).to_string()}`),
    .None => ()
  );
});
export(main);
```

`yo compile tmp/fixme.yo --emit-c --skip-c-compiler` emits:

```c
fn_yo_id_2801252523644674421000000((__yo_v_p != ""));
```

In `tests/str.test.yo`'s batch, clang prints:

```text
warning: result of comparison against a string literal is unspecified (use an explicit string comparison function instead) [-Wstring-compare]
 9180 |               if ((__yo_v_p != "")) {
warning: comparison of distinct pointer types ('uint8_t *' (aka 'unsigned char *') and 'char *') [-Wcompare-distinct-pointer-types]
```

## Root cause

The conversion of a comptime string literal to a `*u8` emits the literal's C spelling, `""`, which has the type
`char *`. It does not emit a `(uint8_t*)` cast, so a pointer comparison sees a `char *` operand. The exact codegen site
is not pinned down yet.

## Fix

Emit `((uint8_t*)"…")` for a string literal converted to `*u8`. The test that goes with the fix compiles
`tests/str.test.yo`'s line-23 comparison with `-Werror=compare-distinct-pointer-types` and checks it builds clean.
