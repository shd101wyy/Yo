# A `--std-path` spelled with `..` is not the std tree

**Severity:** S3 (a std copy reached through `..` loses its std-tree rules; the default `./std` and an absolute path work)

**Status:** fixed in the UA-A branch (`v0292/ua-a`): `_lex_abs_path` normalizes the path lexically.

## Reproducer

```sh
cp -r std ../stdcopy
yo check ../stdcopy/collections/array-list.yo --std-path ../stdcopy
```

## Error

```text
error[E0407]: "__yo_calloc" starts with `__yo_`, the compiler's namespace: a name there is a compiler builtin or a runtime symbol the compiler owns, so this declaration could never be what a call reaches.
```

The same root cause drops every other std-tree rule for the copy: the D6 runtime-extern exemption and, under
VERDICTS-112, rule P's std reading of `__yo_*` calls (`yo fix --unsafe-wraps` wrapped `malloc(...)` and
`__yo_ptr_eq(...)` calls in std).

## Root cause

`_is_std_module_path` (`src/evaluator/memory-safety.yo`) compares the absolutized module path with the
absolutized std root. `_lex_abs_path` joined a relative path onto the working directory without resolving
`..`, so the root was `<cwd>/../stdcopy` while a demand-loaded std module carries
`file://<parent>/stdcopy/...`; the prefix test failed for every std module.

## Fix

`_lex_abs_path` returns `Path.normalize()` of the joined path (lexical, like the rest of the function).
Test: `tests/internal/memory-safety-paths.test.yo`, "lex_abs_path: `..` resolves lexically".
