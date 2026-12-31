#!/bin/sh -e

#-----------------------------------------------------------------------------
# Installation script for Yo on Linux and macOS; use -h to see options.
#
#   curl -fsSL https://shd101wyy.github.io/Yo/install.sh | sh
#
# Installs a prebuilt release bundle. Yo is self-hosted: the bundle carries the
# native compiler plus the standard library and the vendored mimalloc sources,
# so there is no toolchain to build and nothing to compile at install time.
#-----------------------------------------------------------------------------

VERSION=""              # empty => resolve the latest release tag
MODE="install"          # or uninstall
PREFIX="$HOME/.local"   # user-level by default; no sudo needed
QUIET=""
FORCE=""
NO_DEPS=""              # skip package-manager dependency installation
NO_VERIFY=""            # skip the post-install hello-world compile
NO_TOOLCHAIN=""         # do not fetch the bundled C toolchain
HAVE_TOOLCHAIN=""       # set once the bundled C toolchain is installed
DRYRUN="no"
OSARCH=""
OSNAME=""
OSDISTRO=""
USE_SUDO=""
YO_TEMP_DIR=""
FROM_SOURCE=""          # build from the published single-file yo.c
CC_OVERRIDE=""          # -cc / --c-compiler
CFLAGS_OVERRIDE=""      # -cflags / --c-flags

YO_REPO="${YO_REPO:-shd101wyy/Yo}"
YO_DIST_BASE_URL="https://github.com/$YO_REPO/releases/download"
YO_API_URL="https://api.github.com/repos/$YO_REPO/releases"

#---------------------------------------------------------
# Helpers
#---------------------------------------------------------

make_temp_dir() {
  if [ -z "$YO_TEMP_DIR" ] ; then
    YO_TEMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t yo)"
  fi
}

cleanup_temp_dir() {
  if [ -n "$YO_TEMP_DIR" ] ; then
    rm -rf "$YO_TEMP_DIR"
    YO_TEMP_DIR=
  fi
}

trap cleanup_temp_dir EXIT INT TERM

info() {
  if [ -z "$QUIET" ] ; then
    echo "$@"
  fi
}

warn() {
  echo "$@" >&2
}

stop() {
  warn "$@"
  exit 1
}

has_cmd() {
  command -v "$1" > /dev/null 2>&1
}

on_path() {
  echo ":$PATH:" | grep -q :"$1":
}

contains() {
  if echo "$1" | grep -i -E "$2" > /dev/null; then
    return 0
  else
    return 1
  fi
}

#---------------------------------------------------------
# Detect OS and cpu architecture
#---------------------------------------------------------

detect_osarch() {
  arch="$(uname -m)"
  case "$arch" in
    x86_64*|amd64*)          arch="x64";;
    arm64*|aarch64*|armv8*)  arch="arm64";;
    *) stop "Unsupported CPU architecture: $arch.
  Yo publishes bundles for x64 and arm64 only. Build from source:
  <https://github.com/$YO_REPO#building-from-source>";;
  esac

  case "$(uname)" in
    [Ll]inux)  OSNAME="linux";;
    [Dd]arwin) OSNAME="macos";;
    *) stop "Unsupported OS: $(uname). This installer supports Linux and macOS.
  On Windows use scripts/install.ps1 instead.";;
  esac

  OSARCH="$OSNAME-$arch"

  if [ "$OSNAME" = "linux" ]; then
    distrocfg=""
    if [ -r /etc/os-release ]; then
      distrocfg="$(cat /etc/os-release 2>/dev/null)"
    fi

    # Immutable / atomic distributions come FIRST: several of them also match
    # a classic family (SteamOS is Arch, Bazzite is Fedora), but their root
    # filesystem is read-only or declaratively managed, so imperatively
    # installing packages either fails outright or is reverted by the next
    # system update. They need advice, not a package manager.
    if [ -f /etc/NIXOS ] || contains "$distrocfg" "^ID=nixos"; then
      OSDISTRO="nixos"
    elif contains "$distrocfg" "^ID=steamos"; then
      OSDISTRO="steamos"
    # /run/ostree-booted is the authoritative marker — the rpm-ostree BINARY can
    # also exist on an ordinary mutable Fedora, where skipping dnf would be
    # wrong.
    elif [ -f /run/ostree-booted ]; then
      OSDISTRO="ostree"
    elif has_cmd transactional-update; then
      OSDISTRO="microos"
    elif contains "$distrocfg" "rhel|centos|fedora|rocky|alma"; then
      OSDISTRO="rhel"
    elif contains "$distrocfg" "opensuse|suse"; then
      OSDISTRO="opensuse"
    elif contains "$distrocfg" "alpine"; then
      OSDISTRO="alpine"
    elif contains "$distrocfg" "arch|manjaro"; then
      OSDISTRO="arch"
    else
      OSDISTRO="debian"
    fi
  fi
}

# True for distributions where imperative package installation is the wrong
# answer, whatever package manager happens to be present.
is_immutable_distro() {
  case "$OSDISTRO" in
    nixos|steamos|ostree|microos) return 0;;
    *) return 1;;
  esac
}

immutable_distro_advice() {
  case "$OSDISTRO" in
    nixos)
      warn "NixOS detected: packages are managed declaratively, so this script"
      warn "will not install anything. Get a toolchain with, for example:"
      warn "    nix-shell -p clang git pkg-config openssl"
      warn "or add those to your configuration.nix / home-manager profile.";;
    steamos)
      warn "SteamOS detected: the root filesystem is read-only and pacman"
      warn "changes are reverted by system updates. Rather than"
      warn "'steamos-readonly disable', prefer a container:"
      warn "    distrobox create --name dev --image archlinux"
      warn "    distrobox enter dev   # then install clang git pkgconf openssl";;
    ostree)
      warn "An ostree-based system (Silverblue/Kinoite/Bazzite) was detected."
      warn "Install the toolchain with rpm-ostree (needs a reboot):"
      warn "    rpm-ostree install clang git pkgconf-pkg-config openssl-devel"
      warn "or work inside a toolbox:  toolbox enter";;
    microos)
      warn "openSUSE MicroOS detected: use a transactional update (needs a reboot):"
      warn "    transactional-update pkg install clang git pkg-config libopenssl-devel"
      warn "or work inside a distrobox container.";;
  esac
}

