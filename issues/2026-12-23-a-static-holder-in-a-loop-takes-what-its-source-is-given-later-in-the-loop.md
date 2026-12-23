# A `static` holder in a loop takes what its source is given later in the loop

**Severity:** S1: safe code that `yo check` accepts reads a dead local (stack-use-after-scope).

**Found:** 2026-12-23, by lane `array-origins`, while judging copies of a static reference. v0.2.92 accepts it, and so does the tree.

## Reproducer

`issues/repros/2026-12-23-a-static-holder-in-a-loop-takes-what-its-source-is-given-later-in-the-loop.yo`, in short:

```yo ignore
_run :: (fn(g : &(T, static)) -> unit)({
  (mut(h) : Option(&(T, static))) = .None;
  {
    xs := T(n : i32(7), m : i32(0));
    (mut(z) : Option(&T)) = .Some(g);
    (mut(i) : i32) = i32(0);
    while(i < i32(2), i = (i + i32(1)), {
      h = z;
      z = .Some(&xs);
    });
  };
  match(h, .Some(v) => _see(v), .None => ());
});
```

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run:

```text
ERROR: AddressSanitizer: stack-use-after-scope
READ of size 8
```

A by-value call, `keepv(z, &mut h)` with `s : Option(&(T, static))`, and a list, `h = .Some(z(usize(0))); z.push(&xs);`, are accepted too, and the list form also reads the dead local under ASan. The same assignment after an `if` that stores `&xs` is E0923, so only the back edge is missed.

## Root cause (read, not traced)

`_static_offending_root` (`src/evaluator/utils.yo`) judges `h = z` by what `z` was given up to that point of the text. The loop's end judges the copies made in the body again (`_lb_loop_check_copies`), but only against lifetimes. `h` is declared over `static`, so it is no holder there, and nothing asks the `static` question again.

## Fix

Record each `static` check that a loop body passes as a sink (`LbLoopSink`), and repeat it at the loop's end with what the body gave the holder after it.

## Related

A reference bound once (`a := g`) counts as static only when nothing after the binding can give it another referent (`_refers_to_static`), so it does not widen this hole: `tests/origins/unsound/static-below-reference-copy-rebound.yo`.
