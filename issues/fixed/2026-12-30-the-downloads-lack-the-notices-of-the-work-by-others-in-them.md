# The downloads lack the notices of the work by others in them

**Severity:** S2 — every published archive and every portable C file up to v0.2.96 passes on code under MIT, BSD and the
Unicode licence without the notice that these ask for.

Found 2026-12-30 by an audit of the v0.2.96 downloads. A reading of licence texts, not legal advice.

## What was missing

| Piece | In | Asked for |
| --- | --- | --- |
| musl | `bin/yo`, Linux | its MIT notice |
| linkify-it, markdown-it, markdown-it-emoji, mime-db, uc.micro, crossnote | `bin/yo` through markdown-yo, and the portable C | their MIT and NCSA notices |
| Unicode data | `std/string/unicode.yo`, `bin/yo`, the portable C | its notice |
| WHATWG's character names | `std/encoding/html-entities.yo`, `bin/yo`, the portable C | the BSD-3-Clause notice |
| OpenSSL | `bin/yo`, Linux | the Apache text was there as Yo's own licence, but nothing named OpenSSL |

The archives also held all of the mimalloc submodule: its `docs/` has Doxygen's scripts, some marked GPL-2.0, with no copy
of that licence.

Seen in the files: `strings bin/yo` prints `OpenSSL 3.3.7 7 Apr 2026` and `/home/buildozer/aports/main/musl/src/musl-1.2.5` on
Linux, and `accessible-icon` (a table of markdown-yo) on every platform.

## Fix (v0.2.98)

`THIRD-PARTY-NOTICES.txt` holds the texts. `scripts/assemble-bundle.sh` packs every archive with it, and with mimalloc's
`include/`, `src/` and `LICENSE` alone; `scripts/pack-portable-c.sh` puts it on top of the portable C.

Gate: `scripts/check-notices.sh`, on the tree in CI's `tree-hygiene` and on each archive before it is packed. It fails when
the file or mimalloc's licence is not in the archive, and when the file names another version of markdown-yo, Alpine, Lean
or Unicode than the one in use. For v0.2.97 the file is attached to the release by hand.