# The published Linux bundles are ordinary glibc binaries whose ELF interpreter
# is an absolute path (/lib64/ld-linux-x86-64.so.2). NixOS does not provide that
# path — the loader lives in /nix/store — so the binary fails to exec with a
# baffling "No such file or directory" even though the file is plainly there.
# Say so up front rather than let the user meet that error cold.
check_dynamic_loader() {
  if [ "$OSNAME" != "linux" ]; then return 0; fi
  case "$(uname -m)" in
    x86_64*|amd64*) loader="/lib64/ld-linux-x86-64.so.2";;
    arm64*|aarch64*) loader="/lib/ld-linux-aarch64.so.1";;
    *) return 0;;
  esac
  if [ -e "$loader" ]; then return 0; fi
  warn ""
  warn "WARNING: this system has no $loader."
  warn "The published bundle is a normal glibc binary and will fail to start"
  warn "with 'No such file or directory' even once installed."
  if [ "$OSDISTRO" = "nixos" ]; then
    warn "On NixOS, run it through one of:"
    warn "    nix-shell -p steam-run --run 'steam-run yo --help'"
    warn "    programs.nix-ld.enable = true;   # then re-login"
    warn "or patch the interpreter:  patchelf --set-interpreter \"\$(cat \$NIX_CC/nix-support/dynamic-linker)\" <yo>"
  fi
  warn ""
  # Non-zero = "the prebuilt bundle cannot run here". The caller uses this to
  # point at the source install, which genuinely fixes it. Without this the
  # function returned the status of `warn ""` (always 0) and every caller
  # believed the loader was fine.
  return 1
}

#---------------------------------------------------------
# Options
#---------------------------------------------------------

process_options() {
  while : ; do
    case "$1" in
      "") break;;
      -q|--quiet)      QUIET="yes";;
      -f|--force)      FORCE="yes";;
      -u|--uninstall)  MODE="uninstall";;
      --no-deps)       NO_DEPS="yes";;
      --no-verify)     NO_VERIFY="yes";;
      --no-toolchain)  NO_TOOLCHAIN="yes";;
      --dry-run)       DRYRUN="yes";;
      -h|--help)       MODE="help";;
      -p|--prefix)   shift; PREFIX="$1";;
      -v|--version)  shift; VERSION="$1";;
      # Source install: build from the published single-file yo.c instead of
      # downloading a native bundle. Supplying either of these FORCES the
      # source path even on a platform that has a bundle — deliberately, so it
      # is exercisable on machines we can test, rather than being dead code
      # that only ever runs on platforms we cannot reach.
      -cc|--c-compiler) shift; CC_OVERRIDE="$1"; FROM_SOURCE="yes";;
      -cflags|--c-flags) shift; CFLAGS_OVERRIDE="$1"; FROM_SOURCE="yes";;
      --from-source)   FROM_SOURCE="yes";;
      # For release.yml: print the libraries the given yo.c links, and nothing else.
      --print-link-flags) shift; MODE="link-flags"; LINK_FLAGS_C="$1";;
      *)
        case "$1" in
          -p=*|--prefix=*)   PREFIX="${1#*=}";;
          -v=*|--version=*)  VERSION="${1#*=}";;
          -cc=*|--c-compiler=*)  CC_OVERRIDE="${1#*=}"; FROM_SOURCE="yes";;
          -cflags=*|--c-flags=*) CFLAGS_OVERRIDE="${1#*=}"; FROM_SOURCE="yes";;
          *) warn "Unknown option: $1"; MODE="help";;
        esac;;
    esac
    shift
  done

  # Accept "0.2.3" as well as "v0.2.3".
  if [ -n "$VERSION" ]; then
    case "$VERSION" in
      v*) ;;
      *) VERSION="v$VERSION";;
    esac
  fi
}

#---------------------------------------------------------
# sudo
#---------------------------------------------------------

sudocmd() {
  if [ -z "$USE_SUDO" ] ; then
    if has_cmd sudo && [ "$(id -u)" != "0" ] ; then
      info ""
      info "Need to use 'sudo' for: $*"
      USE_SUDO="always"
      sudo -k
    else
      USE_SUDO="never"
    fi
  fi
  if [ "$USE_SUDO" = "never" ] ; then
    "$@"
  else
    sudo "$@"
  fi
}

#---------------------------------------------------------
# Dependencies
#
# Yo needs far less than a typical toolchain: the bundle ships the compiler,
# the standard library and mimalloc's SOURCES (compiled straight into your
# program by the C compiler), so there is no cmake/ninja/vcpkg step.
#
#   * a C compiler — REQUIRED; `yo compile` invokes it. On Linux a release that
#     has a bundled C toolchain brings its own when the machine has none
#     (install_toolchain, plans/backlog/BUNDLED_TOOLCHAIN.md), and nothing is
#     installed for it.
#   * git — REQUIRED for `yo add` / `yo install` / `yo update`, which resolve
#     and download dependencies by shelling out to `git ls-remote`, `git clone`,
#     `git fetch` and `git checkout` (src/resolver.yo, src/fetch.yo).
#     Compiling works without it; dependency management does not.
#   * pkg-config on Linux — how a project's declared system libraries are
#     resolved. (liburing used to live here too; the emitted runtime vendors
#     the io_uring ring layer since plans/reference/DROP_LIBURING.md Phase 1, so async
#     I/O needs no library at all.)
#---------------------------------------------------------

