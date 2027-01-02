# A JSON object with fewer values than keys is read out of bounds

**Severity:** S1: a read past the end of a buffer in a program without `unsafe`. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
v := JsonValue.Object(keys, values); // 33 keys, 1 value
println(v(String.from("z")).is_null()); // the last key
```

```text
ERROR: AddressSanitizer: heap-buffer-overflow
READ of size 56
```

## Root cause

`JsonValue.Object` is a public variant over two lists. The parser fills them in step, and `v(key)` built on that: it found the key's place and read the value there through a raw pointer. A program that builds the variant by itself may give lists of different lengths.

## Fix

`v(key)` checks the place against the number of values, and panics ("the key has no value"). The `&mut` form read through a checked index already.

Test: the CLI case `json-object-with-fewer-values-than-keys-panics`.
