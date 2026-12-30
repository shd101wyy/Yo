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
# std evaluated once (src/std-image.yo): made by the binary that ships, for that binary, and used from beside std. A
# bundle without one works, only slower, and the tag is pushed by now: a failure here is a warning, not the end of the
# release, and both smoke tests say whether the bundle has one. CI's musl leg fails on the same.
if [ "$(uname -s)" = Linux ]; then
  printf 'main :: (fn() -> unit)(());\nexport(main);\n' > image.yo
  "$name/bin/yo" __std-image "$name/std.img" compile image.yo --std-path "$name/std" --skip-c-compiler --emit-c-to image.c || {
    rm -f "$name/std.img"
    echo "::warning::no image of std in $name: std is evaluated in every run"
    echo "**$name has no image of std** (std.img): it works, and evaluates std in every run. The step \"Assemble the bundle\" says why." >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  }
  ls -l "$name"
fi
tar -czf "$name.tar.gz" "$name"