apt_get_install() {
  missing=
  for pkg in "$@"; do
    if ! dpkg -s "$pkg" 2>/dev/null | grep '^Status:.*installed' >/dev/null; then
      missing="$missing $pkg"
    fi
  done
  if [ -n "$missing" ]; then
    # DPkg::Lock::Timeout because apt-get otherwise waits on
    # /var/lib/dpkg/lock-frontend FOREVER, with no output. That is not a corner
    # case here: a freshly installed Ubuntu runs unattended-upgrades on first
    # boot, which is exactly when somebody curls this script — so the installer
    # would appear to hang on the very machines it is written for. Ten minutes,
    # then a real error message. (Same fix as CI's APT_OPTS; see
    # issues/fixed/ci-apt-hangs-on-dpkg-lock.md for the measurement that identified
    # it.)
    # shellcheck disable=SC2086
    if ! sudocmd apt-get -o DPkg::Lock::Timeout=600 install -y $missing; then
      warn "Installing apt packages failed ($missing)."
      warn "If it timed out waiting for the package lock, another package"
      warn "manager (often unattended-upgrades on a new install) holds it —"
      warn "wait for it to finish and re-run, or re-run with --no-deps."
      return 1
    fi
  fi
}

dnf_install() {
  sudocmd dnf install -y "$@" || { warn "installing dnf packages failed ($*)"; return 1; }
}

yum_install() {
  sudocmd yum install -y "$@" || { warn "installing yum packages failed ($*)"; return 1; }
}

pacman_install() {
  sudocmd pacman -S --noconfirm --needed "$@" || { warn "installing pacman packages failed ($*)"; return 1; }
}

apk_install() {
  sudocmd apk add --no-cache "$@" || { warn "installing apk packages failed ($*)"; return 1; }
}

zypper_install() {
  sudocmd zypper install -y "$@" || { warn "installing zypper packages failed ($*)"; return 1; }
}

# Which dependencies are actually absent. Computed BEFORE touching a package
# manager so an already-equipped machine is never asked for a sudo password to
# install nothing — the common case for developer boxes and CI images.
MISSING_CC=""
MISSING_GIT=""
MISSING_PKGCONFIG=""
MISSING_OPENSSL=""

# Whether the C compiler $1 is a clang that reads the LLVM IR Yo writes: the
# floor of `yo` itself (src/backend-options.yo). gcc reads none.
reads_llvm_ir() {
  has_cmd "$1" || return 1
  major="$("$1" --version 2>/dev/null | sed -n 's/.*clang version \([0-9][0-9]*\).*/\1/p' | head -1)"
  [ -n "$major" ] && [ "$major" -ge 18 ]
}

# Yo's LLVM backend is the default on Linux and macOS, and a machine with gcc
# alone, or with an old clang, cannot use it. The bundled toolchain counts:
# `yo compile` takes it when PATH has no such compiler. On macOS the compiler is
# the one of the Command Line Tools, which there is nothing to put in place of.
has_c_compiler() {
  if [ "$OSNAME" = "macos" ]; then has_cmd clang; return; fi
  [ -n "$HAVE_TOOLCHAIN" ] || reads_llvm_ir clang || reads_llvm_ir cc || has_cmd zig
}

compute_missing_deps() {
  MISSING_CC=""; MISSING_GIT=""; MISSING_PKGCONFIG=""; MISSING_OPENSSL=""
  if ! has_c_compiler; then MISSING_CC="yes"; fi
  if ! has_cmd git; then MISSING_GIT="yes"; fi
  if [ "$OSNAME" = "linux" ]; then
    if ! has_cmd pkg-config && ! has_cmd pkgconf; then MISSING_PKGCONFIG="yes"; fi
  fi
  # Only a source build links anything here; a bundle brings its own.
  if [ -n "$FROM_SOURCE" ] && ! have_openssl_dev; then MISSING_OPENSSL="yes"; fi
}

any_missing() {
  if [ -n "$MISSING_CC$MISSING_GIT$MISSING_PKGCONFIG$MISSING_OPENSSL" ]; then
    return 0
  fi
  return 1
}

# Package names differ per distribution; select only the missing ones.
_pkglist() {  # <cc-pkg> <git-pkg> <pkgconfig-pkg> <openssl-pkg>
  out=""
  if [ -n "$MISSING_CC" ]; then out="$out $1"; fi
  if [ -n "$MISSING_GIT" ]; then out="$out $2"; fi
  if [ -n "$MISSING_PKGCONFIG" ]; then out="$out $3"; fi
  if [ -n "$MISSING_OPENSSL" ]; then out="$out $4"; fi
  echo "$out"
}

install_dependencies() {
  if [ -n "$NO_DEPS" ]; then
    info "Skipping dependency installation (--no-deps)."
    return 0
  fi

  compute_missing_deps
  if ! any_missing ; then
    info "All dependencies are already present; installing nothing."
    return 0
  fi

  if [ "$OSNAME" = "macos" ]; then
    # macOS ships clang AND git with the Command Line Tools, and uses kqueue
    # rather than io_uring, so a single CLT install covers everything.
    if [ -n "$MISSING_CC" ] || [ -n "$MISSING_GIT" ]; then
      warn "Missing developer tools. Install Apple's Command Line Tools:"
      warn "    xcode-select --install"
      warn "That provides both clang and git. Then re-run this installer."
    fi
    if [ -n "$MISSING_OPENSSL" ]; then
      warn "Building from source needs OpenSSL:  brew install openssl@3"
    fi
    return 0
  fi

  if is_immutable_distro ; then
    info "Missing:$(_pkglist 'a C compiler' 'git' 'pkg-config' 'OpenSSL (development files)')"
    immutable_distro_advice
    return 0
  fi

  pkgs=""
  if has_cmd apt-get ; then
    pkgs="$(_pkglist clang git pkg-config libssl-dev)"
  elif has_cmd dnf ; then
    pkgs="$(_pkglist clang git pkgconf-pkg-config openssl-devel)"
  elif has_cmd zypper ; then
    pkgs="$(_pkglist clang git pkg-config libopenssl-devel)"
  elif has_cmd pacman ; then
    pkgs="$(_pkglist clang git pkgconf openssl)"
  elif has_cmd apk ; then
    pkgs="$(_pkglist clang git pkgconf openssl-dev)"
  elif has_cmd yum ; then
    pkgs="$(_pkglist clang git pkgconfig openssl-devel)"
  else
    warn "No supported package manager found; skipping dependency installation."
    warn "Missing:$(_pkglist 'a C compiler' 'git' 'pkg-config' 'OpenSSL (development files)')"
    return 0
  fi

  info "Installing:$pkgs"
  # shellcheck disable=SC2086
  if has_cmd apt-get ; then
    apt_get_install $pkgs || true
  elif has_cmd dnf ; then
    dnf_install $pkgs || true
  elif has_cmd zypper ; then
    zypper_install $pkgs || true
  elif has_cmd pacman ; then
    pacman_install $pkgs || true
  elif has_cmd apk ; then
    apk_install $pkgs || true
  elif has_cmd yum ; then
    yum_install $pkgs || true
  fi
}

