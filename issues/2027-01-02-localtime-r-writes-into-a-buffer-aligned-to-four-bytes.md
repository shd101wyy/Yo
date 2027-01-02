# `localtime_r` writes into a buffer aligned to four bytes

**Severity:** S3: undefined in C, with no wrong answer seen.

**Status: OPEN.** Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies, by reading.

`_local_utc_offset` (`std/time/datetime.yo`) gives `localtime_r` (on Windows `_localtime64_s`) an `Array(i32, 16)` as the `struct tm`. On Linux and macOS `struct tm` ends with a `long` and a pointer, so it is aligned to 8 bytes, and the array need only be aligned to 4. Its size, 64 bytes, is enough.

## Fix

Take the buffer as `Array(i64, 8)` and read the fields through a pointer to `i32`.
