# A `c_include` without brackets or quotes around the header is reported at a member

**Severity:** S3: the program is refused, as it must be, and the message says nothing of the cause.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: open. In v0.2.98 as well.

```yo ignore
c_include("mac.h", TOTAL : i32);
```

```text
error[E0638]: `TOTAL` is not declared as mac.h declares it
note: the C compiler says: use of undeclared identifier 'TOTAL'
```

The header is there. The text is put after `#include` as it stands, `#include mac.h`, which is no C: a header is written `"<mac.h>"` or `"\"mac.h\""`.

## Fix direction

Refuse a header text that is neither `<…>` nor `"…"` where the `c_include` is evaluated, and say the two forms. `issues/2026-12-25-e0638-for-a-name-the-header-lacks-reads-as-a-wrong-type.md` is the neighbour: a name that the header does not have.
