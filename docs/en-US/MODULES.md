# Modules

A module is a `.yo` file. This page covers `import` and `export`, modules
written inside a file, module-level variables, and the order in which a
module's definitions are evaluated. Packages and `yo.toml` dependencies are in
[BUILD_SYSTEM.md](./BUILD_SYSTEM.md); module file names are in
[SYNTAX.md](./SYNTAX.md#naming-convention).

## Module importing and exporting

```yo
// module1.yo
{ println } :: import("std/fmt");

demo :: (fn() -> unit)({
  println("Hello, world!");
});
export(demo);

// module2.yo
// Export the type
Maybe :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(
    Some(value : T),
    None
  )
);
export(Maybe);
```

```yo
{ demo } :: import("./module1.yo"); // the function demo
{ demo : demo2 } :: import("./module1.yo"); // the same function under the name demo2
module1 :: import("./module1.yo"); // the module as a value: module1.demo()
{ ... } :: import("./module1.yo"); // everything that module1.yo exports
import("./module1.yo"); // no name, only its impls
```

What the text in `import(...)` names:

| Path | Module |
| --- | --- |
| `"./x"`, `"../x"` | `x.yo` in a directory relative to this file, or `x/index.yo`. The `.yo` may be written |
| `"std/fmt"` | a module of the standard library (`yo context --list`) |
| `"name"`, `"name/sub"` | a package that `yo.toml` declares, or this package itself ([BUILD_SYSTEM.md](./BUILD_SYSTEM.md#importing-a-dependency)) |

Only the names in `export(...)` can be imported. A name can be exported under
another one, and the names of an imported module can be passed on:

```yo
_fmt :: import("std/fmt");
_twice :: (fn(n : i32) -> i32)(n * i32(2));
export(
  twice : _twice, // importers write `twice`
  ...(_fmt) // everything that std/fmt exports
);
```

### Importing a name twice

Every imported name is a binding, so the no-shadowing rule applies to imports: binding the same name twice is an error (`Failed to define variable "ArrayList"` … `variable shadowing is not allowed`), whether both lines name it or a `{ ... }` glob already brought it in. Several import lines from one path are fine as long as each binds different names, and a name may be imported again under a new one:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ ArrayListIntoIter } :: import("std/collections/array-list"); // fine: a different name
{ ArrayList : List } :: import("std/collections/array-list"); // fine: bound under a new name
xs := List(i32).new();
```

### Trait impls are visible through your imports

A method call resolves against the `impl(...)` blocks of the modules your
file can REACH through its imports (transitively) plus the prelude. An impl
that lives in a module nobody on your import path imports is not a
candidate, even if some other file in the same `yo check` or the same
program happens to have loaded it. Integer and `str` `to_string`, for
example, come from `std/fmt`'s `Display` impls, so a module that calls them
imports `std/fmt`; `import("std/fmt");` is enough. This is what makes a file's
verdict the same whether it is checked alone or beside its siblings.

### Two modules that import each other

Two modules may import each other. The one that is loaded first is evaluated up
to its `import` of the other, and the other sees only the names that were
exported above that line; any other name is E0403 (`No member "..." in the
module`). So `tree.yo` writes `export(Tree);` above its import of `size.yo`, which
imports `Tree`.

This holds for one order of loading only: a program, or a `yo check`, that loads
`size.yo` first fails at the import in `tree.yo`. Move what both modules need to a
third one where you can.

### Anonymous module

`impl({ ... })` with a block is a module inside a file. What the block exports
is reached through the name it is bound to, `my_module.my_function()`:

```yo
{ println } :: import("std/fmt");

my_module :: impl({
  my_function :: (fn() -> unit)({
    println("Hello from my_module!");
  });
  export(my_function);
});
```

### Module-level mutable variables

A binding at the top level of a file that is made with `:=` or `=` is a
variable of the program: a static, private to its module, initialized before
`main` runs. With `mut` it can be assigned.

```yo
// := initialization
mut(counter) := i32(0);

// Binding pattern initialization
(mut(flag) : bool) = false;
```

Functions of the same module can read and write these variables:

```yo
inc :: (fn() -> unit)({
  counter = (counter + i32(1));
});
```

- A variable cannot be exported, only compile-time values can. Export a
  function that reads or writes it.
- A `mut` variable cannot be lent to a call (E0916). Copy it into a local
  first: `v := counter; println(&v);`.
- A declaration without a value, `a : i32;`, makes a variable that nothing can
  read (E0404).
- All threads share one variable, so code that runs on another thread may not
  reach a `mut` one (E0602). `thread_local(mut(x)) := e` gives each thread its own
  ([THREAD_SAFETY.md](./THREAD_SAFETY.md#module-level-bindings)).

### Statements at the top level

A module has no body that runs. Its statements are evaluated at compile time
(`::` definitions, `impl`, `derive`, `import`, `export`, `test`,
`comptime_assert`), and at run time only its bindings are initialized, in
order, before `main`: `x := e`, `(x : T) = e`, and `x = e` where `x` is one of
them. Any other statement that needs a running program is error E0410: a call,
an `if`, a `while` or a block, an assignment to a field or an element, a
destructuring of a run-time value. Write it in `main`, or in a function that
`main` calls.

```yo
{ println } :: import("std/fmt");
_first :: (fn() -> i32)(i32(1));
total := _first(); // initialized before `main`
// println(&total);       // ❌ E0410: nothing would run it
main :: (fn() -> unit)({
  println(&total);
});
export(main);
```

## Definition Order

Within one module, **`name :: <definition>` bindings, `impl(...)` registrations
and `derive(T, ...)` statements are order-independent**. A definition may reference any other definition of the
same module regardless of where it appears in the file — a caller above its
callee, a function above the type it returns, mutual recursion between free
functions, a free function that calls a method or trait default whose `impl`
sits at the end of the file.

```yo
{ String } :: import("std/string");

// caller above callee
call_later :: (fn(n : i32) -> i32)(later_helper(n) * i32(2));
later_helper :: (fn(n : i32) -> i32)(n + i32(1));

// self-recursion through the function's own name (`recur` works too)
fact :: (fn(n : i32) -> i32)(
  cond((n <= i32(1)) => i32(1), true => (n * fact(n - i32(1))))
);

// mutual recursion between free functions
is_even :: (fn(n : i32) -> bool)(cond((n == i32(0)) => true, true => is_odd(n - i32(1))));
is_odd :: (fn(n : i32) -> bool)(cond((n == i32(0)) => false, true => is_even(n - i32(1))));

// a type and a constant used above their definitions
make_point :: (fn(x : i32) -> Point)(Point(x : x, y : (x * SCALE)));
Point :: struct(x : i32, y : i32);
SCALE :: i32(7);

// an impl below the free function that uses it — the trait default included
say_hi :: (fn(d : &Dog) -> String)(d.greet());
Dog :: struct(n : String);
Greeter :: trait(
  name : (fn(self : &Self) -> String),
  (greet : (fn(self : &Self) -> String)) ?= (self -> (`hi ` + self.name()))
);
impl(Dog, Greeter(name : (fn(self : &Self) -> String)(self.n.clone())));

// a derive below the function that calls the method it derives
copy_bag :: (fn(b : &Bag) -> Bag)(b.clone());
Bag :: struct(n : i32);
derive(Bag, Clone);

// `export` may name a definition that appears after it
export(exported_later);
exported_later :: (fn() -> i32)(i32(99));
```

### What stays ordered

Statements whose **effects** are the module's observable evaluation keep strict
source order — they are not definitions:

| statement | why it is ordered |
| --- | --- |
| `{ a, b } :: import("...")`, `x :: import("...")`, `{ ... } :: import("...")` | loading a module registers its impls and brings names into scope |
| `pragma(...)` | applies to what follows |
| module-level runtime globals — `x := v`, `(g : T) = v` | runtime values initialized in order |
| `comptime(x) : T;` … `x = v;` (declare, then assign) | the declaration is a statement; the assignment fills it |
| `(comptime(x) : T) = v` | an assignment, not a `::` definition |
| `comptime_assert(...)`, an expression statement with a compile-time value | evaluated where written |
| `impl({ ... })` blocks and the bindings inside them | a module *value*; its fields are block-scoped and ordered |
| `::` definitions inside a function body | a block's statements run in order: a local definition is visible from its own line on (declare, then assign, for local functions that call each other) |

A definition forced early sees only the statements that precede the **reference
that forced it**. If `helper` (line 60) uses a name brought in by an import at
line 50, and `caller` at line 30 forces `helper`, the import has not happened
yet and the check fails. Keep imports at the top of the file, as every module
in the standard library does.

Using a name that an ordered statement binds further down is an error, E0906
(`forward reference to "counter" (bound at line 3)`) or E0401 (`Variable "counter"
not found`). Move the statement above the use.

### How definitions are evaluated

Statements are evaluated from top to bottom. A definition that is needed before
its turn is evaluated at that moment, and skipped when its turn comes.

- **Functions.** The signature of `f :: (fn(...) -> R)(body)` is bound before
  the body is evaluated, so functions can call themselves and each other. An
  anonymous `->` or `=>` literal has no signature of its own to bind: write a
  recursive function with `fn`.
- **Cycles.** A constant or a type whose value needs itself is an error that
  prints the chain: `cyclic definition: A (line 2) → B (line 3) → A`.
- **Errors.** A definition that fails reports its own error at its own place. When
  it was evaluated early, a note says so: ``note: `second` (line 4) was evaluated
  here because it is referenced before its definition in the source``.

### Inside an `impl` block

Sibling methods of one `impl(...)` block may call each other in any order
through `self.method(...)` or `Self.method(...)`:

```yo
N :: struct(value : i32);
impl(
  N,
  is_even : (fn(n : i32) -> bool)(cond((n == i32(0)) => true, true => Self.is_odd(n - i32(1)))),
  is_odd : (fn(n : i32) -> bool)(cond((n == i32(0)) => false, true => Self.is_even(n - i32(1))))
);
```

Bare-name references to a sibling method (`callee()` instead of
`self.callee()`) are **not** forward-bound inside an impl block: binding the
sibling as a local name would shadow same-named locals in other method bodies.
Module-level bare names are a different scope and *are* order-independent.

A free function, a generic body or a method of *another* type may use methods
from any later `impl` block or `derive` of a type. From **inside** an `impl`
block of `T`, a method of a later `impl(T, ...)` block or `derive(T, ...)` is
found by its name; a trait bound that only a later `impl` of `T` satisfies is
not.
