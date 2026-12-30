# The static of a constant names the directory of its project

**Severity:** S3 (the program is right; its C differs between two checkouts and two users)

**Status:** FIXED (v0.2.98).

`COMPILE_TIME.path-free` says that nothing that reaches the C holds a checkout's directory. This program, compiled as `a/main.yo` and as
`b/main.yo` from one directory, each with a `yo.toml` beside it, gave two texts of C:

```yo
{ println } :: import("std/fmt");
TABLE :: Array(i32, 3)(i32(5), i32(7), i32(11));
main :: (fn() -> unit)({
  (mut(i) : usize) = usize(0);
  while(i < usize(3), i = (i + usize(1)), {
    println(TABLE(i));
  });
});
export(main);
```

```diff
-static Array_int32_t_3 __yo_cptr_1028252412836320822 = (Array_int32_t_3){ .data = { 5, 7, 11 } };
+static Array_int32_t_3 __yo_cptr_14407845858109467843 = (Array_int32_t_3){ .data = { 5, 7, 11 } };
```

## Root cause

The static is named by a hash of the constant's key (`constant_object_key`, `src/constant-object.yo`), and the key held `display_module_path`: the
path relative to the working directory, or the whole path when the file lies elsewhere. A fetched package lies in the user's cache, so every
constant of a package was named by the home directory. That is how it was found: the compiler's C, emitted on two machines by one compiler,
differed in the names of 23 tables of `markdown-yo`.

## The fix

The key holds the module's name: the path in its project, `store:/<hash>/…` for a package, `std/…` for std. Test:
`tests/cli-cases/a-constants-static-does-not-name-its-projects-directory`.
