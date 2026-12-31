# The published toolchain lacks two security fixes of musl

**Severity:** S2

**Status:** fixed in `toolchain-22.1.8-3`. The archives of `toolchain-22.1.8-1` and `toolchain-22.1.8-2` were built without the
fixes, which are in `scripts/toolchain/musl/`.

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

**Reproduced** with the published `libc.a` (22.1.8-2, x86_64), by two programs that harm nothing but themselves:
`scripts/toolchain/proof/musl-regcomp.c` ends with a segmentation fault, and `musl-netlink.c` gets a forged interface from
`if_nameindex`. With a musl that has the two fixes, `regcomp` refuses the pattern and the packet is ignored. Of the 1,346 members of
`libc.a`, `regcomp.lo` and `netlink.lo` alone differ. `scripts/toolchain/prove-yo-cc.sh` runs both programs on every new archive.

**The released `yo`** (v0.2.97, both Linux archives) is built in Alpine 3.20 and does not have the faulty functions in it (`nm`: no
`getifaddrs`, `if_nameindex` or `regcomp`). Alpine 3.20's musl lacks the two fixes.

> **Fixed 2026-12-31:** `yo` pins `toolchain-22.1.8-3`, whose `libc.a` has the two fixes. On x86_64 and arm64 (run 52821328166)
> `regcomp` refuses the pattern and the forged packet is ignored. The texts of the releases of -1 and -2 name -3. A static program
> linked with one of those two that calls the functions has to be linked again. What would tell of the next fix sooner is an open
> point of `plans/backlog/BUNDLED_TOOLCHAIN.md` §5.1.
