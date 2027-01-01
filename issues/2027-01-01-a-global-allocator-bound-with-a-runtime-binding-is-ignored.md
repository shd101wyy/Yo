# `global_allocator := v` is accepted and has no effect

**Severity:** S2: the program runs on another heap than the one it names, with no word about it.

- Filed: 2027-01-01, found by the docs sweep while checking the examples of `docs/en-US/EXPLICIT_ALLOCATORS.md`.
- Status: open. Reproduced on the base of the v0.3.0 docs sweep (`5cfecd1a64`), both backends.

```yo
{ println } :: import("std/fmt");
{ GlobalAlloc } :: import("std/heap");
X :: struct(p : ?*void);
impl(
  X,
  GlobalAlloc(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)(.None),
    realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void)(.None),
    free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)(())
  )
);
global_allocator := X(p : .None);
main :: (fn() -> unit)({
  b := Box.new(i32(1));
  println(`${b}`);
});
export(main);
```

It prints `1`: the heap is the C library's. With `global_allocator :: X(p : .None);` the allocator is used, and the program ends with `Box.new: out of memory`. With `:=` and a value that holds an atomic, such as `Debug(System, report_at_exit : true)`, the build ends with E1301 instead (`the constant 0 of type atomic_size_t`).

## Root cause

Only a `::` binding of the root module with this name is looked up. A `:=` one is a module-level variable with an ordinary name.

## Fix direction

An error at the binding when the root module binds `global_allocator` with `:=`, naming `::`. E0961 to E0963 already judge the `::` form.
