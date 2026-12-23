# A `match` payload that holds references freezes nothing in its arm

**Severity:** S1: safe code that `yo check` accepts reads freed memory (heap-use-after-free).

**Found:** 2026-12-23, by lane `array-origins`, from the origin-totality finding on `src/kernel/native.yo:184` (`match(v.split_once(" : "), .Some(p) => …)`). v0.2.92 accepts it.

**Fixed:** 2026-12-23.

## Reproducer

```yo
{ String } :: import("std/string");
main :: (fn() -> unit)({
  mut(s) := String.from("abc : defgh");
  match(
    s.as_str().split_once(" : "),
    .Some(p) => {
      s = String.from("xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx");
      if(p.1 != "defgh", {
        __yo_panic("dead");
      });
    },
    .None => ()
  );
});
export(main);
```

`yo check` exits 0. Compiled with v0.2.92, `--optimize 0 --sanitize address`, and run: `AddressSanitizer: heap-use-after-free`. A `push_str` in place of the assignment, and `v := s.as_str(); match(v.split_once(…), …)`, do the same.

`.Some((a, b)) => …` over the same scrutinee is E0911, and so is every use of `p` after the `match` (`h = .Some(p)`, `l.push(p)`, the arm's value).

## Root cause

`src/evaluator/exprs/match.yo` registers the places of a payload that is itself a reference (`.Some(r)` over `Option(&T)`) as frozen while the binding is live. A payload that is a value which holds references, here `Tuple(&str, &str)`, only got the record of what it holds (`note_ref_payload_held`). That record serves the reads that carry `p` elsewhere; no access of `s` looks at it.

The origin-totality audit reported the site because nothing had asked for the scrutinee's origin when the binding was made.

## Fix

`local_borrow_register_match_held` (`src/evaluator/utils.yo`) freezes each place the payload holds, in its own mode, for a copied part and for a moved one. The audit now runs after the origin is computed.

Rows: `tests/origins/unsound/match-held-payload-*.yo`.