# git is not needed to compile, but `yo add` / `yo install` shell out to it.
check_git() {
  if has_cmd git; then
    return 0
  fi
  warn ""
  warn "WARNING: git was not found on PATH."
  warn "'yo compile' works without it, but 'yo add' and 'yo install' resolve"
  warn "dependencies with 'git ls-remote' and 'git clone' and will fail."
  if [ "$OSNAME" = "macos" ]; then
    warn "    xcode-select --install"
  else
    warn "    e.g. 'apt-get install git' or 'dnf install git'"
  fi
  warn ""
}

# A C compiler is not optional: without one `yo compile` cannot produce a binary.
check_c_compiler() {
  if has_c_compiler; then
    return 0
  fi
  warn ""
  warn "WARNING: no clang 18 or newer, and no zig, found on PATH."
  warn "Yo compiles to LLVM IR and C, so 'yo compile' will fail until you install one."
  warn "With another C compiler, 'yo compile --backend c' works."
  if [ "$OSNAME" = "macos" ]; then
    warn "    xcode-select --install"
  else
    warn "    e.g. 'apt-get install clang' or 'dnf install clang'"
  fi
  warn ""
}


#---------------------------------------------------------
# Download
#---------------------------------------------------------

# Resolve the newest release tag.
#
# Prefer the /releases/latest REDIRECT over the REST API: the API is rate
# limited to 60 requests/hour per IP for unauthenticated callers, and shared
# egress IPs (CI runners, offices, NAT) routinely have that budget already
# spent — which is exactly how this failed on GitHub's own macOS runners while
# working locally. The redirect has no such limit and needs no token. The API
# stays as a fallback for wget-only boxes.
resolve_version() {
  if [ -n "$VERSION" ]; then return 0; fi
  info "Resolving the latest release.."

  if has_cmd curl ; then
    # -I: HEAD, -L: follow, and report where we landed:
    #   https://github.com/<repo>/releases/tag/v1.2.3
    effective="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
      "https://github.com/$YO_REPO/releases/latest" 2>/dev/null || true)"
    case "$effective" in
      */releases/tag/*) VERSION="${effective##*/}";;
    esac
  fi

  if [ -z "$VERSION" ]; then
    auth=""
    if [ -n "${GITHUB_TOKEN:-}" ]; then auth="$GITHUB_TOKEN"; fi
    if [ -z "$auth" ] && [ -n "${GH_TOKEN:-}" ]; then auth="$GH_TOKEN"; fi
    if has_cmd curl ; then
      if [ -n "$auth" ]; then
        VERSION="$(curl -sSL -H "Authorization: Bearer $auth" -H 'Accept: application/vnd.github+json' "$YO_API_URL/latest" 2>/dev/null \
          | grep '"tag_name"' | head -1 | sed 's/.*"tag_name"[ ]*:[ ]*"\([^"]*\)".*/\1/')"
      else
        VERSION="$(curl -sSL -H 'Accept: application/vnd.github+json' "$YO_API_URL/latest" 2>/dev/null \
          | grep '"tag_name"' | head -1 | sed 's/.*"tag_name"[ ]*:[ ]*"\([^"]*\)".*/\1/')"
      fi
    elif has_cmd wget ; then
      VERSION="$(wget -qO- --header='Accept: application/vnd.github+json' "$YO_API_URL/latest" 2>/dev/null \
        | grep '"tag_name"' | head -1 | sed 's/.*"tag_name"[ ]*:[ ]*"\([^"]*\)".*/\1/')"
    fi
  fi

  if [ -z "$VERSION" ]; then
    stop "Unable to resolve the latest release tag from GitHub.
  This is usually a network problem or an exhausted API rate limit.
  Pass a version explicitly, e.g. --version=v0.2.3"
  fi
}

download_file() {  # <url> <destination>
  if has_cmd curl ; then
    curl -fsSL "$1" -o "$2" || return 1
  elif has_cmd wget ; then
    wget -q "$1" -O "$2" || return 1
  else
    stop "Neither curl nor wget is available; cannot download $1"
  fi
}

# Does <url> exist? Used to choose between bundle flavors WITHOUT downloading
# either, so an optional bundle can be probed cheaply. Header-only request, and
# deliberately quiet: a miss here is an expected outcome, not an error.
download_probe() {  # <url>
  if has_cmd curl ; then
    curl -fsSL -I -o /dev/null "$1" 2>/dev/null || return 1
  elif has_cmd wget ; then
    wget -q --spider "$1" 2>/dev/null || return 1
  else
    return 1
  fi
}

#---------------------------------------------------------
# Install
#---------------------------------------------------------

# True when the C library is musl rather than glibc (Alpine and friends).
# `ldd --version` is the reliable probe: musl's prints "musl libc" — on stderr,
# and with a non-zero exit, so both have to be swallowed. The distro check is a
# fallback for images with no ldd at all.
is_musl() {
  if has_cmd ldd && ldd --version 2>&1 | grep -qi musl; then return 0; fi
  [ "$OSDISTRO" = "alpine" ]
}

# The published asset name for this host, in canonical target-triple form
# (plans/reference/RELEASE_ASSET_TRIPLES.md). Kept in step with
# scripts/release_asset_triple.sh and src/version-cache.yo — this file is
# fetched standalone over HTTP, so it cannot source either of them.
host_triple() {
  case "$OSNAME-$arch" in
    macos-x64)    echo "x86_64-apple-darwin";;
    macos-arm64)  echo "aarch64-apple-darwin";;
    linux-x64)    echo "x86_64-unknown-linux-musl";;
    linux-arm64)  echo "aarch64-unknown-linux-musl";;
    *) return 1;;
  esac
}

