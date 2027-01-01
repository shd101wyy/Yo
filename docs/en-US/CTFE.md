# Compile-Time Function Evaluation (CTFE)

Yo runs a function during compilation when its signature says so. This page describes **Compile-Time Function Evaluation** (CTFE) and how it compares to Rust's.

## Overview

A function whose parameters and result are `comptime(...)` is executed by the compiler. The result is embedded in the generated code as a constant. A function with ordinary parameters runs when the program runs; `comptime_fn(f)` evaluates one at compile time.

```yo
// comptime parameters + comptime return: evaluated at compile time
factorial :: (fn(comptime(n) : i32) -> comptime(i32))({
  mut(result) :: i32(1);
  mut(i) :: i32(1);
  while(comptime(i <= n), {
    result = (result * i);
    i = (i + i32(1));
  });
  return(result);
});

// The compiler evaluates factorial(10) at compile-time
// The generated code simply contains the constant 3628800
value :: factorial(10);
comptime_assert(value == i32(3628800), "10! is 3628800");
main :: (fn() -> unit)({});
export(main);
```

## Key Features

### 1. CTFE Through `comptime` Parameters

A function evaluates at compile time when its inputs are `comptime(...)`
parameters and its return type is `comptime(...)`. A loop whose condition
depends on comptime values must opt into compile-time unrolling explicitly
with `while(comptime(cond), body)`.

In a run-time function such a loop is written out: each iteration's body and
step run in order, with that iteration's constants, and there is no loop at run
time. `break` skips the remaining iterations, and `continue` goes on with
its own iteration's step. The condition must be known at compile time on every
iteration.

```yo
// comptime(n) + comptime return: this runs during compilation
sum_squares :: (fn(comptime(n) : i32) -> comptime(i32))({
  mut(result) :: i32(0);
  mut(i) :: i32(1);
  while(comptime(i <= n), {
    result = (result + (i * i));
    i = (i + i32(1));
  });
  return(result);
});

// Evaluated at compile-time: 1 + 4 + 9 + 16 + 25 = 55
total :: sum_squares(5);
comptime_assert(total == i32(55), "1 + 4 + 9 + 16 + 25");
main :: (fn() -> unit)({});
export(main);
```

### 2. Full Control Flow Support

Yo's CTFE supports all control flow constructs:

- **`while` loops** with mutable loop variables
- **`continue`** to skip iterations
- **`break`** to exit loops early
- **`return`** for early function exit
- **`cond`** (conditional expressions)
- **`match`** (pattern matching)

```yo
// Example: Sum only odd numbers using continue
sum_odd :: (fn(comptime(max) : i32) -> comptime(i32))({
  mut(result) :: i32(0);
  mut(i) :: i32(0);
  while(comptime(i < max), {
    i = (i + i32(1));
    cond(
      ((i % 2) == 0) => continue,
      // Skip even numbers
      true => {
        result = (result + i);
      }
    );
  });
  return(result);
});

// Evaluated at compile-time: 1 + 3 + 5 + 7 + 9 = 25
odd_sum :: sum_odd(10);
comptime_assert(odd_sum == i32(25), "1 + 3 + 5 + 7 + 9");
main :: (fn() -> unit)({});
export(main);
```

### 3. First-Class Types

Types are values in Yo, enabling powerful compile-time type manipulation:

```yo
// Create a generic container type at compile-time
Container :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(
    value : T
  )
);

// Types are computed at compile-time
IntContainer :: Container(i32);
StringContainer :: Container(String);
```

### 4. Compile-Time Assertions

Use `comptime_assert` to verify conditions at compile-time:

```yo
fib :: (fn(comptime(n) : i32) -> comptime(i32))(
  cond(
    (n <= i32(1)) => n,
    true => (recur(n - i32(1)) + recur(n - i32(2)))
  )
);

// These assertions are checked at compile-time
fib0 :: fib(0);
fib10 :: fib(10);
comptime_assert(fib0 == 0, "fib(0) = 0");
comptime_assert(fib10 == 55, "fib(10) = 55");
```

A `requires` clause that names only compile-time values is a `comptime_assert` at each call: it is decided when the
call is compiled, and `false` refuses that call (E1109), quoting the clause and the values.

```yo
pow2 :: (fn(comptime(n) : i32, requires((n >= i32(0)) && (n < i32(31)))) -> i32)(i32(1) << n);
main :: (fn() -> unit)({
  _eight := pow2(i32(3)); // OK
  // pow2(i32(-1)) is error[E1109]: The `requires` clause `(n >= i32(0)) && (n < i32(31))` of `pow2` is false at this call with n = -1.
});
```

