# Testing

Tests are written with `test(...)`, a form of the language, and run with
`yo test`. This page covers writing them, where they live, running them, what
fails a test, assertions, and code that must not compile. `yo test --help` lists
the runner's flags.

## Basic Test Syntax

```yo
{ assert } :: import("std/assert");
{ sleep } :: import("std/sys/timer");

test("Test description", {
  // Test code here
  x := (1 + 1);
  assert(x == 2, "x should be 2");
});

// Io is implicitly available via `io` in all test bodies
test("With io", {
  io.await(sleep(u64(1000), io));
});
```

The second argument is the code that runs, of type `unit`: a block, or a call that returns `unit`. Any other value there is E0601, since nothing would use it: a function, `test("...", (fn() -> unit)(...))` or `test("...", my_fn)`, which nothing would call, a future nothing would await, a `Result` nothing would read.

A `test` is a top-level form of its file. One inside another expression, in an arm of an `if`, `cond` or `match`, in a function body or in another test, is E0410: the runner would never run it. For a test that depends on a condition, put the condition inside its body.

## Test Files

`yo test <directory>` runs the tests of every `*.test.yo` file below it, and those of every
other `.yo` file that has a `test(...)` at its top level.

- **A file of its own**, `stack.test.yo`, imports what it tests. Beside `stack.yo`, in the same
  directory, it may use the members of `stack.yo`'s types whose names begin with `_`, which are
  private elsewhere (E0405).
- **Inside the module**, a `test(...)` sees everything the module defines, exported or not. It is
  left out when the module is built or imported.

All tests of a file are compiled together: one that does not compile fails the others of its file too.

## Running Tests

Tests can be run using the Yo CLI:

```bash
# Run all tests in a file
$ yo test path/to/file.test.yo

# Run specific test by pattern
$ yo test path/to/file.test.yo --test-name-pattern "Test addition"

# Stop on first failure
$ yo test path/to/file.test.yo --bail

# Allow each test ten minutes instead of the default 60 seconds
$ yo test ./tests --timeout 600

# Show what a failing test printed, the message of a failed assert among it
$ yo test path/to/file.test.yo -v

# List the tests a path + pattern selects, without compiling anything
$ yo test ./tests --list

# One JSON object per line: a "test" event per test (file, name, status,
# duration_ms; message and captured output on failure), then a "summary" event
$ yo test ./tests --json

# Run the tests of another target
$ yo test ./tests --target wasm32-wasip1

# Every member of the workspace
$ yo test --workspace
```

A run that ran no test exits 1 and says what matched nothing: a path with no
test file (a mistyped name, a directory of other files), an `--exclude` that
removes every file, a test file that declares no test, a
`--test-name-pattern` that matches no test, a `build.test` step over an empty
root. The one empty run that stays green is a `--shard i/n` past the end of the
file list (`--shard 5/9` over four files), which prints that the other shards
run the files. `--list` over nothing is a listing and exits 0.

## Several Files in One Binary

```bash
$ yo test tests/parser.test.yo tests/lexer.test.yo tests/fmt --together
```

`yo test` takes one path, and compiles each test file on its own. With `--together` it takes several files or
directories and compiles their tests into one binary: a module that the files share is evaluated and compiled once.
Use it for files that import the same large program.

- Each file keeps its own names; two files may both define `helper`.
- Each test still runs in a process of its own, with its own time limit and leak check.
- `--test-name-pattern`, `--exclude`, `--shard`, `--bail`, `--list` and `--json` work as without it.
- A file that does not compile fails the whole run, because there is only one binary.

`--optimize 0|1|2|3|s` sets the level at which the test binary is compiled; the default is `0`. A higher
level makes long tests run faster and the compile slower. The address sanitizer stays on; a read of freed memory whose
value nothing uses can go unreported above `0`.

