# A call in a loop lends a `static` holder what its source is given later in the loop

**Severity:** S1: safe code that `yo check` accepts reads a dead local (stack-use-after-scope).

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/static-holder-in-a-loop.yo` (E0911), `tests/origins/facts/review/static-holder-in-a-loop-call.yo` (E0912), `tests/origins/facts/review/static-holder-in-a-loop-list.yo` (E0912).

**Found:** 2026-12-23, by lane `array-origins`, while judging copies of a static reference. v0.2.92 accepts it.

## Reproducer

`issues/repros/2026-12-23-a-static-holder-in-a-loop-takes-what-its-source-is-given-later-in-the-loop.yo`, in short:

```yo ignore
keepv :: (fn(s : Option(&(T, static)), h : &mut Option(&(T, static))) -> unit)({
  h.* = s;
});
_run :: (fn(g : &(T, static)) -> unit)({
  (mut(h) : Option(&(T, static))) = .None;
  {
    xs := T(n : i32(7), m : i32(0));
    (mut(z) : Option(&T)) = .Some(g);
    (mut(i) : i32) = i32(0);
    while(i < i32(2), i = (i + i32(1)), {
      keepv(z, &mut h);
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

The same program with the assignment `h = z` in place of the call, and the list form
(`h = .Some(z(usize(0))); z.push(&xs);`), are E0911 now
(`tests/origins/unsound/static-holder-assigned-in-a-loop.yo`,
`static-holder-given-a-list-element-in-a-loop.yo`).

## Root cause

The by-value parameter is `Option(&(T, static))`, and the argument is judged by what `z` was given up to that
point of the text. The loop's end judges the assignments the body made against `static` again, not the arguments
of its calls.

## Fix

Open: judge the arguments of the body's calls against `static` at the loop's end too.
