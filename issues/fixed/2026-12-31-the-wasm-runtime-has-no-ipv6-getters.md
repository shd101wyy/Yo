# The wasm runtime has no `__yo_sockaddr_in6_get_port` and no `__yo_sockaddr_in6_get_addr`

**Severity:** S3 — a wasm program that names `get_port_in6` or `get_addr_in6` of `std/sys/tcp` passes `check` and fails in the C compiler. Sockets do nothing on wasm (their other helpers are stubs), so no working program is lost.

**Status:** fixed (v0.2.99). Test: `tests/cli-cases/ipv6-address-helpers-on-wasm`. **Found:** 2026-12-31, when emcc read the C of every function
of `std` that has a value of its own. v0.2.96
has the fault.

## Repro

```yo
{ get_port_in6 } :: import("std/sys/tcp");
{ malloc } :: import("std/libc/stdlib");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  p := unsafe(malloc(usize(32))).unwrap();
  _port := unsafe(get_port_in6((*u8)(p)));
  println("done");
});
export(main);
```

It compiles on Linux. `yo compile --target wasm32-unknown-emscripten` and
`--target wasm32-wasip1` end in

```text
error: call to undeclared function '__yo_sockaddr_in6_get_port'; ISO C99 and later do not support implicit function declarations
```

## Root cause

`std/sys/externs.yo` declares both helpers for every target. The Linux, macOS and
Windows runtimes define them; the stubs in
`src/codegen/async/runtime-io-wasm.yo` end at `__yo_sockaddr_in6_set_port`.

## Fix

The stubs stand beside the others, `__yo_sockaddr_in6_set_addr` too, which `std` declares and does not call.