install_dist() {
  # Releases after v0.2.18 name their assets by target triple; v0.2.18 and
  # earlier carry only the short form, so probe for the triple and fall back.
  # This BRIDGES the changeover — it is what keeps `curl | sh` installing the
  # current release — and is removable once nothing in use predates it
  # (plans/reference/RELEASE_ASSET_TRIPLES.md).
  #
  # Linux is musl-only (2026-08-20): the static musl bundle is THE Linux
  # bundle — it runs on glibc and musl systems alike, so it is preferred on
  # EVERY Linux, not just detected-musl ones. The probe + glibc fallback
  # stays for releases that predate the musl legs (x64: v0.2.7+,
  # arm64: v0.2.12+); on a glibc host that fallback is fully functional,
  # on a musl host it will not run — hence the differentiated warning.
  bundle=""
  if triple="$(host_triple)"; then
    triple_bundle="yo-$VERSION-$triple"
    if download_probe "$YO_DIST_BASE_URL/$VERSION/$triple_bundle.tar.gz"; then
      bundle="$triple_bundle"
    fi
  fi
  if [ -z "$bundle" ]; then
    bundle="yo-$VERSION-$OSARCH"
    if [ "$OSNAME" = "linux" ]; then
      musl_bundle="yo-$VERSION-$OSARCH-musl"
      if download_probe "$YO_DIST_BASE_URL/$VERSION/$musl_bundle.tar.gz"; then
        info "Using the static musl Linux bundle (runs on glibc and musl alike)."
        bundle="$musl_bundle"
      elif is_musl; then
        warn "musl libc detected, but $VERSION publishes no $musl_bundle bundle."
        warn "Falling back to the glibc bundle, which will NOT run here."
        warn "Prefer:  --from-source   (compiles yo.c with your own toolchain)"
      else
        info "$VERSION predates the static musl bundles — using its glibc bundle."
      fi
    fi
  fi
  url="$YO_DIST_BASE_URL/$VERSION/$bundle.tar.gz"
  target="$PREFIX/lib/yo/$VERSION"
  bindir="$PREFIX/bin"

  info "Installing Yo $VERSION for $OSARCH"
  info "  bundle:  $url"
  info "  target:  $target"
  info "  command: $bindir/yo"

  if [ "$DRYRUN" = "yes" ]; then
    info "(dry run — stopping before any change)"
    return 0
  fi

  if [ -e "$target" ] && [ -z "$FORCE" ]; then
    info "$VERSION is already installed at $target (use --force to reinstall)."
  else
    make_temp_dir
    info "Downloading.."
    if ! download_file "$url" "$YO_TEMP_DIR/$bundle.tar.gz"; then
      stop "Unable to download: $url
  There may be no bundle for this platform ($OSARCH) at $VERSION.
  Available targets: linux-x64-musl, linux-arm64-musl, macos-arm64, macos-x64, windows-x64.
  Pick another release with --version=<tag>, or build from source."
    fi

    info "Extracting.."
    tar -xzf "$YO_TEMP_DIR/$bundle.tar.gz" -C "$YO_TEMP_DIR" \
      || stop "Failed to extract $bundle.tar.gz"

    # The bundle keeps bin/, std/, vendor/, pack/ and docs/ as SIBLINGS:
    # the compiler finds its standard library by walking up from its own
    # executable, resolves the vendored mimalloc as <std>/../vendor, and the
    # pack/docs lookups walk up the same way. Installing them apart breaks
    # that. Move the extracted tree in one piece.
    if [ ! -d "$YO_TEMP_DIR/$bundle/std" ] || [ ! -d "$YO_TEMP_DIR/$bundle/bin" ]; then
      stop "Unexpected bundle layout in $bundle.tar.gz (missing bin/ or std/)"
    fi

    if [ -e "$target" ]; then
      writable_parent "$PREFIX/lib/yo" && rm -rf "$target" || sudocmd rm -rf "$target"
    fi
    mkdirp "$PREFIX/lib/yo"
    movedir "$YO_TEMP_DIR/$bundle" "$target"
  fi

  mkdirp "$bindir"
  yo_exe="$target/bin/yo"
  [ -x "$yo_exe" ] || stop "Installed bundle has no executable at $yo_exe"
  if writable_parent "$bindir"; then
    ln -sf "$yo_exe" "$bindir/yo"
  else
    sudocmd ln -sf "$yo_exe" "$bindir/yo"
  fi
  info "Linked $bindir/yo -> $yo_exe"
}

#---------------------------------------------------------
# The bundled C toolchain
#
# On a Linux machine with no C compiler that reads LLVM IR, the installed `yo`
# fetches its own:
# clang and lld with the C libraries of its targets, checked against the hash
# that is in `yo` itself. A release that has none says so, and the C compiler
# then comes from the system's package manager, as before.
#---------------------------------------------------------

