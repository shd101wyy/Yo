# The toolchain archives lack the licences of the work by others inside LLVM

**Severity:** S3 — `NOTICES/` of the two archives of `toolchain-22.1.8-1` has LLVM's own licence and not the texts of the code
by others that LLVM and GCC's C++ library bring into `yo-cc`.

Found 2026-12-30. Not in `NOTICES/`: xxHash (BSD-2-Clause), BLAKE3 (CC0-1.0 or Apache-2.0), Henry Spencer's regex (BSD),
OpenBSD's `strlcpy` (ISC), ConvertUTF and the character data of Unicode, MD5, and the notices of Hewlett-Packard and Silicon
Graphics in the headers of GCC's C++ library. LLVM's `LICENSE.TXT` says that such code names its terms in its own files, and
the archive has no source files.

The GPL-3.0 itself is not there either, beside `gcc-runtime-exception.txt`. By our reading the exception makes it
unnecessary for a program linked with the C++ library; it is added because it costs nothing.

## Fix

- The archives cannot change: every `yo` that pins them checks their SHA-256. The texts go beside them, as assets of the
  same release.
- The next archives: both texts go into `scripts/toolchain/notices/` in one commit with a rule in `assemble.py` that uses them
  from the next toolchain id on, because it copies every file of that directory and a new file would change the published
  hash (branch `v0298/toolchain-macos`).
- A Windows host built with MSVC also needs the MIT notice of `llvm/include/llvm/WindowsDriver/MSVCSetupApi.h`; the Linux
  builds do not compile it.

**Fixed 2026-12-30:** the archives of `toolchain-22.1.8-2` have both texts in `NOTICES/` (`gpl-3.0.txt`,
`llvm-third-party-licences.txt`), and `assemble.py` stops when that list is not for the versions of LLVM and GCC in use. The release
`toolchain-22.1.8-1` has them as assets beside its archives.
