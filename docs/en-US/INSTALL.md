# Installing Yo

This page installs the `yo` compiler and the C toolchain it hands its output
to. For a Linux, macOS or Windows target Yo writes LLVM IR and C, for
WebAssembly C11 ([`--backend`](#c-or-llvm-ir---backend)). Either way a working C
toolchain is part of every install.

## The install script

```bash
# macOS / Linux
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh
```

```powershell
# Windows (PowerShell)
irm https://shd101wyy.github.io/Yo/install.ps1 | iex
```

The script installs a prebuilt compiler (under `~/.local`, or
`%LOCALAPPDATA%\Yo` on Windows). On Linux and Windows it also fetches
[Yo's own C toolchain](#yos-own-c-toolchain), and git if it is missing (on Linux
pkg-config too); on macOS, clang and git if they are missing. A release lives in `<prefix>/lib/yo/<tag>` with its standard library, the
manuals and the context pack beside it, and `<prefix>/bin/yo` links to it.
`curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- --help` lists
its options:

| Option                     | Effect                                                    |
| -------------------------- | --------------------------------------------------------- |
| `--version=<tag>`          | Install that release instead of the latest                |
| `--prefix=<dir>`           | Install prefix (default `$HOME/.local`)                   |
| `--from-source`            | Build from the published single-file `yo.c` (see below)   |
| `--no-deps`, `--no-verify` | Skip the system packages, skip the hello-world check      |
| `--no-toolchain`           | Do not fetch Yo's own C toolchain (Linux)                 |
| `-f`, `--force`            | Reinstall a release that is already installed             |
| `-u`, `--uninstall`        | Remove the install                                        |
| `--dry-run`                | Show what would happen, change nothing                    |

The largest file of a release is `std.img`, about 230 MB (32 MB of the download):
the standard library as the compiler holds it after evaluating it. A run that finds
it beside `std/` starts from there, so a small program is checked in a fraction of
a second instead of about ten. It is used only for the compiler, the target and
the `std/` it was made from; in every other case, and when it is missing, the
compiler evaluates the standard library itself, with the same result.
`YO_IMAGE_VERBOSE=1` prints whether it was used, and `YO_IMAGE=off` leaves it out.

The rest of this page is for setting the C toolchain up by hand, or for
diagnosing a failed install.

## The C toolchain

### Linux

Nothing needs to be installed: `yo` compiles with [its own C toolchain](#yos-own-c-toolchain),
whether or not the machine has a C compiler. **pkg-config** finds system
libraries, and `yo` asks it for OpenSSL:

```bash
# Ubuntu/Debian
$ sudo apt-get install pkg-config

# Fedora/RHEL
$ sudo dnf install pkgconf-pkg-config

# Arch Linux
$ sudo pacman -S pkgconf
```

Async I/O needs no extra library: the runtime speaks io_uring directly through Yo's own ring layer in the emitted C, and needs a Linux kernel of 5.6 or newer (5.15 or newer for every filesystem operation to run on io_uring — the per-operation floors are in [STD_SYS_MODULE.md](./STD_SYS_MODULE.md); where io_uring is unavailable, the epoll fallback takes over).

To compile with a C compiler of the system, with its own headers and libraries,
name it: `--cc clang` (17 or newer) or `--cc zig`. `gcc` compiles a program through C
alone: `--backend c --cc gcc` ([C or LLVM IR](#c-or-llvm-ir---backend)). On Windows
arm64, use `clang` or the bundled toolchain: zig 0.16 crashes there, and it cannot
build an unoptimized program for that platform.

With `gcc` before 14.4, 15 and 16, `yo` prints a warning. An optimization of
these versions (the points-to analysis) can make wrong code of a correct program
([#2977](https://github.com/shd101wyy/Yo/issues/2977)). The C that Yo writes
switches it off in its first lines, so your program is right and may run slower.
The worst case that we measured is a loop that pushes to an `ArrayList`: three
times the cycles. C sources of your own (`--extern`) are compiled as your
flags say.
The warning appears only with `--cc gcc` or `--cc cc`.

On Linux, a program compiled with `clang` is linked with LLVM's `ld.lld` when that is installed beside `clang` (the
`lld` package), which takes less time than GNU's `ld`. `--verbose` names the linker. A flag of your own for the linker
in `--cflags` (`-fuse-ld=…`, `-Wl,…`, `-Xlinker`) leaves the choice to `clang`.

#### Yo's own C toolchain

A release can bring its own C toolchain: clang and lld in one program, with the C
libraries of the Linux targets and of Windows. It is a separate download that is shared by
every installed version of `yo` that works with it, and `yo` checks it against a
hash of its own. `yo toolchain path` says where it is, or that this release has
none.

```bash
$ yo toolchain install                  # fetch it (about 45 MB)
$ yo toolchain install <file>           # or take it from a file, with no network
$ yo compile main.yo --cc bundled -o app
$ yo compile main.yo --cc bundled --target aarch64-unknown-linux-musl -o app
```

- On Linux and Windows it is what `yo` uses without `--cc`, and `--cc bundled`
  names it. On macOS `yo` uses the first of `clang`, `cc` and `zig` on `PATH`
  that reads LLVM IR without `--cc`, and the bundled toolchain when there is none.
- The first build fetches it when the machine does not have it. Under
  `YO_OFFLINE=1` that is an error, which names the file to bring.
- `yo version install` and `yo upgrade` fetch it with a version that needs
  another one, and `yo cache gc` removes the ones that no installed version uses.
- It builds for Linux x86_64 and aarch64, each `-gnu` and `-musl`, and for
  `*-pc-windows-gnullvm` on both, from every machine that it runs on.
  A `-gnu` program needs glibc 2.31 or newer where it runs. A `-musl` program is
  static and contains musl's code (MIT licence), whose notice goes with the program
  ([what a program contains](./BUILD_SYSTEM.md#licences-of-what-a-program-contains)).
- The machine's own libraries, OpenSSL for `std/crypto/tls` among them, are found
  only in a build for the machine's own target. On a musl machine they are needed
  in their static form (Alpine: `openssl-libs-static`).
- `--sanitize address|leak|thread|undefined` works for the machine's own `-gnu`
  target, and `undefined` alone for `-musl`; `undefined` needs `--backend c`. For readable stack traces, run the
  program with `ASAN_SYMBOLIZER_PATH="$(yo toolchain path)/bin/llvm-symbolizer"`;
  `yo test` does so by itself.
- On a Mac it builds for macOS too, arm64 and x86_64, with Apple's SDK. The SDK is
  not part of the download, because Apple does not allow that: it comes with the
  Command Line Tools (`xcode-select --install`) or Xcode, or `SDKROOT` names it.
  Programs for Linux need neither. `--sanitize address|thread|undefined` works for
  the Mac's own target; for leaks, use `address` and run the program with
  `ASAN_OPTIONS=detect_leaks=1`.
- On NixOS and in a Nix shell a program for the machine is linked with Nix's
  loader and with the libraries of the shell.
- On Alpine and other musl machines a program for the machine is static, so a
  library that is only there as a `.so` needs `--cc gcc` or `--cc clang`.
- `YO_TOOLCHAIN_DIR` names a toolchain that is unpacked somewhere else.

#### C or LLVM IR: `--backend`

`yo compile`, `yo build` and `yo test` take `--backend c` or `--backend llvm`. It
says how the functions of a program are compiled. `llvm` writes the functions as
LLVM IR and the rest (the runtime, what C headers define) as C, and one C compiler
compiles both. `c` writes all of the program as C.

Without the option it is `llvm` for a Linux, macOS or Windows target and `c` for
every other one. The target decides, never what is installed.

```bash
$ yo compile main.yo --emit-llvm out/app.ll -o app   # also names the IR
$ yo compile main.yo --backend c -o app
```

- `llvm` needs a compiler that reads LLVM IR: clang 17 or newer (Apple clang 16),
  `zig`, or the bundled toolchain. With another one the build is an error (E1507):
  take one of these, or build with `--backend c`.
- It builds for the 64-bit x86 and Arm targets of Linux, macOS and Windows.
  WebAssembly goes through C.
- `yo` never goes over to the other backend by itself. When the LLVM backend cannot
  compile a function yet, the build stops and names it (E1510); `--backend c`
  compiles the same program.
- One thing only C can do: a struct of a C header with a bit-field, passed,
  returned or read by value. The build stops with E1510, which names the struct;
  use `--backend c` with clang.
- `--emit-llvm <path>` writes the IR to `<path>` and the C that belongs to it
  beside it (`out/app_chunk000.c`, ...). `--emit-c`, `--emit-c-to`,
  `--line-directives` and `--sanitize undefined` are for `--backend c`; the other
  sanitizers work with both.

### macOS

Clang and Apple's SDK are included with Xcode Command Line Tools. `yo` needs Apple
clang 16 or newer:

```bash
$ xcode-select --install

# Also install pkgconf for system library discovery
$ brew install pkgconf
```

`--cc bundled` compiles with [Yo's own toolchain](#yos-own-c-toolchain) instead of
Apple's clang. It needs the same installation for its SDK.

Or install LLVM via Homebrew:

```bash
$ brew install llvm pkgconf
```

### Windows

Nothing needs to be installed: `yo` compiles with [its own C toolchain](#yos-own-c-toolchain),
whether or not the machine has a C compiler. A program loads only libraries that
Windows 10 and later have.

The compiler that the command line names decides what a build without `--target`
is for:

| Command | Target | C library |
| --- | --- | --- |
| no `--cc`, or `--cc bundled` | `<arch>-pc-windows-gnullvm` | mingw-w64's, from the toolchain |
| `--cc clang`, or another compiler of the system | `<arch>-pc-windows-msvc` | Microsoft's, from Visual Studio |

`--target` goes before both, and what is installed changes nothing. `yo build`
writes to `yo-out/<target>/`, so the two do not mix.

Take `--cc clang` to link a C library that Visual Studio built (vcpkg's
`x64-windows`), or to run with AddressSanitizer on x64, which the toolchain does
not have for Windows. It needs **Visual Studio** (the Community edition is free)
or the **Build Tools for Visual Studio**, and LLVM:

1. Download from [https://visualstudio.microsoft.com/downloads/](https://visualstudio.microsoft.com/downloads/)
2. In the installer, select **"Desktop development with C++"** (this includes MSVC, Windows SDK, and the linker)
3. Then install LLVM/Clang:

```bash
# Using Chocolatey
$ choco install llvm

# Using Scoop
$ scoop install llvm

# Or download from https://releases.llvm.org/
```

For system library discovery, install **vcpkg**:

```bash
$ git clone https://github.com/microsoft/vcpkg.git
$ .\vcpkg\bootstrap-vcpkg.bat
# Then set the VCPKG_ROOT environment variable to the vcpkg directory

# Or using Scoop
$ scoop install vcpkg
```

For more information, see the [vcpkg documentation](https://learn.microsoft.com/en-us/vcpkg/get_started/get-started).

### WebAssembly

Compiling to WebAssembly needs Emscripten on top of the above:
[WASM.md](./WASM.md#setup).

## Building from the portable C source

Every release also publishes the compiler as C source, `yo.c`, that builds
anywhere with a C compiler, gcc included (the `yo` built from it still compiles
your programs with what [The C toolchain](#the-c-toolchain) names). `install.sh --from-source` downloads it, compiles
it with your toolchain and lays the result out like a prebuilt release. Use it
where the prebuilt bundle cannot run (NixOS; the script says so when it detects
such a system). `--c-compiler <cc>` or `--c-flags '<flags>'` choose the
toolchain and imply `--from-source`:

```bash
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- --from-source
curl -sSL https://shd101wyy.github.io/Yo/install.sh | sh -s -- -cc=gcc -cflags='-march=native'
```

The compiler links OpenSSL, so its development files must be there (Debian and Ubuntu: `libssl-dev`; Fedora:
`openssl-devel`; macOS: `brew install openssl@3`). On Linux the script installs them with the other
dependencies; it asks `pkg-config` where they are, and knows Homebrew's place for them.

An install built this way has no `vendor/` directory, so a root that declares
`Mimalloc` does not build there ([BUILD_SYSTEM.md](./BUILD_SYSTEM.md#the-heap)).

## Upgrading and pinning

Run the install script again to install the latest release: it adds the new
release beside the old ones and points `<prefix>/bin/yo` at it. `--version=<tag>`
installs (and switches to) a specific release.

`yo --version` prints the running compiler's version. A project pins the
version it builds with in a `.yo-version` file; `yo` then downloads that
release and runs the command with it: [VERSION_MANAGEMENT.md](./VERSION_MANAGEMENT.md).
