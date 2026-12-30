# `install.sh --from-source` asks for a file that no release has, and does not link OpenSSL

**Severity:** S2 — the install from the published C fails on every platform: at its download, and behind it at its link.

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

## The download

Found the same day, by running the script against v0.2.97:

```text
curl: (22) The requested URL returned error: 404
Unable to download https://github.com/shd101wyy/Yo/releases/download/v0.2.97/yo-v0.2.97.c.gz
```

The releases name their C by target triple (`yo-v0.2.97-x86_64-unknown-linux-gnu.c.gz`) and the script asked for
`yo-v0.2.97-linux-x64.c.gz`, then for the merged file, which is no longer published.

## Fixed

The script asks for the triple's file first (`portable_c_triple`), then for the two older names.

`scripts/install.sh` finds OpenSSL as the compiler does for a program (`openssl_flags`: `pkg-config`, Homebrew's keg), adds
it when the `yo.c` it compiles includes OpenSSL's headers (`link_flags`), and counts its development files among a source
build's dependencies. The build line at the top of the merged `yo.c` names the libraries.

Two runs would have caught it:

- `.github/workflows/release.yml` links the assembled `yo.c` with `install.sh --print-link-flags` before it publishes;
- `.github/workflows/install-scripts.yml` runs `install.sh --from-source` on Linux x64 and macOS arm64.

On the Mac, a small program that calls OpenSSL links and runs with the script's flags, with and without `pkg-config`; without
them it does not compile.
