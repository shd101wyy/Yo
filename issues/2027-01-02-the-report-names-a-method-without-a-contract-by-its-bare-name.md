# `--report` names a method without a contract by its bare name

**Severity:** S3: two types with a method of one name cannot be told apart in the report, and `--explain Type.method` says that there is no such function.

Found on 2027-01-02 while the guide of `docs/en-US/FORMAL_VERIFICATION.md` was written, with a compiler of the v0.3.0 docs base.

```yo
Tank :: struct(_level : u32, _size : u32);
impl(
  Tank,
  room : (fn(self : &Self) -> u32)(self._size - self._level),
  free : (fn(self : &Self, ensures(r <= self._size)) -> (r : u32))(self._size - self._level)
);
use :: (fn(t : &Tank) -> bool)(t.room() == t.free());
export(use);
```

`yo check tmp/fixme.yo --report` prints

```text
tmp/fixme.yo:4:47: room: overflow: runs (no proof was found)
tmp/fixme.yo:5:38: Tank.free: ensures: proved
tmp/fixme.yo:5:79: Tank.free: overflow: runs (no proof was found)
```

`room` has no contract and is listed without its type, and `free` has one and is listed as `Tank.free`. `--report --explain Tank.room`:

```text
yo: error: check: no function named `Tank.room` has a check in the files given
```

`--explain room` finds it.

## Cause

Not traced to a line. The name with the type seems to be kept with the contract of a function, and a function without one falls back to its own name.

## Direction

Take the name from the `impl` for every method. A CLI case with both methods, and `--explain` of each.