### 5. Compile-Time Parameters

Use `comptime` to require compile-time known parameters:

```yo
// T must be known at compile-time for monomorphization
FixedArray :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(
  struct(
    data : [T ; N]
  )
);

// Create a fixed-size array type
IntArray5 :: FixedArray(i32, 5);
```

### Reading a file at compile time: `comptime_read_file`

`comptime_read_file(path)` reads a file while the program is being compiled and
yields its bytes as a `comptime_str` — Zig's `@embedFile`:

```yo
VERSION :: comptime_read_file("./VERSION");
SHADER :: comptime_read_file("./shaders/blit.wgsl");

comptime_assert(VERSION == "0.4.1\n"); // checked at compile time
```

Two rules keep it predictable:

1. **The path is relative to the importing file**, never to the process working
   directory. A module reads the same bytes no matter where `yo build` was run
   from.
2. **It must resolve inside that file's package root** — the directory of the
   nearest `yo.toml` above it, else the nearest directory holding a `build.yo`,
   else the file's own directory. Reading outside is a compile error, and the
   check is on the lexically folded path, so `..` cannot climb out and back in.

A missing file is a compile error too, reported at the call site.

The file is an **input** of the compile: `yo compile --emit-deps` lists it, and
`yo build` re-runs the artifact when it changes (see "Incremental builds" in the
build system documentation). Editing an embedded data file invalidates the
cache exactly like editing a `.yo` source.

Byte content is fine: the value is a byte string, so a file with quotes,
newlines or non-UTF-8 bytes travels verbatim.

That includes line ends, on every OS. A text file holds the ones the checkout
wrote, and Git may write CR LF on Windows, so a project that embeds text pins
them in its `.gitattributes`:

```text
* text=auto eol=lf
```

A template in a `.yo` file needs no such care: a CR LF in source text is one LF.

### Parsing data at compile time: `comptime_json_parse` / `comptime_toml_parse`

Both take a compile-time string and return a `ComptimeValue` — a document tree
made of compile-time scalars and `ComptimeList`, since no runtime container can
exist at compile time. Composed with `comptime_read_file`, a configuration file
becomes constants:

```yo
CFG :: comptime_json_parse(comptime_read_file("./config.json"));

PORT :: CFG.get("port").as_int(8080);
NAME :: CFG.get("name").as_str("unnamed");

comptime_assert(PORT == 8080); // a wrong parse fails to COMPILE
```

`ComptimeValue` is an enum — `Null`, `Bool`, `Int`, `Float`, `Str`, `List`, and
`Table` — so it can be matched directly, and it carries helpers for the common
reads:

| | |
| --- | --- |
| `get(key)` | the value under `key` of a table; `.Null` if absent or not a table |
| `at(i)` | the element at `i` of a list; `.Null` if out of range or not a list |
| `len()` | elements of a list, or entries of a table; `0` otherwise |
| `as_str(fallback)` / `as_int(fallback)` / `as_bool(fallback)` | the scalar, or the fallback if it holds something else |
| `is_null()` | true for a missing key and for an explicit JSON `null` alike |

A table keeps parallel `keys` and `values` lists in document order, the same
shape `std/encoding/json`'s `JsonValue.Object` uses.

Two details worth knowing:

- **JSON has one number type.** A whole-valued number becomes `Int`, so
  `{"port": 8080}` reads back as an integer rather than as `8080.0`. The cut is
  on the value, not the spelling.
- **A malformed document is a compile error** at the call site, carrying the
  parser's own position — not a runtime failure.

The parsers are the ones in `std/encoding/json` and `std/encoding/toml`, run at
the compiler's own runtime; there is no second implementation to keep in step.

Yo data needs no parser at all: `import("./data.yo")` of a file holding one `::`
binding already yields the value at compile time.

## Comparison with Rust

| Feature                             | Yo                                                       | Rust                                    |
| ----------------------------------- | -------------------------------------------------------- | --------------------------------------- |
| Loops, `break`, mutable locals      | Yes                                                      | Yes                                     |
| What marks compile-time evaluation  | `comptime(...)` parameters and result                    | `const fn`, called in a `const` context |
| One function for both times         | `comptime_fn(f)` evaluates a run-time function           | a `const fn` also runs at run time      |
| Types as values                     | Yes: a type is an argument, a result, a `match` subject  | No: generics and macros                 |

### Key Advantages

1. **One language**: a `comptime` function is written with the operators,
   loops and `match` of any other function.

