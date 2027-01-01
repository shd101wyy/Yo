# Yo and WebAssembly

This page is about compiling Yo to WebAssembly: a program for the browser, Node.js or a WASI
runtime, and a library that JavaScript calls. Most of it is about the library: what the exported
functions look like, who owns which memory, how the npm package is laid out, and how the
JavaScript and TypeScript wrappers talk to the module.

The examples run with Emscripten 4.0.12, Node.js 24 and wasmtime 38.

## Setup

For WebAssembly, Yo writes C, and [Emscripten](https://emscripten.org/) compiles it. Install
Emscripten first, for both targets below:

```bash
# https://emscripten.org/docs/getting_started/downloads.html
$ git clone https://github.com/emscripten-core/emsdk.git
$ cd emsdk
$ ./emsdk install latest
$ ./emsdk activate latest
$ source ./emsdk_env.sh
```

Then compile a program and run it with Node.js:

```bash
$ yo compile main.yo --target wasm32-unknown-emscripten --optimize 2 -o app
$ node app.js
```

This writes `app.js` (the code that loads the module), `app.wasm` (the module) and `app.html` (a page that
runs it). For a browser, add `--emcc-environment web`, and open `app.html` through a web server, for
example `python3 -m http.server`: a browser does not load a module from a `file://` page.

## Choosing a target

| Target | Command | Output | Runs under |
| --- | --- | --- | --- |
| `wasm32-unknown-emscripten`, program | `yo compile src/main.yo --target wasm32-unknown-emscripten -o app` | `app.html` + `app.js` + `app.wasm` | `node app.js`, or a browser |
| `wasm32-unknown-emscripten`, library | the same with `-o api.js` and `--cflags '-sMODULARIZE=1 ...'` ([below](#building-the-module)) | `api.js` + `api.wasm` | JavaScript that imports it |
| `wasm32-wasip1` | `yo compile src/main.yo --target wasm32-wasip1 -o app.wasm` | `app.wasm` | `wasmtime app.wasm` |

`--cc emcc` without a `--target` means `wasm32-unknown-emscripten`. Use that target for a library that
JavaScript calls, and WASI for a program of its own, with a `main`.

In `build.yo`, the target is the field `target` of an executable ([BUILD_SYSTEM.md](./BUILD_SYSTEM.md)).

### What works where

| | `wasm32-unknown-emscripten` | `wasm32-wasip1` |
| --- | --- | --- |
| `io.async`, `io.spawn`, `sleep`, channels | yes | yes |
| standard input and output | yes | yes |
| files | the real ones in Node.js; in a browser, files in memory | no: `ENOSYS` |
| threads | yes, as Web Workers | no: the closure runs at once, on the calling thread |
| sockets, DNS, HTTP, processes | no: `ENOSYS` | no: `ENOSYS` |

- An operation that is missing fails with an error, as any other I/O error
  ([STD_SYS_MODULE.md](./STD_SYS_MODULE.md#webassembly) has the few that stop a WASI program from starting).
- A browser allows threads only on a page that is
  [cross-origin isolated](https://developer.mozilla.org/en-US/docs/Web/API/Window/crossOriginIsolated). On both
  targets, `available_parallelism()` is 1.
- The memory of a program is 16 MiB and does not grow, so a program with much data or many threads runs out of
  it. With Emscripten, `--cflags '-sALLOW_MEMORY_GROWTH=1'` lets it grow. On both targets,
  `--cflags '-sINITIAL_MEMORY=64MB'` gives it more from the start.
- A program has a stack of 1 MiB, and so has each thread it starts. `--cflags "-sSTACK_SIZE=<bytes>"` changes the
  size. The stack is part of the module's memory.

## The API boundary

### Exported functions

A WebAssembly module talks to JavaScript through plain C functions. Yo's `&str`,
`String`, `ArrayList` and every other managed type stay inside the module: the
boundary carries only integers, floats and raw pointers.

- **`export(...)` every function JavaScript calls.** An exported function keeps
  its own name in the generated C, so `-sEXPORTED_FUNCTIONS=_transform` finds
  it. A function you forget to export gets a mangled name, and the link fails
  with `wasm-ld: error: symbol exported via --export not found: transform`.
- **A library needs no `main`.** Export the API functions and nothing else.
- **A raw pointer parameter is an ordinary parameter type**, and every
  dereference or pointer offset sits inside `unsafe(...)`
  ([MEMORY_SAFETY.md](./MEMORY_SAFETY.md)).

On `wasm32` the parameter types map to C, and from there to JavaScript numbers,
like this:

| Yo | C | JavaScript |
| --- | --- | --- |
| `i32`, `u32` | `int32_t`, `uint32_t` | `number` |
| `usize` | `size_t` (4 bytes on wasm32) | `number` |
| `*u8`, `*usize` | `uint8_t*`, `size_t*` | `number`, a byte offset into `HEAPU8` |
| `?*u8` | `uint8_t*`, where `.None` is `NULL` | `number`, `0` for `.None` |

### Memory ownership

The rules that keep a JavaScript caller from leaking or double-freeing:

1. **The module owns the allocator.** JavaScript allocates through an exported
   `wasm_alloc` and frees through `wasm_free`, never through anything else.
2. **Input buffers belong to the caller.** JavaScript allocates, copies its
   bytes in, calls, and frees the buffer afterwards. A Yo function must not keep
   a pointer to an input buffer past the call.
3. **A returned buffer belongs to the caller too.** A function that returns a
   new block says so in its doc comment, and JavaScript frees it with
   `wasm_free` once it has copied the result out.
4. **Lengths come back through an out-parameter.** The caller passes a pointer
   to a `usize` slot and reads the length from it after the call.

Here is a complete library that follows them:

```yo
// src/wasm-api.yo
//! `transform`: bytes in, freshly allocated bytes out.

{ GlobalAllocator } :: import("std/allocator");

wasm_alloc :: (fn(size : usize) -> ?*u8)(
  match(
    unsafe(GlobalAllocator.malloc(size)),
    .Some(p) => .Some((*u8)(p)),
    .None => .None
  )
);

wasm_free :: (fn(ptr : ?*u8) -> unit)(
  match(
    ptr,
    .Some(p) => unsafe(GlobalAllocator.free(.Some((*void)(p)))),
    .None => ()
  )
);

// Option bits; the JavaScript wrapper builds the same mask.
FLAG_UPPER :: i32(1);
FLAG_UNDERSCORE :: i32(2);

/// Transform `input_len` bytes at `input_ptr`. The result is a new block the
/// caller frees with `wasm_free`; its length is written to `out_len`.
/// Returns NULL when allocation fails.
transform :: (
  fn(input_ptr : *u8, input_len : usize, flags : i32, out_len : *usize) -> ?*u8
)({
  upper := ((flags & FLAG_UPPER) != i32(0));
  underscore := ((flags & FLAG_UNDERSCORE) != i32(0));
  // `malloc(0)` may return NULL, so ask for at least one byte.
  size := cond(
    (input_len == usize(0)) => usize(1),
    true => input_len
  );
  match(
    wasm_alloc(size),
    .Some(out) => {
      (mut(i) : usize) = usize(0);
      while(i < input_len, {
        (mut(b) : u8) = unsafe(input_ptr.add(i).*);
        // Only ASCII bytes change, so UTF-8 input stays valid UTF-8.
        cond(
          (upper && ((b >= u8(97)) && (b <= u8(122)))) => {
            b = (b - u8(32));
          },
          (underscore && (b == u8(32))) => {
            b = u8(95);
          },
          true => ()
        );
        unsafe(out.add(i).* = b);
        i = (i + usize(1));
      });
      unsafe(out_len.* = input_len);
      .Some(out)
    },
    .None => .None
  )
});

export(wasm_alloc, wasm_free, transform);
```

`GlobalAllocator.malloc` and `.free` work in `?*void`: `malloc` returns `.None`
on failure, and `free(.None)` does nothing. `wasm_free` taking `?*u8` means
JavaScript may pass `0` safely.

### Borrowing the input as a `&str`

`str.from_raw_parts(ptr, len)` wraps the caller's bytes in a string view,
`&(str, static)`, without copying, so a function can use the `str` API on
them. The type claims static bytes, so the view is only as valid as the
buffer behind it: use it during the call, and copy it
(`String.from(view)`) if anything must outlive the call.

```yo
//! Borrow the caller's bytes as a `&str` for the length of one call.

/// Count the bytes equal to `needle` in the `input_len` bytes at `input_ptr`.
count_byte :: (fn(input_ptr : *u8, input_len : usize, needle : u8) -> usize)({
  // A view, not a copy: valid only until the caller frees `input_ptr`.
  view := unsafe(str.from_raw_parts(input_ptr, input_len));
  (mut(n) : usize) = usize(0);
  (mut(i) : usize) = usize(0);
  while(i < view.len(), {
    cond(
      (view.as_bytes()(i) == needle) => {
        n = (n + usize(1));
      },
      true => ()
    );
    i = (i + usize(1));
  });
  n
});

export(count_byte);
```

### Option sets as bit flags

Pass a set of boolean options as one `i32` where each option is a power of two
(`FLAG_UPPER = 1`, `FLAG_UNDERSCORE = 2`, the next one `4`, …). The Yo side
tests a bit with `((flags & FLAG_X) != i32(0))`, as `transform` does, and the
JavaScript side builds the mask with `|=`. Keep the two lists of constants in
the same order, in one place each.

## Building the module

A library build needs `-sMODULARIZE=1`, which makes the glue a factory
function instead of a script that runs on load, and an explicit list of the
exported functions and runtime views:

```bash
yo compile src/wasm-api.yo --target wasm32-unknown-emscripten --optimize 2 \
  --cflags '-sMODULARIZE=1 -sEXPORT_NAME=createModule -sENVIRONMENT=web,node -sALLOW_MEMORY_GROWTH=1 -sEXPORTED_FUNCTIONS=_wasm_alloc,_wasm_free,_transform -sEXPORTED_RUNTIME_METHODS=HEAPU8,HEAPU32' \
  -o npm/my_lib_wasm_api.js
```

The same artifact as a `build.yo` step (the fields and the output-format rule
are in [BUILD_SYSTEM.md](./BUILD_SYSTEM.md)):

```yo
build :: import("std/build");

wasm_api :: build.executable(.{
  name : "my_lib_wasm_api",
  root : "./src/wasm-api.yo",
  target : build.CompilationTarget.Wasm32_Unknown_Emscripten,
  optimize : build.Optimize.ReleaseSmall
});
wasm_api.add_c_flags("-sMODULARIZE=1 -sEXPORT_NAME=createModule -sENVIRONMENT=web,node -sALLOW_MEMORY_GROWTH=1 -sEXPORTED_FUNCTIONS=_wasm_alloc,_wasm_free,_transform -sEXPORTED_RUNTIME_METHODS=HEAPU8,HEAPU32");

install :: build.step("install", "Build the WASM module");
install.depend_on(wasm_api);
```

`yo build` writes `yo-out/wasm32-unknown-emscripten/bin/my_lib_wasm_api.js`
and `.wasm`; copy both into `npm/`. The library uses `unsafe(...)`, which `yo build` counts for each
module: run `yo unsafe-report . --write-baseline` once, before the first build
([MEMORY_SAFETY.md](./MEMORY_SAFETY.md)).

What each flag is for:

| Flag | Why |
| --- | --- |
| `-sMODULARIZE=1 -sEXPORT_NAME=createModule` | the glue exports a `createModule()` factory that returns a Promise of the module |
| `-sENVIRONMENT=web,node` | one build loads in both; `node` alone drops the browser code |
| `-sALLOW_MEMORY_GROWTH=1` | without it the heap is fixed (16 MiB by default) and a large input fails to allocate |
| `-sEXPORTED_FUNCTIONS=_name,...` | each exported Yo function, with a leading `_` |
| `-sEXPORTED_RUNTIME_METHODS=HEAPU8,HEAPU32` | the memory views the wrapper reads; export every view it uses |

## npm package layout

```text
npm/
├── package.json          # package metadata
├── index.js              # the wrapper: loads the module, exposes the API
├── index.d.ts            # TypeScript declarations
├── my_lib_wasm_api.js    # Emscripten glue (build artifact)
└── my_lib_wasm_api.wasm  # the module (build artifact)
```

`yo compile` also leaves the generated C (`my_lib_wasm_api.c`) beside its
output; the `files` list keeps it out of the published package.

```json
{
  "name": "my-yo-lib",
  "version": "0.1.0",
  "main": "index.js",
  "types": "index.d.ts",
  "files": ["index.js", "index.d.ts", "my_lib_wasm_api.js", "my_lib_wasm_api.wasm"]
}
```

## The JavaScript wrapper

The wrapper hides the boundary: it loads the module once, encodes the string,
manages every allocation, and returns a plain JavaScript value.

```javascript
// npm/index.js
const createModule = require("./my_lib_wasm_api.js");

const FLAG_UPPER = 1;
const FLAG_UNDERSCORE = 2;

let modulePromise = null;

// Emscripten instantiates asynchronously: start once, share the promise.
function loadModule() {
  if (!modulePromise) modulePromise = createModule();
  return modulePromise;
}

function buildFlags(options) {
  let flags = 0;
  if (options.upper) flags |= FLAG_UPPER;
  if (options.underscore) flags |= FLAG_UNDERSCORE;
  return flags;
}

async function transform(input, options = {}) {
  const mod = await loadModule();
  const bytes = new TextEncoder().encode(input);

  // malloc(0) may return NULL, so always ask for at least one byte.
  const inputPtr = mod._wasm_alloc(Math.max(bytes.length, 1));
  const outLenPtr = mod._wasm_alloc(4); // one wasm32 usize
  if (inputPtr === 0 || outLenPtr === 0) {
    mod._wasm_free(inputPtr);
    mod._wasm_free(outLenPtr);
    throw new Error("wasm_alloc failed");
  }
  try {
    mod.HEAPU8.set(bytes, inputPtr);
    const outPtr = mod._transform(inputPtr, bytes.length, buildFlags(options), outLenPtr);
    if (outPtr === 0) throw new Error("transform: out of memory");
    // Read the views AFTER the call: memory growth replaces mod.HEAPU8.
    const outLen = mod.HEAPU32[outLenPtr >> 2];
    const result = new TextDecoder().decode(mod.HEAPU8.subarray(outPtr, outPtr + outLen));
    mod._wasm_free(outPtr);
    return result;
  } finally {
    mod._wasm_free(inputPtr);
    mod._wasm_free(outLenPtr);
  }
}

module.exports = { transform };
```

```bash
$ cd npm && node -e "require('.').transform('hello, wasm', { upper: true, underscore: true }).then(console.log)"
HELLO,_WASM
```

## TypeScript declarations

```typescript
// npm/index.d.ts
export interface TransformOptions {
  /** ASCII-uppercase the result. */
  upper?: boolean;
  /** Replace each space with `_`. */
  underscore?: boolean;
}

export function transform(input: string, options?: TransformOptions): Promise<string>;
```

The function is `async` because module instantiation is.

## Passing strings

WebAssembly sees bytes. Encode and decode UTF-8 at the boundary, in
JavaScript, and pass a pointer and a byte length; never a JavaScript string
length, which counts UTF-16 units.

JavaScript to the module:

```javascript
const bytes = new TextEncoder().encode(str);
const ptr = mod._wasm_alloc(Math.max(bytes.length, 1));
mod.HEAPU8.set(bytes, ptr);
// pass ptr and bytes.length; free ptr after the call
```

The module to JavaScript:

```javascript
// The result is a pointer plus a length.
function readString(mod, ptr, len) {
  return new TextDecoder().decode(mod.HEAPU8.subarray(ptr, ptr + len));
}

// The length was written to a usize slot at lenPtr (4 bytes on wasm32).
function readStringWithStoredLength(mod, ptr, lenPtr) {
  return readString(mod, ptr, mod.HEAPU32[lenPtr >> 2]);
}
```

If a Yo function writes a NUL-terminated string instead, the reader has to
scan for the `0` byte itself; an explicit length is simpler and allows NUL
inside the data.

## Testing

Debug natively first. The same API compiles for the host, where
AddressSanitizer reports a bad pointer at its source; a wasm build has no
sanitizer (`--sanitize` is ignored when the C compiler is `emcc`). A native
smoke test calls the API the way JavaScript will. It imports the `wasm-api.yo` above, which lies beside it:

```yo ignore
// src/smoke.yo
//! Native smoke test for the WASM API: run it under AddressSanitizer first.

{ println } :: import("std/fmt");
{ wasm_free, transform } :: import("./wasm-api.yo");

main :: (fn() -> unit)({
  input := "hello wasm";
  (mut(out_len) : usize) = usize(0);
  match(
    unsafe(transform(input.ptr(), input.len(), i32(3), addr_of(out_len))),
    .Some(p) => {
      println(unsafe(str.from_raw_parts(p, out_len)));
      unsafe(wasm_free(.Some(p)));
    },
    .None => println("out of memory")
  );
});

export(main);
```

```bash
# native, with AddressSanitizer
yo compile src/smoke.yo --optimize 2 --sanitize address -o smoke && ./smoke

# the same program as a standalone WASI module
yo compile src/smoke.yo --target wasm32-wasip1 --optimize 2 -o smoke.wasm && wasmtime smoke.wasm

# the library through the npm wrapper
cd npm && node -e "require('.').transform('hello').then(console.log)"
```

The native and the WASI build both print `HELLO_WASM`.

## Pitfalls

- **Free every allocation.** Each `_wasm_alloc` needs a `_wasm_free`, and so
  does each block a function returns. A `try`/`finally` in the wrapper keeps an
  exception from leaking the input buffers.
- **Do not cache a memory view across a call.** With `-sALLOW_MEMORY_GROWTH`,
  growing the heap replaces the `ArrayBuffer`, and a `HEAPU8` saved before the
  call goes stale. Read `mod.HEAPU8` / `mod.HEAPU32` after the call.
- **`malloc(0)` may return NULL.** Allocate at least one byte, on both sides of
  the boundary, so an empty input is not mistaken for an allocation failure.
- **`usize` is 4 bytes on wasm32 and 8 on a 64-bit host.** A length slot the
  wrapper reads with `HEAPU32` is wasm32-specific.
- **Module initialization is asynchronous.** `createModule()` returns a
  Promise: create it once and share it.
- **`-sENVIRONMENT`** decides where the glue loads: `web,node` for both,
  `node` for Node.js only.
- **The extension of `-o` picks the output format, not `--target`.**
  `-o out.js` gives the loader plus a sibling `.wasm`, and `-o out.wasm` a standalone
  module. With no extension, an Emscripten build writes `out.html` + `out.js` +
  `out.wasm` and a WASI build writes `out.wasm`. Any other extension, such
  as `-o out.bin`, gives JavaScript even under `--target wasm32-wasip1`.
- **A wasm artifact is not an executable.** Run WASI under `wasmtime`, and
  pass environment variables with `--env`. Run Emscripten glue with `node`.
- **errno values differ between WASI and POSIX.** Use the constants from
  `std/libc/errno`, or the `IoError` that `std/sys/errors` maps them to, never
  a hard-coded number.
