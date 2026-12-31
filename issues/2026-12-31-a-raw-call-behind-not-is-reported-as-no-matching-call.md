# A raw call behind `!` is reported as "No matching call"

**Severity:** S3: refused rightly, with a message that hides the reason (E1001) and the help (`unsafe(...)`).

```yo
zero :: (fn(p : *i32) -> bool)(unsafe(p.*) == i32(0));
main :: (fn() -> unit)({
  x := i32(0);
  p := unsafe(addr_of(x));
  _y := !zero(p);
});
export(main);
```

```text
error[E0610]: No matching call found with arguments:
!(zero(p))
```

`y := zero(p)` gives the right one: "E1001: The call `zero(p)` is a raw operation: it must be written inside `unsafe(...)`." Seen with
v0.2.97.

## Root cause

Not looked for. The operator pairs of the prelude are tried one after the other, and the error of an argument is lost with the candidate.
