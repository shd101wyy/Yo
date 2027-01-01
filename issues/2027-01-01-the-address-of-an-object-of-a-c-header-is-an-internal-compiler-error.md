# The address of an object that a C header declares is an internal compiler error

**Severity:** S2: a valid program is refused by the backend, with a message that says it is a bug of the compiler. Nothing runs wrong.

**Status:** OPEN. Found 2027-01-01 by the prover's fourth reader; the v0.2.100 branch does it.

## Reproducer

`gi.h`:

```c
static long long gi = 7;
```

```yo
{ println } :: import("std/fmt");
c_include("\"gi.h\"", gi : i64);
main :: (fn() -> unit)({
  p := unsafe(addr_of(gi));
  println(unsafe(p.*));
});
export(main);
```

`yo compile main.yo -I .`:

```
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: refused
```

With `--backend llvm` it is E1510. Reading `gi` works, and so does lending it, `f(&gi)`.

**Workaround:** a function in a C file that returns the address, bound with `c_include`.

## Cause

Not examined: the lowering to YIR has no place for a header's object under `addr_of`. A name of a header may be a macro that is no object (`SUMM : i64`), whose address C refuses too, so the repair needs an answer for that.