install_toolchain() {
  if [ -n "$NO_TOOLCHAIN" ] || [ "$OSNAME" != "linux" ] || [ "$DRYRUN" = "yes" ] || has_c_compiler; then
    return 0
  fi
  make_temp_dir
  yo_exe="$PREFIX/lib/yo/$VERSION/bin/yo"
  info "No clang 18 or newer found; asking for Yo's own C toolchain.."
  if writable_parent "$PREFIX/lib/yo"; then
    "$yo_exe" toolchain install > "$YO_TEMP_DIR/toolchain.log" 2>&1 && HAVE_TOOLCHAIN="yes"
  else
    sudocmd "$yo_exe" toolchain install > "$YO_TEMP_DIR/toolchain.log" 2>&1 && HAVE_TOOLCHAIN="yes"
  fi
  if [ -n "$HAVE_TOOLCHAIN" ]; then
    info "$(tail -1 "$YO_TEMP_DIR/toolchain.log")"
  elif grep -q 'no toolchain is published\|unknown subcommand' "$YO_TEMP_DIR/toolchain.log"; then
    info "$VERSION has none for this machine."
  else
    warn "The C toolchain could not be installed:"
    warn "$(cat "$YO_TEMP_DIR/toolchain.log")"
  fi
}

#---------------------------------------------------------
# Source install (the single-file yo.c)
#
# Used when the platform has no native bundle, or when the caller passes
# -cc/-cflags. The published yo.c carries one complete translation unit per
# platform behind preprocessor conditionals, so the same file builds anywhere
# with a C compiler (plans/reference/PORTABLE_C_DISTRIBUTION.md).
#
# The compiled binary still needs std/ at runtime — it is a compiler, not a
# self-contained program — so the release SOURCE tarball is fetched for it and
# laid out in exactly the bundle's shape (bin/ and std/ as siblings), which is
# what the executable-relative std lookup expects. The tarball carries no
# submodule contents, so no vendor/mimalloc is installed: the published C is the
# libc-allocator flavor and needs none, but a root that declares `Mimalloc`
# (std/heap/mimalloc) is a hard error under such an install
# (docs/en-US/EXPLICIT_ALLOCATORS.md).
#---------------------------------------------------------

pick_c_compiler() {
  if [ -n "$CC_OVERRIDE" ]; then
    has_cmd "$CC_OVERRIDE" || stop "C compiler not found: $CC_OVERRIDE"
    echo "$CC_OVERRIDE"; return 0
  fi
  if has_cmd cc; then echo "cc"; return 0; fi
  if has_cmd clang; then echo "clang"; return 0; fi
  if has_cmd gcc; then echo "gcc"; return 0; fi
  stop "No C compiler found. Install clang or gcc, or pass --c-compiler <cc>."
}

# The published yo.c calls OpenSSL (std's TLS), so its link needs the two libraries. They are found as the compiler
# finds them for a program of yours (_probe_openssl in src/cli.yo): pkg-config, also in Homebrew's keg, which is not on
# pkg-config's default path. Without pkg-config: the keg itself, else the system's own paths.
openssl_flags() {
  if has_cmd pkg-config; then
    for pc_dir in "${PKG_CONFIG_PATH:-}" /opt/homebrew/opt/openssl/lib/pkgconfig /usr/local/opt/openssl/lib/pkgconfig; do
      found="$(PKG_CONFIG_PATH="$pc_dir" pkg-config --cflags --libs openssl 2>/dev/null)" || continue
      echo "$found"
      return 0
    done
  fi
  for keg in /opt/homebrew/opt/openssl@3 /usr/local/opt/openssl@3; do
    if [ -d "$keg/lib" ]; then
      echo "-I$keg/include -L$keg/lib -lssl -lcrypto"
      return 0
    fi
  done
  echo "-lssl -lcrypto"
}

# The libraries one yo.c needs, read from the file itself: a release that predates std's TLS needs no OpenSSL.
# release.yml links each release's C with this (--print-link-flags), so a new library fails the release, not the user.
link_flags() {  # <yo.c>
  if grep -q '^#include <openssl/' "$1"; then
    echo "$(openssl_flags) -lpthread -lm"
  else
    echo "-lpthread -lm"
  fi
}

# Whether a program that uses OpenSSL compiles and links here.
have_openssl_dev() {
  for probe_cc in "$CC_OVERRIDE" cc clang gcc; do
    if [ -n "$probe_cc" ] && has_cmd "$probe_cc"; then
      make_temp_dir
      # shellcheck disable=SC2046  # the flags are word-split on purpose
      printf '#include <openssl/ssl.h>\nint main(void) { return SSL_CTX_new(TLS_client_method()) == 0; }\n' \
        | "$probe_cc" -x c - -o "$YO_TEMP_DIR/openssl-probe" $(openssl_flags) > /dev/null 2>&1
      return $?
    fi
  done
  has_cmd pkg-config && pkg-config --exists openssl 2>/dev/null
}

# The C for this host: one file per platform, named by its triple. On Linux it is the glibc one, which compiles under
# musl too (scripts/release_asset_triple.sh).
portable_c_triple() {
  case "$OSNAME-$arch" in
    linux-x64)   echo "x86_64-unknown-linux-gnu";;
    linux-arm64) echo "aarch64-unknown-linux-gnu";;
    *) host_triple;;
  esac
}

