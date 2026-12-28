# A method on a field of a borrowed closure parameter gets a const pointer

**Severity:** S2 — a valid program does not compile: clang refuses the emitted C. Taking the elements by value
(`into_iter()`) avoids it.

Found 2026-12-28 on Linux x86_64 with a compiler of v0.2.95, in a change to `src/cli.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(pairs) := ArrayList(Tuple(String, String)).new();
  pairs.push((String.from("a"), String.from("b")));
  text := pairs.iter().fold(String.from("a c"), (out, named) => out.replace(named.0.clone(), named.1.as_str()));
  println(&text);
});
export(main);
```

```text
a.c:3971:57: error: passing 'const __yo_t_12696979846717514022 *' to parameter of type '__yo_t_12696979846717514022 *'
discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
 3971 |   __yo_str __yo_seq_0 = yo_id_7477435786147375051000000((&((*__yo_v_named)._1)));
```

It should print `b c`. The same call on a named function's parameter (`fn(named : &Tuple(String, String))`) compiles.

## Root cause

Not looked for. The closure's `named` is a pointer to const in C, and the field's address that `as_str` takes keeps the
const; `issues/fixed/2026-12-20-a-cell-reached-through-a-shared-reference-is-passed-as-a-const-pointer-to-a-non-const-parameter.md`
is the same C error at another place.
