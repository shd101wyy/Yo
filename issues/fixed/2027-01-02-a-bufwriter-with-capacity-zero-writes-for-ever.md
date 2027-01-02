# A `BufWriter` with capacity 0 writes for ever

**Severity:** S3: a program that asks for a buffer of no bytes hangs in its first `write`.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
w := BufWriter(W).with_capacity(inner, usize(0));
io.await(w.write("abc".as_bytes(), io)); // never returns
```

## Root cause

`write` flushes and tries again while the buffer has no room, and a buffer of no bytes never has any. `BufReader.with_capacity(inner, usize(0))` asked its stream for 0 bytes, got 0, and reported the end of the stream.

## Fix

Both wrappers work with at least one byte.

Test: `tests/io/bufio.test.yo` ("a wrapper made with capacity 0 works, one byte at a time").
