# The published toolchain lacks two security fixes of musl

**Severity:** S2

**Status:** the fixes are in `scripts/toolchain/musl/`. The archives of `toolchain-22.1.8-1` and `toolchain-22.1.8-2` were built
without them: the next id has them.

musl 1.2.6 has no release with the fixes of its known security faults, so `scripts/toolchain/build-sysroots.sh` applies them as
Alpine carries them. On 2026-12-30 Alpine 3.25 added two (`musl` 1.2.6-r9), which the published archives do not have:

| Fix | The fault | Which programs |
| --- | --- | --- |
| `OVE-20261229-0001` | `getifaddrs` and `if_nameindex` trust each netlink packet. A process with `CAP_NET_ADMIN` can send one and run code in the caller | one that calls either |
| `CVE-2026-107891`, a second part | an `int` overflows in `regcomp` for a pattern like `[aaa…a]+++…+` with 2,048 `a` and 512 `+` | one that compiles a pattern an attacker chose |

Only a program for `x86_64-` or `aarch64-unknown-linux-musl` that is linked with the bundled toolchain has this code, and only when
it calls these functions. `src/`, `std/` and mimalloc call none of them (searched for `getifaddrs`, `if_nameindex`,
`if_nametoindex` and `regcomp`). A program for a glibc target uses the machine's own C library.

**Found by** a failed build: `toolchain.lock` pins Alpine's `musl-dev` 1.2.6-r7 for the container that builds `yo-cc`, and Alpine
replaced it (run 52802419905: `musl-dev-1.2.6-r9: breaks: world[musl-dev=1.2.6-r7]`). Nothing else tells of a new fix.

**Checked:** both patches apply to musl 1.2.6 after the three that were there. Not checked: a build with them, and the faults
themselves.

**What is left**

- Archives of a new id for every host, with a `libc.a` that has the two fixes.
- `toolchain.lock`: `musl-dev` 1.2.6-r9 and the three `apk-set` hashes. Until then neither `yo-cc` nor the libraries can be built.
- Something that tells of the next fix sooner, such as the nightly job comparing the pinned Alpine packages with the current ones.
