# A reference local lent to a `& &(T, static)` parameter is accepted whatever it holds

**Severity:** S1: safe code reads freed memory, and `yo check` accepts it.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/captured-static-reference.yo` (E0923), `tests/origins/facts/review/reference-local-lent-as-static.yo` (E0923).

Found on 2026-12-26 by lane loans-solve, with the twin of a program about captured references. The released v0.2.93
accepts it, and so does the tree checker of combined-13 (3a0f2b8b0f). The loans pass refuses it (E0923, rule N3).

## Reproducer

`tests/origins/facts/review/reference-local-lent-as-static.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Out :: struct(at : Option(&(String, static)));
keep :: (fn(s : & &(String, static), out : &mut Out) -> unit)({
  out.at = .Some(s.*);
});
pass :: (fn(g : &String, out : &mut Out) -> unit)({
  r := g;
  keep(&r, out);
});
main :: (fn() -> unit)({
  mut(out) := Out(at : .None);
  {
    s := String.from("a string of the heap that is long enough to be allocated");
    pass(&s, &mut out);
  };
  t := String.from("another string of the heap, also long enough to be allocated");
  match(out.at, .Some(k) => println(k), .None => ());
  println(&t);
});
export(main);
```

`main` prints the bytes of a freed string. With `--sanitize address --optimize 0`:

```text
==1187898==ERROR: AddressSanitizer: stack-use-after-return on address 0x72b28c3ff220
READ of size 24 at 0x72b28c3ff220 thread T1
```

The capture of `g` in a closure that does the same is accepted too (`captured-static-reference.yo`).

## Root cause

Observed only. The parameter's inner origin is `static`, so the argument has to be a place that holds a `static`
reference. `r` is a local whose type is inferred, and nothing compares what it holds (`g`'s origin) with the inner
origin of the slot. `issues/fixed/2026-12-22-a-reference-local-lent-beside-a-spelled-holder-is-judged-by-its-own-place.md`
is the same confusion of the two levels on a right program.
