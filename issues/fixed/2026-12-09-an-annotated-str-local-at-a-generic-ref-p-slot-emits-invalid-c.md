# A `(rs : &str)` local passed at a `?Sized` generic `&P` slot emits invalid C

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a valid call `show(rs)` with `rs` annotated `&str` fails the C compiler; the unannotated `rs := s.as_str()` compiles, so the workaround is to drop the annotation

**Status when filed:** OPEN

**Found:** 2026-12-09 by the VERDICTS-102 probes (`p5`, `p6`, `p7`; `ToPath`'s lane, STD_RUST_ALIGNMENT P-2). Reproduced on the v0.2.85 seed against develop's std at `2c1dc51ab`. It is not the path trait's: any `generic(P : ?Sized), v : &P` parameter has it (`Path.join`, `HashMap.get`, a `Display`-bounded helper).

## Repro

`issues/repros/2026-12-09-an-annotated-str-local-at-a-generic-ref-p-slot-emits-invalid-c.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
{ Display } :: import("std/fmt");
show :: (fn(generic(P : ?Sized), v : &P, where(P <: Display)) -> String)(
  v.to_string()
);
main :: (fn() -> unit)({
  s := String.from("/tmp/a");
  (rs : &str) = s.as_str();
  println(show(rs));
  rs2 := s.as_str();
  println(show(rs2));
});
export(main);
```

```text
$ yo compile issues/repros/2026-12-09-an-annotated-str-local-at-a-generic-ref-p-slot-emits-invalid-c.yo -o p6
tmp/p6.c:2343:225: error: operand of type '__yo_str' where arithmetic or pointer type is required
tmp/p6.c:3018:105: error: passing '__yo_str *' to parameter of incompatible type '__yo_str'; dereference with *
6 warnings and 2 errors generated.
yo: error: compile: C compiler failed (exit 1) on tmp/p6.c
```

Removing the `(rs : &str)` line (keeping `rs2`) compiles and prints `/tmp/a`. A forwarded `&str` parameter is fine too (probe `p5`).

## Analysis

The two calls pick different specializations of `show`:

```text
__yo_str __yo_v_rs  = ...as_str(&s);
show_..._rtparam0__str_...((__yo_str*)(__yo_v_rs));   // annotated: P := &str, param is `__yo_str*`
__yo_str __yo_v_rs2 = ...as_str(&s);
show_..._rtparam0_str_...((__yo_str)(__yo_v_rs2));    // unannotated: P := str, param is `__yo_str`
```

For the annotated local, generic inference binds `P` to the annotation's whole type `&str` instead of peeling
the reference against the `&P` slot, so the instance takes `&&str`. The argument is then not lent: codegen
casts the `__yo_str` value to `__yo_str*` (the first C error), and inside the instance `to_string` receives the
pointer where `str`'s `Display` wants the fat value (the second). The unannotated local carries the same type,
so the difference is in how the annotated binding's type reaches the `&P` unification — the declared-type path
of a binding and the inferred one disagree on whether the binding is already a reference.

Either fix is consistent: infer `P := str` for both (the binding is a `&str` value, as for `rs2`), or keep
`P := &str` and lend the argument (`&rs`). The first matches what every other `&str` value does at the slot.

## Regression test

None yet; it lands with the fix: the repro as a `tests/` case calling `show(rs)` with the annotated local,
and the same through `Path.join(rs)` and `fs.exists(rs, io)` (both `&P` slots since VERDICTS-102).
