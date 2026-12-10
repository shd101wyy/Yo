# A static `&&str` payload passed bare to a reference-to-reference parameter is E0601

**Severity:** S2. A correct program is rejected. A by-value `match` payload `q : &(&(str, static))` passed whole to a
parameter `rr : &(&(str, static))` (or `&(&str)`) is E0601 "Cannot unify incompatible types". This is the natural
spelling over `ArrayList(&(str, static)).get(i)`, which is an `Option(&&str)` since
`issues/fixed/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md`.

Found 2026-12-10 by the v0.2.87 lane `refcollapse`. It reproduces on a develop build at 11fb9c773.

## Reproducer

`issues/repros/2026-12-10-a-static-str-reference-payload-passed-bare-to-a-reference-to-reference-parameter-is-e0601.yo`:

```yo
{ assert } :: import("std/assert");
pa :: (fn(rr : & &(str, static)) -> usize)(rr.*.len());
f :: (fn(o : Option(& &(str, static))) -> usize)(match(o, .Some(q) => pa(q), .None => usize(0)));
main :: (fn() -> unit)({
  s := "abc";
  assert(f(.Some(&s)) == usize(3), "the payload is passed whole");
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types:
Expected: "&str"
Given: "&&str"
  --> issues/repros/2026-12-10-a-static-str-reference-payload-passed-bare-to-a-reference-to-reference-parameter-is-e0601.yo:3:75
```

What checks:

- The same payload over a non-static `Option(&(&str))` into `rr : &(&str)`.
- A typed copy first: `(q2 : &(&(str, static))) = q; pa(q2)`.
- A borrowed match, `match(o, .Some(q) => pa(q.*), …)` over `o : &Option(…)`.
- `Option(&(&i32))` into `rr : &(&i32)`.

## Root cause (not located)

The message comes from `check_argument_for_parameter`'s comptime-literal arm (`src/evaluator/calls/helper.yo`, the
`arg_is_comptime_lit` check). The argument's type is therefore read as a comptime string type
(`is_comptime_string_type`), not as the reference `&&(str, static)`. The `static` origin makes the difference:
the payload's type reaches the argument check in a form that `t_refine_inner` takes to `ComptimeString`. The next
step is to print `arg_ty`'s node kind at that arm for `q`.

## Test

The fix adds the reproducer's `f` as a row of `tests/collections/getters-lend.test.yo` ("ArrayList(&str).get lends a
`&&str`"), passing the payload of `xs.get(i)` to a `&(&(str, static))` parameter.
