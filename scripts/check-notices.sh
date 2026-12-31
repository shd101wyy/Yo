#!/usr/bin/env bash
# Checks the notices of the work by others that Yo's downloads contain (plans/reference/THIRD_PARTY_LICENCES.md).
#
#   bash scripts/check-notices.sh            the tree: THIRD-PARTY-NOTICES.txt has every text and names the versions in use
#   bash scripts/check-notices.sh <bundle>   a release archive before it is packed: the notices are in it
#
# A new piece of work by others adds its section to THIRD-PARTY-NOTICES.txt, its row to the table and its line here.
set -euo pipefail
cd "$(dirname "$0")/.."
notices=THIRD-PARTY-NOTICES.txt
failed=0
bad() { echo "::error::$*" >&2; failed=1; }
has() { grep -qF -- "$1" "$notices" || bad "$notices does not have: $1"; }

[ -s "$notices" ] || { bad "$notices is missing"; exit 1; }

if [ $# -gt 0 ]; then
  for file in LICENSE.md "$notices"; do
    cmp -s "$file" "$1/$file" || bad "$1/$file is missing or is not the tree's"
  done
  cmp -s vendor/mimalloc/LICENSE "$1/vendor/mimalloc/LICENSE" || bad "$1/vendor/mimalloc/LICENSE is missing or is not mimalloc's"
  for file in lean-slice-license.md lean-slice-notice.md; do
    [ -s "$1/std/spec/$file" ] || bad "$1/std/spec/$file is missing"
  done
  # The section of mimalloc is the text of the vendored version. No Python here: Windows runners have it under another name.
  while IFS= read -r line; do
    [ -z "$line" ] || grep -qxF -- "$line" <(tr -d '\r' < "$notices") || bad "$notices does not have this line of vendor/mimalloc/LICENSE: $line"
  done < <(tr -d '\r' < vendor/mimalloc/LICENSE)
  [ "$failed" = 0 ] && echo "$1 has the notices"
  exit "$failed"
fi

# One line of every text.
has "Copyright © 2005-2020 Rich Felker, et al."
has "Copyright (c) 1998-2026 The OpenSSL Project Authors"
has "Microsoft Corporation, Daan Leijen"
has "UNICODE LICENSE V3"
has "Copyright (c) WHATWG (Apple, Google, Mozilla, Microsoft)."
has "Redistributions in binary form must reproduce the above copyright notice,"
has "Copyright (c) 2013-14 Microsoft Corporation. All rights reserved."
has "Copyright (c) 2015 Vitaly Puzrin."
has "Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin."
has "Copyright (c) 2014-2015 Vitaly Puzrin, Alex Kocharin."
has "Copyright (c) 2014 Vitaly Puzrin."
has "Copyright (c) 2015 Vitaly Puzrin, Alex Kocharin."
has "Copyright (c) 2014 Jonathan Ong"
has "Copyright Mathias Bynens"
has "University of Illinois/NCSA"
has "Copyright (c) 2019 Luca Ban - Mesqueeb"
has "Copyright (C) 2012-2015 by Vitaly Puzrin"
has "Copyright (C) 2017-present by Andrea Giammarchi"
has "Copyright (c) 2018 jebbs"
has "END OF TERMS AND CONDITIONS"
has "Mozilla Public License Version 2.0"

# The versions it names are the ones in use.
value() { # <what> <file> <sed script that prints it>
  local v
  v=$(sed -n "$3" "$2" | head -n 1)
  [ -n "$v" ] || { echo "::error::$2: cannot read the version of $1" >&2; return 1; }
  echo "$v"
}
markdown=$(value markdown-yo yo.lock '/^name = "markdown-yo"$/,/^commit/s/^version = "\(.*\)"$/\1/p')
alpine=$(value Alpine .github/workflows/release.yml 's/.*docker run .* alpine:\([0-9.]*\) .*/\1/p')
lean=$(value Lean scripts/lean-slice/toolchain.sh 's/^VERSION=\(.*\)$/\1/p')
unicode=$(value Unicode std/string/unicode.yo 's/.* apply the Unicode \([0-9.]*\)$/\1/p')
has "markdown-yo $markdown "
has "markdown-yo/blob/v$markdown/src/inline/html5-embed.yo"
has "Alpine Linux $alpine"
has "version $lean"
has "version $unicode."

[ "$failed" = 0 ] && echo "$notices has every text, and names the versions in use"
exit "$failed"