install_from_source() {
  # Releases publish one yo-<v>-<triple>.c.gz per platform; some older ones name it yo-<v>-<os>-<arch>.c.gz, and the
  # oldest publish only the merged yo-<v>.c.gz. Probe in that order.
  cfile=""
  for name in "$(portable_c_triple)" "$OSARCH"; do
    if [ -n "$name" ] && download_probe "$YO_DIST_BASE_URL/$VERSION/yo-$VERSION-$name.c.gz"; then
      cfile="yo-$VERSION-$name.c.gz"
      break
    fi
  done
  if [ -z "$cfile" ]; then
    info "$VERSION has no yo.c of its own for $OSARCH: using the merged file."
    cfile="yo-$VERSION.c.gz"
  fi
  curl_url="$YO_DIST_BASE_URL/$VERSION/$cfile"
  src_url="https://github.com/$YO_REPO/archive/refs/tags/$VERSION.tar.gz"
  target="$PREFIX/lib/yo/$VERSION"
  bindir="$PREFIX/bin"
  CC_BIN="$(pick_c_compiler)"

  info "Installing Yo $VERSION for $OSARCH FROM SOURCE"
  info "  yo.c:     $curl_url"
  info "  std:      $src_url"
  info "  compiler: $CC_BIN"
  [ -n "$CFLAGS_OVERRIDE" ] && info "  cflags:   $CFLAGS_OVERRIDE"
  info "  target:   $target"

  if [ "$DRYRUN" = "yes" ]; then
    info "(dry run — stopping before any change)"
    return 0
  fi

  make_temp_dir
  info "Downloading yo.c.."
  download_file "$curl_url" "$YO_TEMP_DIR/$cfile" \
    || stop "Unable to download $curl_url
  $VERSION may predate the single-file yo.c artifact. Try a newer --version."
  gzip -dc "$YO_TEMP_DIR/$cfile" > "$YO_TEMP_DIR/yo.c" \
    || stop "Failed to decompress $cfile"

  info "Downloading the standard library.."
  download_file "$src_url" "$YO_TEMP_DIR/src.tar.gz" \
    || stop "Unable to download the source tarball: $src_url"
  (cd "$YO_TEMP_DIR" && tar -xzf src.tar.gz) || stop "Failed to extract the source tarball"
  src_std="$(find "$YO_TEMP_DIR" -maxdepth 2 -type d -name std | head -1)"
  [ -n "$src_std" ] || stop "The source tarball has no std/ directory"

  # -w: the emitted C is machine-generated and warns freely; warnings here are
  # noise, not signal, and would bury a real error.
  info "Compiling yo.c (this takes a while).."
  # shellcheck disable=SC2046,SC2086  # both sets of flags are intentionally word-split
  "$CC_BIN" -std=c11 -fno-strict-aliasing -fwrapv -ffp-contract=off -w -O2 \
    "$YO_TEMP_DIR/yo.c" -o "$YO_TEMP_DIR/yo" $CFLAGS_OVERRIDE $(link_flags "$YO_TEMP_DIR/yo.c") \
    || stop "Failed to compile yo.c with $CC_BIN.
The compiler links OpenSSL: its development files must be installed (libssl-dev, openssl-devel;
macOS: brew install openssl@3)."

  info "Installing.."
  stage="$YO_TEMP_DIR/stage"
  mkdir -p "$stage/bin"
  mv "$YO_TEMP_DIR/yo" "$stage/bin/yo"
  chmod +x "$stage/bin/yo"
  cp -R "$src_std" "$stage/std"
  # Sibling tests (`std/**/*.test.yo`) are for `yo test ./std`, not for users.
  find "$stage/std" -name "*.test.yo" -delete

  if [ -e "$target" ]; then
    writable_parent "$PREFIX/lib/yo" && rm -rf "$target" || sudocmd rm -rf "$target"
  fi
  mkdirp "$PREFIX/lib/yo"
  movedir "$stage" "$target"

  mkdirp "$bindir"
  yo_exe="$target/bin/yo"
  [ -x "$yo_exe" ] || stop "Source install produced no executable at $yo_exe"
  if writable_parent "$bindir"; then
    ln -sf "$yo_exe" "$bindir/yo"
  else
    sudocmd ln -sf "$yo_exe" "$bindir/yo"
  fi
  info "Linked $bindir/yo -> $yo_exe"
}

writable_parent() {  # <dir>
  d="$1"
  while [ ! -e "$d" ] && [ "$d" != "/" ]; do d="$(dirname "$d")"; done
  [ -w "$d" ]
}

mkdirp() {  # <dir>
  if [ -d "$1" ]; then return 0; fi
  if writable_parent "$1"; then
    mkdir -p "$1"
  else
    sudocmd mkdir -p "$1"
  fi
}

movedir() {  # <src> <dst>
  if writable_parent "$(dirname "$2")"; then
    mv "$1" "$2"
  else
    sudocmd mv "$1" "$2"
  fi
}

#---------------------------------------------------------
# Verify
#
# A downloaded binary is not a working install: std must resolve, the vendored
# mimalloc must be found, and the C compiler must link. Compiling a hello world
# is the only check that exercises all three.
#---------------------------------------------------------

verify_install() {
  if [ -n "$NO_VERIFY" ]; then return 0; fi
  if [ "$DRYRUN" = "yes" ]; then return 0; fi
  if ! has_c_compiler; then
    warn "Skipping verification: no C compiler available."
    return 0
  fi
  make_temp_dir
  cat > "$YO_TEMP_DIR/hello.yo" <<'YOEOF'
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  println(`Yo is installed`);
});
export(main);
YOEOF
  info "Verifying (compiling a hello world).."
  if ! "$PREFIX/lib/yo/$VERSION/bin/yo" compile "$YO_TEMP_DIR/hello.yo" -o "$YO_TEMP_DIR/hello" > "$YO_TEMP_DIR/verify.log" 2>&1 ; then
    warn "Verification FAILED. Compiler output:"
    warn "$(cat "$YO_TEMP_DIR/verify.log")"
    # This script installs the LATEST release, not the one it shipped with, so
    # an old local copy can hand a hello world to a newer compiler that no
    # longer accepts it. Say so: the compiler output alone reads like a broken
    # release.
    warn "If this copy of install.sh is older than $VERSION, it may be compiling a hello world that $VERSION no longer accepts. Re-fetch the installer and retry:"
    warn "  curl -fsSL https://shd101wyy.github.io/Yo/install.sh | sh"
    stop "The install is present but cannot compile. See the output above."
  fi
  out="$("$YO_TEMP_DIR/hello" 2>&1 || true)"
  if [ "$out" != "Yo is installed" ]; then
    stop "Verification FAILED: the compiled program printed '$out'"
  fi
  info "Verified: compiled and ran a hello world."
}

