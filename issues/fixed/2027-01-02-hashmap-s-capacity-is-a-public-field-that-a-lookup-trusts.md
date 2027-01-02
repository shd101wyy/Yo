# `HashMap`'s `capacity` is a public field that a lookup trusts

**Severity:** S1: a program without `unsafe` reads far outside the table. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
mut(m) := HashMap(i32, i32).new();
_ := m.insert(i32(1), i32(1));
m.capacity = usize(1048576);
println(m.contains_key(&i32(99)));
```

```text
AddressSanitizer:DEADLYSIGNAL
SUMMARY: AddressSanitizer: SEGV
```

## Root cause

`capacity`, `size`, `k0` and `k1` were public fields, so any caller that had the map by `&mut` could write them. Every lookup takes `hash % capacity` as an index into the control bytes, through a raw pointer, and `insert` decides by `size` whether it must grow.

## Fix

The four fields are `_capacity`, `_size`, `_k0` and `_k1`, private to `std/collections`. The methods `capacity()`, `k0()` and `k1()` read them; `len()` was there already. Another spelling is E0406, or E0405 for the private name.

Tests: `tests/collections/hash-map.test.yo` ("capacity() is the bucket count the map grew to" and the two rejections after it).
