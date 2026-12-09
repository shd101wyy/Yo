#!/usr/bin/env bash
# Prints the rows of plans/DECISIONS.tsv about a subject, so a proposal or an
# advisor's brief starts from what is already decided
# (plans/backlog/AGENT_ONLY_POSITION.md §3.2, DC-3).
#
#   bash scripts/decisions-for.sh derive errors   # rows tagged derive OR errors
#   bash scripts/decisions-for.sh REMOVE_MACROS   # rows whose id is REMOVE_MACROS.*
#   bash scripts/decisions-for.sh --tags          # every tag, with its row count
#
# An argument matches a row when it equals one of the row's tags (case does not
# matter), or equals its id, or is the id's part before the dot. The output is
# tab-separated: id, status, rule, anchor. Exit 1 when nothing matches.
set -uo pipefail
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")/.." || exit 1
TSV="${DECISIONS_TSV:-plans/DECISIONS.tsv}"

if [ "$#" -eq 0 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
  sed -n '2,12p' "$SELF" | sed 's/^# \{0,1\}//'
  exit 2
fi

if [ "$1" = "--tags" ]; then
  tail -n +2 "$TSV" | cut -f3 | tr ',' '\n' | sort | uniq -c | sort -k1,1nr -k2 | awk '{ printf "%s\t%s\n", $2, $1 }'
  exit 0
fi

tail -n +2 "$TSV" | awk -F'\t' -v q="$*" '
  BEGIN { n = split(tolower(q), want, " ") }
  {
    split(tolower($3), tags, ",")
    id = $1; pre = id; sub(/\..*/, "", pre)
    hit = 0
    for (i = 1; i <= n && !hit; i++) {
      if (want[i] == tolower(id) || want[i] == tolower(pre)) hit = 1
      for (t in tags) if (tags[t] == want[i]) hit = 1
    }
    if (hit) { printf "%s\t%s\t%s\t%s\n", $1, $2, $4, $5; found = 1 }
  }
  END { exit found ? 0 : 1 }
' && exit 0
echo "decisions-for: no row matches \"$*\"; bash scripts/decisions-for.sh --tags lists the tags" >&2
exit 1