2. **The signature decides**: a `comptime(...)` parameter takes only a value
   known at compile time, and a run-time argument for it is E1101. Whether a
   call runs during compilation is never a guess.

3. **First-class types**: types are values, so type-level computation is
   function evaluation and not a separate feature of the type system.

## How It Works

### CTFE Context

When the compiler evaluates a call at compile time, it:

1. Evaluates the body's compile-time locals as compile-time values. An
   accumulator is declared `mut(result) :: v` and reassigned in a loop like any
   other binding (`result = (result * i)`). The compile-time forms are `x :: v`,
   `(comptime(x) : T) = v`, `comptime(x) := v` and `comptime(x) : T`. The
   runtime forms (`x := v`, `(x : T) = v`, `x : T`, `y := &mut x`) are
   error E1104 in the body of a function declared to return a compile-time
   value; `yo explain E1104` has the details and `yo fix` rewrites `:=` to
   `::` and `x` to `comptime(x)`. A runtime function literal nested in such a
   body keeps its runtime locals, and so does a runtime function evaluated at
   compile time (`comptime_fn(f)`).
   The other direction is error E0918: code that runs when the program runs
   cannot assign a compile-time binding. A runtime function body that writes
   a module-level `::` (or one of an enclosing function), or writes a runtime
   value to its own `::` local, is rejected, because every use of the binding
   was already folded to its value. Declare such a binding with `:=` (at
   module level, `mut(G) := v`: a written global needs `mut`); a
   body's own `mut(a) :: 1; a = 2;` with a compile-time value works where the
   compiler knows that the write happens (a compile-time binding that is written is declared `mut(a) ::` or `comptime(mut(a)) :=`; an unmarked one is E0917).
   In a branch or a loop that is decided when the program runs, an `if` on a
   parameter or a `while` without `comptime`, a write of a binding declared
   before it is E0918 too: the uses after it are folded to one value. A binding
   declared inside may be written there, and a branch on a compile-time value
   may write any. After a `while(comptime(...))` that a run-time `break` can
   leave, a binding that has another value on each way out cannot be read until
   it is assigned again.
   A store through the address, `unsafe(addr_of(a).* = v)`, is a run-time store
   in code that runs, wherever the constant is declared: a read through the
   address sees it and the constant's name does not. A store the compiler
   performs belongs in a function with a `comptime(...)` result.
2. Preserves function argument values for compile-time evaluation
3. Marks parameters as compile-time only

### Environment Propagation

When evaluating control flow (like `cond` or `match`) with compile-time known conditions, Yo:

1. Only evaluates the branch that will actually execute
2. Propagates the environment (including updated variable values) from that branch
3. Skips branches that are compile-time known to be unreachable

This allows mutable variables to be properly tracked through loops with `continue` and other control flow.

## Limitations

CTFE cannot be used when:

- Inputs are only known at runtime
- The function performs I/O operations
- The function uses async/await
- The function calls external C functions
- The function accesses mutable global state

A compile-time recursion must end. Calls of one function nested 1024 deep, or 64 deep when an argument is a type (`Nest(Option(T))` inside `Nest`), are error E1106, whose notes print the first call, the current one and the functions between them. There is no flag to raise the limit; a deeper count is a compile-time `while` loop, which has none. A type constructor that names its own instance (`List(T)` inside the body of `List`) is no recursion: it is the type being made.

A module-level `mut(x) ::` binding is read and reassigned by statements, in source order. A `::` definition is
evaluated at its first use, so it may not read such a binding, itself or through a function it calls (E0906):
its value would depend on where that use stands.

## Best Practices

1. **Pure Functions**: Write pure functions (no side effects) for best CTFE results.

2. **Use `comptime_assert`**: Verify compile-time assumptions with `comptime_assert`.

3. **Leverage Type Parameters**: Use `comptime(T) : Type` for generic functions that need monomorphization.

4. **State Comptime Intent Explicitly**: mark the parameters and return
   `comptime` when you want compile-time evaluation; keep them plain for the
   runtime version.

```yo
// Good: clean, simple code evaluated at compile-time
is_prime :: (fn(comptime(n) : i32) -> comptime(bool))(
  cond(
    (n < 2) => false,
    true => {
      mut(i) :: i32(2);
      mut(result) :: true;
      while(comptime((i * i) <= n), {
        cond(
          ((n % i) == 0) => {
            result = false;
            break;
          },
          true => ()
        );
        i = (i + i32(1));
      });
      result
    }
  )
);

// All evaluated at compile-time
comptime_assert(is_prime(2) == true, "2 is prime");
comptime_assert(is_prime(17) == true, "17 is prime");
comptime_assert(is_prime(18) == false, "18 is not prime");
main :: (fn() -> unit)({});
export(main);
```

