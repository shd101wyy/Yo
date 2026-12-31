#!/bin/sh
# Fetches sources that toolchain.lock pins, checks their hashes and unpacks each into <dir>/<name>. What is there already
# is kept.
#
#   sh scripts/toolchain/fetch-pins.sh <dir> <name>...
set -eu
dir=$1
shift
mkdir -p "$dir"
for name in "$@"; do
  [ ! -e "$dir/$name" ] || continue
  read -r _ _ sha url <<LINE
$(grep "^$name " toolchain.lock)
LINE
  curl -fsSL --retry 3 --retry-connrefused -o "$dir/$name.dl" "$url"
  have=$( (sha256sum "$dir/$name.dl" 2>/dev/null || shasum -a 256 "$dir/$name.dl") | cut -d' ' -f1)
  [ "$have" = "$sha" ] || { echo "fetch-pins.sh: $url has the SHA-256 $have, and toolchain.lock pins $sha" >&2; exit 1; }
  rm -rf "$dir/$name.part"
  mkdir "$dir/$name.part"
  case $url in
    *.zip) unzip -q "$dir/$name.dl" -d "$dir/$name.part" ;;
    *) tar xf "$dir/$name.dl" -C "$dir/$name.part" --strip-components=1 ;;
  esac
  rm "$dir/$name.dl"
  mv "$dir/$name.part" "$dir/$name"
  echo "$name: $sha"
done
