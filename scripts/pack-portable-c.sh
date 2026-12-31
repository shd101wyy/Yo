#!/usr/bin/env bash
# Packs one platform's C for the release, with the licence and the notices of what is in it as a comment on top.
#
#   bash scripts/pack-portable-c.sh <in.c> <out.c.gz>
#
# Run from the repository root. The comment is `//` lines: the notices hold `*/`, in musl's file names.
set -euo pipefail
in=${1:?usage: pack-portable-c.sh <in.c> <out.c.gz>}
out=${2:?usage: pack-portable-c.sh <in.c> <out.c.gz>}
{
  echo "// The Yo compiler as C. SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception"
  echo "// Copyright (c) 2023 - 2026 Yiyi Wang. https://github.com/shd101wyy/Yo/blob/develop/LICENSE.md"
  echo "//"
  # A backslash at the end of a line would take the next line into the comment.
  sed -e 's/[\\[:space:]]*$//' -e 's|^|// |' -e 's/ *$//' THIRD-PARTY-NOTICES.txt
  cat "$in"
} | gzip -9 -c > "$out"
# Read all of it: with pipefail, a reader that stops early fails the pipe.
gzip -dc "$out" | awk '/^\/\/ Third-party notices of Yo$/ { n = 1 } END { exit !n }' || {
  echo "::error::$out has no notices" >&2
  exit 1
}