## Compile-Time Evaluation

Yo has powerful compile-time evaluation capabilities. You can perform computations and type manipulations at compile time.

### Compile-Time Variables

Variables declared with `::` are compile-time constants:

```yo
// Compile-time integer
x :: 42; // comptime_int
y :: (x + 10); // comptime_int = 52
// Compile-time type
MyInt :: i32; // comptime(Type)
value := MyInt(100); // Runtime i32
// Compile-time computation
factorial :: (fn(comptime(n) : comptime_int) -> comptime(comptime_int))(
  cond(
    (n <= 1) => 1,
    true => (n * recur(n - 1))
  )
);
result :: factorial(5); // Computed at compile time: 120
```

### Compile-Time Arithmetic

All primitive operations can be performed at compile time:

```yo
// Integer operations
a :: 100;
b :: 25;
sum :: (a + b); // 125
diff :: (a - b); // 75
prod :: (a * b); // 2500
quot :: (a / b); // 4
rem :: (a % b); // 0
// Comparison operations
eq :: (a == b); // false
lt :: (b < a); // true
gte :: (a >= b); // true
// Floating-point operations
pi :: f32(3.14159);
radius :: f32(5.0);
area :: (pi * (radius * radius)); // ~78.54
// Boolean operations
flag1 :: true;
flag2 :: false;
and_result :: (flag1 && flag2); // false
or_result :: (flag1 || flag2); // true
not_result :: not(flag1); // false
```

### Compile-Time Arrays

Arrays with compile-time known lengths:

```yo
// Inferred length
arr :: [1, 2, 3, 4, 5]; // Array(i32, 5)
len := arr.len(); // 5 (runtime read; the length also lives in the type)
// Array.fill borrows its value and returns a run-time array
zeros := Array(i32, 10).fill(0); // [0,0,0,0,0,0,0,0,0,0]
// Generic array function
create_array :: (fn(comptime(T) : Type, comptime(n) : usize, value : T) -> [T ; n])(Array(T, n).fill(&value));

int_array := create_array(i32, 5, 42); // [42,42,42,42,42]
```

### Compile-Time Assertions

Use `comptime_assert` to verify compile-time conditions:

```yo
test("Compile-time assertions", {
  // These are checked at compile time
  comptime_assert((2 + 2) == 4);
  comptime_assert(f32(100.5) > f32(50.0));
  comptime_assert(size_of(Array(i32, 5)) == usize(20));

  // Compile-time type checks
  T :: i32;
  comptime_assert(Type.to_comptime_string(T) == "i32");
});
```

A condition that nothing decides at compile time is an error: it would check nothing. It reads a run-time value (a
parameter, a local, a call of a function that runs, such as `f()`, `x.m()` or `T.f()`, `runtime(..)`). Use `assert` for
it. In a generic function each instance decides the condition. What a type says about a
run-time value is known at compile time, so `comptime_assert(size_of(type_of(x)) == usize(4))` is checked.

### Compile-Time Expected Errors

Test that code produces compile-time errors:

```yo
test("Expected compile errors", {
  // Verify that this code produces an error
  comptime_expect_error(
    x :: (1 / 0),
    // Division by zero
    "Division by zero"
  );

  comptime_expect_error({
    arr : Array(i32, _); // Cannot infer length in binding
    arr = [1, 2, 3];
  });
});
```

### Compile-Time vs Runtime

Understanding when things happen:

```yo
// Compile-time: declared with :: or comptime(...)
COMPT_VALUE :: 42; // Computed at compile time
ComptimeType :: i32; // Type selected at compile time
// Runtime: declared with :=
runtime_value := 42; // Computed at runtime
runtime_type := i32(100); // Value created at runtime
// Mixed: compile-time type, runtime value
(x : i32) = 42; // Type known at compile time
// Value computed at runtime
// Compile-time function parameter
array_fn :: (fn(comptime(n) : usize) -> Array(i32, n))(
  Array(i32, n).fill(0)
); // n must be known at compile time
// Runtime function parameter
increment :: (fn(x : i32) -> i32)(
  x + 1
); // x is runtime value
```

### Benefits of Compile-Time Evaluation

1. **Zero runtime cost**: Computations done once at compile time
2. **Type safety**: Catch errors before execution
3. **Generic programming**: Type-level abstraction without runtime overhead
4. **Types from information**: Build a type (a struct, a type constructor's result) from compile-time values

For more examples, see `tests/comptime.test.yo`.
