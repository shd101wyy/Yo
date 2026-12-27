# Sourced by `export.sh` and `check-proofs.sh`, with $here (this directory) and $work (a
# scratch directory) set: puts the pinned Lean on PATH and compiles `Yo/Lia.lean` into
# $work/lib.
#
# LEAN_HOME names an unpacked Lean toolchain of the version below; without it the
# archive is fetched and must have the sha256 below.
VERSION=4.38.0-rc1
ARCHIVE=lean-$VERSION-linux.tar.zst
URL=https://github.com/leanprover/lean4/releases/download/v$VERSION/$ARCHIVE
SHA256=c16c21c370fc7a2ac176bf63413354be151503eaa39f3d888bdd39472a92054c
if [ -z "${LEAN_HOME:-}" ]; then
  command -v zstd > /dev/null || { echo "need zstd to unpack $ARCHIVE" >&2; exit 1; }
  curl -fsSL --retry 3 -o "$work/$ARCHIVE" "$URL"
  echo "$SHA256  $work/$ARCHIVE" | sha256sum -c - >&2
  mkdir "$work/lean"
  tar --zstd -xf "$work/$ARCHIVE" -C "$work/lean" --strip-components=1
  LEAN_HOME=$work/lean
fi
export PATH="$LEAN_HOME/bin:$PATH"   # leanexport calls `lean`
found=$(lean --version)
case "$found" in *"version $VERSION,"*) ;; *) echo "need Lean $VERSION, found: $found" >&2; exit 1 ;; esac
mkdir -p "$work/lib/Yo"
# From its directory: the names of private lemmas hold the path as it is given.
(cd "$here" && lean -o "$work/lib/Yo/Lia.olean" Yo/Lia.lean)
