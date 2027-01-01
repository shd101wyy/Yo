# A `c_include` without brackets or quotes around the header is reported at a member

**Severity:** S3: the program is refused, as it must be, and the message says nothing of the cause.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: fixed in v0.2.100. Releases to v0.2.99 have it.

```yo ignore
c_include("mac.h", TOTAL : i32);
```

```text
error[E0638]: `TOTAL` is not declared as mac.h declares it
note: the C compiler says: use of undeclared identifier 'TOTAL'
```

The header is there. The text is put after `#include` as it stands, `#include mac.h`, which is no C: a header is written `"<mac.h>"` or `"\"mac.h\""`.

## Fix

The `c_include` is refused where it is evaluated, so `yo check` says it too: E0638, ``the header `mac.h` has neither brackets nor quotes around it``, with the two forms in the help. Test: the CLI case `a-headers-type-has-the-size-that-c-says`.

`issues/2026-12-25-e0638-for-a-name-the-header-lacks-reads-as-a-wrong-type.md` is the neighbour, a name that the header does not have. It stays open.
