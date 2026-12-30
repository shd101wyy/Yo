# Rule V8 reports a variant that is not stated after a match whose patterns look through an `Rc`

**Severity:** S3 (a false report of the validator of lowered bodies; the C is right and nothing leaks)

**Status:** open.

`bash scripts/yir-lower-all.sh --only src` was red with 55 findings of rule V8 in the compiler's own bodies, and v0.2.96 has
the same 55, file by file. These nine are false by the reading below. The other 46, of the class `leak`, are
`2026-12-29-a-drop-at-the-end-of-a-match-over-a-lent-try-is-not-seen-by-the-borrow-checkers.md`.

| Class | Body | Count |
| --- | --- | --- |
| variant-not-stated | `src/build-runner.yo:2786` | 1 |
| variant-not-stated | `src/evaluator/builtins/contracts.yo:5560` (`_dot_arg1_is`) | 1 |
| variant-not-stated | `src/evaluator/builtins/pragma.yo:56` | 2 |
| variant-not-stated | `src/evaluator/builtins/pragma.yo:86` | 2 |
| variant-not-stated | `src/evaluator/values/impl-header.yo:220` | 1 |
| variant-not-stated | `src/lsp/definition.yo:222` | 1 |
| variant-not-stated | `src/verifier/lean/data.yo:122` | 1 |

A tenth came with the printer of the starts of futures: `src/codegen/yir/starts.yo:91` (`_cell_of`), a `match` over a tuple of two `Option`s.
Its last arm is reached with a `.Some` that no arm took, in the same way.
An eleventh is of the same shape: `src/evaluator/loans/ties.yo:195` (`_tie`).

An eleventh came with the ties of an impl's bounds: `src/evaluator/loans/ties.yo:193` (`_tie`), a `match` over a tuple of two `Option(VariableSlot)`,
the same shape. A program with its four arms over two `Option`s of a struct with a `String` gives the same report; called for every arm, it
ends with 0 and leaks nothing, printed from the tree and from the lowered body.

The positions are those of 217fbda619. `tests/yir/V8-KNOWN.tsv` has the counts by file, and the script fails when one differs.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
T :: enum(Bits(n : u32), Name(s : String));
is_bits :: (fn(xs : &ArrayList(Rc(T))) -> bool)(
  match(
    xs.get(usize(1)).cloned(),
    .Some(Rc(.Bits(_))) => true,
    .Some(Rc(.Name(..))) => false,
    .None => false
  )
);
main :: (fn() -> unit)({
  mut(xs) := ArrayList(Rc(T)).new();
  xs.push(Rc.new(T.Bits(n : u32(3))));
  xs.push(Rc.new(T.Name(s : String.from("a long name on the heap of the term"))));
  println(&is_bits(&xs));
});
export(main);
```

`YO_YIR=survey yo check` prints

```text
[yir] V8 variant-not-stated: body fixme.yo:6:3: _2 holds an enum at s33, where its storage ends, and the body does not state its variant there: it leaks unless the variant has nothing to drop at s33
```

The program compiled with `--sanitize address` ends with 0 and reports no leak (Linux, `detect_leaks=1`). The seven bodies of
the compiler were not run under a leak checker one by one.

## Root cause

The lowered body tests the arms one after the other. The last arm (`.None`) is lowered without a test, since the match is
exhaustive. It is reached from two places: where the value is no `.Some`, and where it is a `.Some` whose `Rc` holds neither
a `Bits` nor a `Name`. The second cannot happen, and the body does not say so: V8 sees a path on which `_2` is a `.Some` that
no arm took and nothing dropped.

## Repair

Say it in the body: where the tests of an inner enum have covered each of its variants, the way out of the last one is
unreachable, and no jump to the next arm. A backend that reads the lowered bodies then has one dead branch less too. Raising V8's tolerance
instead would hide a real leak of the same shape.
