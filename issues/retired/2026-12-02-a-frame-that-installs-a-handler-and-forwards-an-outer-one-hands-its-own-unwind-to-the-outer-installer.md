# A frame that installs a handler and forwards an outer one hands its own `unwind` to the outer installer

**Status:** RETIRED 2026-12-08 (lane v86-e5, ERRORS_AS_VALUES E-5): `ctl` and `unwind` are deleted, and with them the mechanism this bug lives in; a failure is a `Result` value now.

**Severity:** S1 — a frame's own handler unwinds, and instead of that frame returning the handler's value, the outer frame that installed the forwarded handler returns early with an empty result: the program prints a wrong value with rc 0, and when the two result types differ one is read as the other.

- Filed: 2026-12-02 by lane v83-e2 (ERRORS_AS_VALUES E-2), while writing the handler half of `tests/errors-as-values-styles.test.yo`. Reproduced with a stage 1 of develop `4aed994b4` (v0.2.82 + `try`).
- Status: open, not fixed: retired with the mechanism at E-5 of [`plans/reference/ERRORS_AS_VALUES.md`](../../plans/reference/ERRORS_AS_VALUES.md) (§3, amendment 1: no mechanism fixes). It moves to `issues/retired/` with E-5.
- Related: the mirror image of `issues/retired/2026-11-28-a-frame-that-installs-a-handler-catches-an-outer-frames-unwind.md` (F1), where the inner installer catches the outer handler's unwind. Here the inner installer's own unwind is taken by the outer installer.

## Reproducer

```yo
{ Exception } :: import("std/error");
{ String } :: import("std/string");
{ println } :: import("std/fmt");
/// Catches its own throw: `unwind` ends this frame with `.None`.
inner :: (fn(x : i32, exn : Exception) -> Option(i32))({
  own := Exception(throw : (_e -> unwind(Option(i32).None)));
  cond(
    (x < i32(0)) => exn.throw(dyn(Box.new(String.from("negative")))),
    (x == i32(0)) => own.throw(dyn(Box.new(String.from("zero")))),
    true => Option(i32).Some(x)
  )
});
middle :: (fn(x : i32, exn : Exception) -> i32)(match(inner(x, exn), .Some(v) => v, .None => i32(99)));
outer :: (fn(x : i32) -> String)({
  printed := Exception(throw : (e -> unwind(`error: ${e.to_string()}`)));
  `value ${middle(x, printed)}`
});
main :: (fn() -> unit)({
  println(`[${outer(i32(5))}]`);
  println(`[${outer(i32(0))}]`);
  println(`[${outer(i32(-1))}]`);
});
export(main);
```

```text
$ yo compile tmp/fixme.yo -o p && ./p
[value 5]
[]
[error: negative]
```

The second line should be `[value 99]`: `own`'s unwind ends `inner` with `.None`, `middle` maps it to 99. `outer`'s result is the empty string instead, so the unwind reached `outer`'s installation.

## Root cause (not fixed)

The unwind's target is the frame whose body holds the handler literal (`unwind_origin_id`, `issues/fixed/unwind-from-a-handler-installed-inside-io-async-exits-main-with-rc-0.md`). `inner` both installs `own` and receives `exn`, so its calls are emitted as propagating frames for the forwarded handler; the escape flag set by `own`'s unwind is read on `inner`'s exit as an escape in flight, and `middle`, a plain forwarding frame, passes it up to `outer`, whose installation catches it with no value of its own type in the buffer. The install-site decision is the same guess F1 and F4 describe. With errors as values the shape cannot be written: `own` is a `match` arm in `inner`.
