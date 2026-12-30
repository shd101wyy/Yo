# `install.sh --from-source` does not link OpenSSL, and the published C needs it

**Severity:** S2 — the install from the published C fails at its link step on Linux.

Found 2026-12-31 while compiling the packed portable C of v0.2.96 (`yo-v0.2.96-x86_64-unknown-linux-gnu.c.gz`) with clang 21.

## Reproduce

`install_from_source` in `scripts/install.sh` runs

```sh
cc -std=c11 -fno-strict-aliasing -fwrapv -ffp-contract=off -w -O2 yo.c -o yo -lpthread -lm
```

The C compiles (with OpenSSL's headers there) and the link fails:

```text
yo.c:(.text+0x5cc7): undefined reference to `TLS_client_method'
yo.c:(.text+0x5ce6): undefined reference to `SSL_CTX_set_verify'
yo.c:(.text+0x5cee): undefined reference to `SSL_CTX_set_default_verify_paths'
```

With `-lssl -lcrypto` added it links, and the program runs (`yo --version`, `yo check` of a small file).

## Cause

The compiler's C holds the TLS runtime of `std`, which includes `<openssl/ssl.h>` and calls OpenSSL. Only `SSL_CTX_new` is
declared weak; the other references are strong. Neither the script nor the build line at the top of the merged `yo.c`
(`scripts/make-portable-c.sh`) names the two libraries.

## Not tried

macOS and arm64. A link that drops unused functions may pass without the flags there.

## Fix

Link `-lssl -lcrypto` in the script (found as the release finds them, with `pkg-config`), name the need for OpenSSL's
development files in `docs/*/INSTALL.md`, and run the from-source install in CI, which nothing does. Until then:
`install.sh --from-source --c-flags "-lssl -lcrypto"`.
