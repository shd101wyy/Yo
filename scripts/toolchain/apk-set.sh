#!/bin/sh
# Checks that this Alpine container has exactly the packages that toolchain.lock pins for a build, by content: every
# installed package counts, those that came with the image or as a dependency too. It installs and changes nothing.
#
#   sh scripts/toolchain/apk-set.sh <build>     yo-cc or sysroots, after its `apk add`
#
# The set is one line for each package: its name, its version and the checksum apk recorded for it. toolchain.lock holds
# the SHA-256 of the sorted lines (`apk-set <build> <architecture> <SHA-256>`). When it differs, the lines are printed:
# compare them with the last good run's log, and move the pin on purpose.
set -eu
set_of() {
  awk -F: '/^C:/ { sum = substr($0, 3) } /^P:/ { name = $2 } /^V:/ { print name, substr($0, 3), sum }' /lib/apk/db/installed |
    LC_ALL=C sort
}
arch=$(uname -m)
have=$(set_of | sha256sum | cut -d' ' -f1)
want=$(awk -v build="$1" -v arch="$arch" '$1 == "apk-set" && $2 == build && $3 == arch { print $4 }' toolchain.lock)
set_of
if [ "$have" != "$want" ]; then
  echo "apk-set.sh: the packages above have the hash $have, and toolchain.lock pins ${want:-none} for $1 on $arch" >&2
  exit 1
fi
echo "apk-set.sh: the $(set_of | wc -l) packages of $1 on $arch are the pinned ones, $have"
