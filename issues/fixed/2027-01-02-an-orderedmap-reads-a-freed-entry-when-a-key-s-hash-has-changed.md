# An `OrderedMap` reads a freed entry when a key's hash has changed

**Severity:** S1: a use after free in a program without `unsafe`. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

A key whose `hash` reads a shared cell is stored under one hash, the cell changes, and the entry is removed:

```yo ignore
_ := m.insert(K(s : name, salt : Rc.clone(mine)), i32(1));
mine.*.set(u64(2));
println(m.remove(&probe).is_some()); // true
println(m.contains_key(&probe)); // reads the entry that is gone
```

```text
ERROR: AddressSanitizer: heap-use-after-free
READ of size 39
```

## Root cause

`OrderedMap` holds its entries in a list, and beside it an index from a key's hash to the positions in the list. `remove` takes the hash of the stored key again to find the position record; with another hash it finds none, and the record stays. `_find_among` then read the entry at that position through a raw pointer, without a look at the length.

`Hash` and `Eq` are code of the key's type, so std may not build memory safety on their answers. `HashMap`, `BTreeMap` and `PriorityQueue` were run with a hash or an order that lies, and read nothing they should not.

## Fix

Each position is checked against the length before the entry is read, and the entry is read by an index that is checked as well. What a map finds for a key whose hash changed remains unspecified.

Test: `tests/collections/ordered-map.test.yo` ("a key whose hash changed leaves no position past the entries").
