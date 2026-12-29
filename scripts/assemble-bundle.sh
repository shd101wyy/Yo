#!/usr/bin/env bash
# Puts a release archive together: <name>/ and <name>.tar.gz in the current directory.
#
#   bash scripts/assemble-bundle.sh <name> <yo executable>
#
# Run from the repository root, with the submodules there. release.yml's two bundle jobs call it.
set -euo pipefail
name=${1:?usage: assemble-bundle.sh <name> <yo executable>}
exe=${2:?usage: assemble-bundle.sh <name> <yo executable>}

rm -rf "$name" "$name.tar.gz"
mkdir -p "$name/bin" "$name/vendor/mimalloc" "$name/docs"
case "$exe" in *.exe) cp "$exe" "$name/bin/yo.exe" ;; *) cp "$exe" "$name/bin/yo" ;; esac
cp -R std "$name/std"
# Sibling tests (`std/**/*.test.yo`) are for `yo test ./std`, not for users.
find "$name/std" -name "*.test.yo" -delete
bash scripts/lean-slice/check-bundle.sh "$name/std"
# mimalloc must be a SIBLING of std: the compiler resolves it as dirname(std)/vendor. Only what a build of it reads,
# and its licence: its docs/ holds pages made by Doxygen with scripts under other licences (MIT, GPL-2.0), and its bin/
# holds Windows programs that nothing here uses.
cp -R vendor/mimalloc/include vendor/mimalloc/src vendor/mimalloc/LICENSE "$name/vendor/mimalloc/"
# `yo context` looks for pack/context.md beside the version directory, as it finds std/, and `yo context --docs` for
# docs/en-US/.
cp -R pack "$name/pack"
cp -R docs/en-US "$name/docs/en-US"
cp LICENSE.md THIRD-PARTY-NOTICES.txt "$name/"
bash scripts/check-notices.sh "$name"
# std evaluated once (src/std-image.yo), used from beside std. Windows has no image of std yet.
case "$exe" in *.exe) ;; *) bash scripts/bundle-std-image.sh write "$name" ;; esac
ls -l "$name"
tar -czf "$name.tar.gz" "$name"
