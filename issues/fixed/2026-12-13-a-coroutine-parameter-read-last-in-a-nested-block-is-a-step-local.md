# A coroutine's parameter read last inside a nested block is a C local of the step: leaked at the `yield`, dropped uninitialized at the end

**Severity:** S1 — memory unsafety in a program `yo check` accepts. The first resume's argument is never released, and the resume that reaches the body's end drops a C local that this call of the step never initialized.

## Symptom

This was found on the v0.2.89 C-1 build (`v0289/coro`, before it merged) by C14's test, `try in a coroutine body completes with the failure (C14)` in `tests/coroutines.test.yo`:

```yo
expect :: (fn(line : &String, code : &str) -> Result(unit, HandshakeError))(
  cond(line.starts_with(code) => .Ok(()), true => .Err(.Refused))
);
handshake_try :: (fn(user : String) -> Impl(Coroutine(String)(Yield := String, Return := Result(Session, HandshakeError))))(
  coro({ user }(greeting : String) => {
    try(expect(&greeting, "220"));
    hello := yield(`HELO ${user}`);
    try(expect(&hello, "250"));
    .Ok(Session(user : user))
  })
);
```

Resuming with `"220 hi"` and then `"500 no"`, built with `--sanitize address`, gives:

```text
==1029975==ERROR: LeakSanitizer: detected memory leaks
Direct leak of 6 byte(s) in 1 object(s) allocated from:
SUMMARY: AddressSanitizer: 6 byte(s) leaked in 1 allocation(s).
```

The emitted step declares `greeting` as its own C local, `__yo_t_… __yo_v_greeting;`, and fills it in state 0. Nothing drops it before the `yield`. At the body's end, in state 1, the step calls the drop on `&(__yo_v_greeting)`, but that call of the step never wrote the local.

If the same body is written with `cond(greeting.starts_with("220") => (), true => return(…))`, `greeting` becomes a frame field and the program is ASan-clean.

## Root cause

Frame layout (`compute_cross_boundary_variables`, `src/codegen/async/state-machine.yo`) gives a local a field when its live range crosses a suspension. A `String` lives to its scope-end drop.

The liveness walk declares the locals a body binds (`:=`, pattern binders). It never declared the coroutine's parameter, which is bound as the body is entered. With no declaration, the layout fell back to the range of a result temporary that shares the name.

In the `try` form that temporary is noted inside the `try` lowering's block. Its "scope end" is therefore that block's end, which comes before the `yield`, so the parameter got no field. In the `cond` form the temporary sits at the body's top level, which is why that form worked.

## Fix

`compute_cross_boundary_variables` takes `entry_locals`, the locals bound as the body is entered. `frame_cross_boundary` passes the coroutine's parameter local (`src/codegen/exprs/gen.yo`), and an `io.async` block passes none.

Each entry local is declared at the body's first position, with the whole body as its scope. A parameter with drop glue (or whose address is taken) therefore lives to the body's end and crosses every `yield`. A `Copy` parameter keeps its last-use range.

## Tests

In `tests/coroutines.test.yo`, which runs under ASan by default:
- `try in a coroutine body completes with the failure (C14)`. Before the fix it fails with the leak above.
- `try inside a coroutine's loop drops the live locals and completes (C14)`.