`--backend c|llvm` chooses [how the tests are compiled](./INSTALL.md#c-or-llvm-ir---backend); without it they go the
way of every build for the target.

## What Fails a Test

Each test runs in a process of its own. It fails when that process ends in any other way than by
returning from the test's body, and the report says how: `Test failed: exit code 3`,
`Test failed: killed by signal SIGABRT (6)` for a failed `assert`.

- **AddressSanitizer** is linked in by default where the C compiler has it for the target, so a read of
  freed memory fails the test. Yo's own C toolchain does not have it for Windows: the tests run without
  it there, and `yo test` says so. `--disable-sanitize` leaves it out.
- **A leak** fails the test on Linux: `Memory leak detected`. `--allocator debug` finds leaks and double
  frees on every platform ([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#yo-test---allocator-debug-leaks-and-heap-misuse-at-run-time)).
- `yo check` reads the body of a `test` only up to its first mistake, and the mistake does not fail the
  check. It prints how many bodies it did not read to the end, and where they are. `yo test`, and
  `yo check --test-bodies`, report the mistake.

## Tests That Need a C Library

`yo build test` links what the modules under test link: a [C library](./BUILD_SYSTEM.md#c-and-objective-c-sources),
a system library or a framework that the build file attached with `mod.link(...)`.

`yo test` by itself reads no build file. It takes the options of `yo compile` for the C of a program, and compiles every
test binary with them: `-I <dir>`, `-D <name[=value]>`, `-L <dir>`, `-l <library>`, `--extern <file>` and
`--cflags "<flags>"`. Each takes one value and can be given more than once, except `--cflags`.

```bash
$ yo test ./tests -I native --extern yo-out/x86_64-unknown-linux-gnu/lib/libshell.a
```

## Time Limit

`yo test` stops a test that runs longer than 60 seconds, reports it as failed,
and runs the tests after it:

```
  ✗ a hangs
    Test timed out after 60 s: "a hangs" in ./tests/hang.test.yo was still running. Raise the limit with --timeout <seconds> (0 = no limit).
```

- `--timeout <seconds>` sets the limit, in whole seconds. `--timeout 0` removes it.
- The limit is on each test's run. Compiling the test file is not counted; its
  limit is `--compile-timeout-ms`.
- The test's process is stopped together with the processes it started (a
  process group on Linux and macOS, a job object on Windows). A test whose own
  body returned while a process it started still holds its output open is over
  the limit too, and the message says so. A process that moves itself to a new
  session is not reached.
- It applies to every target, `wasm32-wasip1` and `wasm32-unknown-emscripten`
  included: there the limit is on the `wasmtime` or `node` process.
- Under `--verbose`, what the test printed before it was stopped follows the
  message. Output still buffered inside the stopped process is lost.
- A `build.test` suite has the same default, and a `timeout` field for another limit
  ([BUILD_SYSTEM.md](./BUILD_SYSTEM.md#testsuite)).

## Assertions

### Runtime Assertions

```yo
{ assert } :: import("std/assert");

test("Runtime assertions", {
  x := 42;

  // Basic assertion
  assert(x == 42);

  // Assertion with message
  assert(x > 0, "x should be positive");

  // Complex assertions
  arr := [i32(1), i32(2), i32(3)];
  assert(arr.len() == 3, "Array should have 3 elements");
});
```

### Compile-Time Assertions

Use `comptime_assert` for compile-time verification:

```yo
test("Compile-time assertions", {
  // These are checked during compilation
  comptime_assert((2 + 2) == 4);
  comptime_assert(size_of(Array(i32, 5)) == usize(20));
  comptime_assert(f32(3.14) > f32(3.0));

  // Type-level assertions
  T :: i32;
  comptime_assert(Type.to_comptime_string(T) == "i32");
});
```

## Testing Expected Errors

Verify that certain code produces compile-time errors:

```yo
test("Expected compile errors", {
  // Expect an error without specific message
  comptime_expect_error({
    x :: (1 / 0); // Division by zero
  });

  // Expect an error with specific message
  comptime_expect_error({
    arr : Array(i32, _);
    arr = [1, 2, 3];
  }, "Array type with inferred length '_' is not allowed in type annotations");

  // Test that certain patterns are invalid
  comptime_expect_error({
    a := i32(1);
    b := i32(1);
    // Each closure has its own type
    mut(closure) : Impl(Fn(y : i32) -> i32);
    closure = (y => (y + a));
    closure = (y => (y + b)); // Error: a second closure is a different type
  }, "Cannot reassign variable");
});
```

The borrow rules are checked in a whole function body. An argument that breaks one of them is judged together with the body around it,
as if it stood there:

```yo
test("A write under a live borrow", {
  mut(x) := i32(1);
  r := &x;
  comptime_expect_error(x = i32(2), "Cannot write `x` here");
  _y := r.*; // `r` is used after the call, so the write is refused
});
```

A generic function that nobody calls has no such body. An argument in it whose evaluation raises no error is judged by nothing, and that
is an error of its own: call the function, or take the `comptime_expect_error` out of it.

## Testing Drop

A destructor leaves no value behind, so give the type a counter that the test
can read afterwards:

```yo
{ assert } :: import("std/assert");
{ Cell } :: import("std/sync/cell");

Guard :: struct(drops : Rc(Cell(i32)));
impl(
  Guard,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      n := self.drops.*.get();
      self.drops.*.set(n + i32(1));
    })
  )
);

test("A guard is dropped at the end of its block", {
  drops := Rc.new(Cell(i32).new(i32(0)));
  {
    _g := Guard(drops : Rc.clone(&drops));
    assert(drops.*.get() == i32(0));
  }; // `drop` runs here; calling it by hand is E0915
  assert(drops.*.get() == i32(1));
});
```
