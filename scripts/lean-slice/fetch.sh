#!/usr/bin/env bash
# Fetches the slice that `export.sh` writes, without a Lean toolchain:
#
#   scripts/lean-slice/fetch.sh <out.ndjson>
#
# The release `lean-slice` holds one asset for each slice, named by the start of the
# export's sha256, so a commit finds the slice it was written against. The export must
# have the whole sha256 that `lia.sha256` records.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: fetch.sh <out.ndjson>}
want=$(cat "$here/lia.sha256")
asset=lia-${want:0:16}.ndjson.gz
url=https://github.com/shd101wyy/Yo/releases/download/lean-slice/$asset
packed=$(mktemp)
trap 'rm -f "$packed"' EXIT
curl -fsSL --retry 3 --retry-all-errors -o "$packed" "$url" || {
  echo "cannot fetch $url: a new slice is published with \`gh release upload lean-slice $asset\`" >&2
  exit 1
}
gzip -dc "$packed" > "$out"
got=$({ sha256sum "$out" 2> /dev/null || shasum -a 256 "$out"; } | cut -d' ' -f1)
if [ "$got" != "$want" ]; then
  rm -f "$out"
  echo "$asset has sha256 $got when unpacked, and lia.sha256 records $want" >&2
  exit 1
fi
echo "$out: $(wc -c < "$out") bytes, sha256 $got"
