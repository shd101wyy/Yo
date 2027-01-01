# `json.parse` and `toml.parse` recurse once for each open bracket, without a limit

**Severity:** S2 — a short input of nothing but `[` ends the program with SIGSEGV. The input of a server comes from others, so a request can end it. With the 8 MiB stack of VERDICTS-142 for `main` and 2 MiB for other threads, 2 KB are enough at `-O0`.

**Found:** 2027-01-01, by the trial of the stack sizes of VERDICTS-142 A2.

**Status:** fixed in v0.2.100.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
json :: import("std/encoding/json");

main :: (fn() -> unit)({
  mut(s) := String.new();
  mut(i) := i32(0);
  while(i < i32(300000), {
    s.push_str("[");
    i = (i + i32(1));
  });
  match(json.parse(s.as_str()), .Ok(_) => println("parsed"), .Err(_) => println("refused"));
});
export(main);
```

Expected `refused`. At `-O0` the program ends with exit status 139, on the 1 GiB stack that `main` has today.

The deepest nesting `[[…1…]]` that parses and is dropped again, on Linux x86_64 (v0.2.99 tree, `1f7c4027f3`):

| | C `-O0` | LLVM `-O0` | C `-O2` | LLVM `-O2` |
| --- | --- | --- | --- | --- |
| JSON, 8 MiB | 1,712 | 2,032 | 19,328 | 8,960 |
| JSON, 2 MiB | 420 | 500 | 4,800 | 2,224 |
| TOML, 8 MiB | 1,400 | 1,600 | 11,328 | 3,968 |
| TOML, 2 MiB | 348 | 396 | 2,816 | 984 |

## Cause

`_parse_value` (`std/encoding/json.yo`) and the value parser of `std/encoding/toml.yo` call themselves for each element of an array or a
table, and nothing counts the depth. A level takes 4.9 KB (JSON) and 6 KB (TOML) at `-O0`.

## Fix

- Both parsers count the arrays and objects (tables) that are open, and the 129th is `NestedTooDeep(limit, pos)`. 128 is the default of Rust's
  `serde_json`. In TOML a dotted key and a header are levels too, one for each table they name, since the tree is as deep whatever
  the spelling.
- `Regex.new` has the same limit for groups. Its parser kept a list instead of the stack, but the compiler of the pattern and the drop of its tree
  recursed.
- A long pattern recursed without any nesting: `a|b|c|…` was a tree as deep as it has alternatives, and the matcher followed `a{0,20000}` with a call for
  each copy. The tree of the alternatives is balanced now, and the matcher keeps the branches it has still to follow on a list.
- `std/encoding/html`, `csv`, `percent`, `std/url` and `std/http` do not recurse over their input. `std/glob` did, see
  [its issue](./2027-01-01-a-glob-pattern-recurses-once-for-each-double-star.md).

Test: `tests/encoding/parse-depth.test.yo` (128 levels on a `Thread`, 129 refused with the position, 300,000 open brackets refused).