#---------------------------------------------------------
# Uninstall
#---------------------------------------------------------

uninstall_dist() {
  root="$PREFIX/lib/yo"
  if [ -n "$VERSION" ]; then
    targets="$root/$VERSION"
  else
    targets="$root"
  fi

  if [ ! -e "$targets" ]; then
    info "Nothing to uninstall at $targets"
    return 0
  fi

  if [ -z "$FORCE" ]; then
    printf "Remove %s and the 'yo' command? [yN] " "$targets"
    read -r answer
    case "$answer" in
      [Yy]*) ;;
      *) info "Cancelled."; return 0;;
    esac
  fi

  if [ "$DRYRUN" = "yes" ]; then
    info "(dry run) would remove $targets and $PREFIX/bin/yo"
    return 0
  fi

  # Only remove the command if it points into what we are deleting.
  link="$PREFIX/bin/yo"
  if [ -L "$link" ]; then
    case "$(readlink "$link")" in
      "$root"/*)
        if writable_parent "$PREFIX/bin"; then rm -f "$link"; else sudocmd rm -f "$link"; fi
        info "Removed $link";;
    esac
  fi

  if writable_parent "$root"; then rm -rf "$targets"; else sudocmd rm -rf "$targets"; fi
  info "Removed $targets"

  # Tidy up an empty $PREFIX/lib/yo left behind by a versioned uninstall.
  if [ -d "$root" ] && [ -z "$(ls -A "$root" 2>/dev/null)" ]; then
    if writable_parent "$root"; then rmdir "$root"; else sudocmd rmdir "$root"; fi
  fi
}

#---------------------------------------------------------
# PATH advice
#---------------------------------------------------------

path_advice() {
  bindir="$PREFIX/bin"
  if on_path "$bindir"; then return 0; fi
  info ""
  info "NOTE: $bindir is not on your PATH. Add it with:"
  info "    export PATH=\"$bindir:\$PATH\""
  info "and put that line in your shell profile (~/.bashrc, ~/.zshrc, ..)."
}

#---------------------------------------------------------
# Main
#---------------------------------------------------------

main_help() {
  echo "usage: install.sh [options]"
  echo ""
  echo "options:"
  echo "  -q, --quiet              suppress output"
  echo "  -f, --force              overwrite an existing install / skip prompts"
  echo "  -p, --prefix=<dir>       install prefix (default: \$HOME/.local)"
  echo "  -v, --version=<tag>      release to install (default: latest)"
  echo "      --from-source        build from the published single-file yo.c"
  echo "  -cc, --c-compiler=<cc>   C compiler for the source build (implies --from-source)"
  echo "  -cflags, --c-flags=<f>   extra C flags for the source build (implies --from-source)"
  echo "  -u, --uninstall          uninstall instead of install"
  echo "      --no-deps            do not install system dependencies"
  echo "      --no-toolchain       do not fetch Yo's own C toolchain when there is no C compiler"
  echo "      --no-verify          skip the post-install hello-world compile"
  echo "      --dry-run            show what would happen, change nothing"
  echo "  -h, --help               show this help"
  echo ""
  echo "Installs to <prefix>/lib/yo/<tag> and links <prefix>/bin/yo."
  echo ""
  echo "examples:"
  echo "  install.sh                                  # latest, into ~/.local"
  echo "  install.sh --version=v0.2.3                 # a specific release"
  echo "  install.sh --prefix=/usr/local              # system-wide (uses sudo)"
  echo "  install.sh --no-deps --no-verify -f         # unattended (CI)"
  echo "  install.sh --from-source                    # compile yo.c locally"
  echo "  install.sh -cc=gcc -cflags='-march=native'  # source build, chosen toolchain"
  echo ""
  echo "The source build works where no bundle can run - notably Alpine/musl and"
  echo "NixOS, whose loaders the prebuilt glibc binary cannot use."
}

main_install() {
  detect_osarch
  resolve_version
  # A source install compiles yo.c, so its C compiler comes first.
  if [ -n "$FROM_SOURCE" ]; then install_dependencies; fi
  # check_dynamic_loader detects the two distros where the published Linux
  # bundle cannot run at all (musl/Alpine, and NixOS where
  # /lib64/ld-linux-x86-64.so.2 does not exist). Building from the published
  # yo.c fixes BOTH, because the user's own C compiler links against their own
  # libc and loader — the source path is the real answer there, not a warning.
  # On musl the STATIC musl bundle needs no loader at all, so install_dist
  # handles it and this advice would be actively misleading — it would send an
  # Alpine user to a source build they no longer need. Suppress it there and
  # let install_dist decide (it warns and falls back on its own if the release
  # has no musl bundle). NixOS still lands here, which is the case the source
  # path genuinely fixes.
  if [ -z "$FROM_SOURCE" ] && ! is_musl && ! check_dynamic_loader; then
    info ""
    info "The prebuilt bundle cannot run on this system, but the published"
    info "single-file yo.c can be compiled here. Re-run with:"
    info "    install.sh --from-source"
    info "(or pass --c-compiler <cc> / --c-flags '<flags>' to choose the toolchain)"
  fi
  if [ -n "$FROM_SOURCE" ]; then
    install_from_source
  else
    install_dist
    install_toolchain
    install_dependencies
  fi
  check_c_compiler
  check_git
  if [ "$DRYRUN" = "yes" ]; then
    return 0
  fi
  verify_install
  path_advice
  info ""
  info "Yo $VERSION is installed. Try:"
  info "    yo --help"
}

main_uninstall() {
  detect_osarch
  uninstall_dist
}

process_options "$@"
case "$MODE" in
  help)      main_help;;
  uninstall) main_uninstall;;
  link-flags) link_flags "$LINK_FLAGS_C";;
  *)         main_install;;
esac
