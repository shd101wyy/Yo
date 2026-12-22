#!/usr/bin/env bash
# Three assertions over issues/:
#   1. no doc exists in more than one of root/, fixed/, retired/, questions/
#   2. every cited issues/** path resolves
#   3. root docs carry a **Severity:** verdict; questions/ docs a Recommendation
#
# CHECK 2 -- references to issues/**.md that do not resolve.
#
# REPORTS, never repairs. A non-resolving reference has three causes and only
# one of them is a defect:
#
#   1. STALE          the doc moved (usually into issues/fixed/) and the
#                     citation still names the old place. THIS is the bug --
#                     149 of these had accumulated by 2026-09-14, two of them
#                     in compiler source comments that are read while changing
#                     the very code the doc explains.
#   2. AHEAD OF TREE  the citation names where the doc is about to be, per a
#                     branch this tree does not have. Repairing it REVERTS
#                     someone's work. Run this on the MERGE RESULT, not on a
#                     branch in isolation, or concurrent moves read as stale.
#   3. NOT A CITATION historical prose describing a before-state, or a quoted
#                     `git mv` command. Correct exactly as written, forever.
#                     Common in precisely the docs that discuss moves.
#
# Cases 2 and 3 cannot be told apart from 1 mechanically, which is why this
# prints the offending line and leaves the judgement to a human.
#
# Exit 1 if anything does not resolve, 0 otherwise.
#
# SPEED: no check starts a process per doc or per citation. There are about
# 3000 docs and 9000 citing lines, and a process for each took three minutes;
# one awk or grep over all of them takes seconds. A process is started only to
# word a finding.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0

# ---------------------------------------------------------------------------
# CHECK 1: no doc exists in more than one of root/, fixed/, retired/,
# questions/.
#
# A resolves/doesn't-resolve check is BLIND to this: both paths resolve, and
# the tree simply lies about the open count. Found 2026-09-14 with three docs
# present in BOTH issues/ and issues/fixed/ -- the fixing commits had COPIED
# rather than MOVED, so three already-fixed bugs were counted as open for
# weeks, each root copy a strictly older snapshot still saying OPEN.
#
# It also defeats the obvious triage signal: "cited as issues/fixed/ but
# sitting in root" reads as a stale CITATION, and for these the citation was
# right -- there were two files.
# ---------------------------------------------------------------------------
# Every basename is looked up in all four places, so a pair that does not
# involve the root (fixed/ + questions/, fixed/ + retired/, retired/ +
# questions/) is seen as well as root + one of them. Added 2026-11-30: a decided
# question was COPIED into fixed/ with its questions/ original left behind, and
# a root-only comparison passed it (issues/fixed/2026-11-30-check-issue-refs-
# misses-a-doc-duplicated-between-fixed-and-questions.md).
dup_places=$(
  for d in "" fixed retired questions; do
    for f in issues/${d:+$d/}*.md; do
      [ -f "$f" ] || continue
      b=${f##*/}
      [ -z "$d" ] && { [ "$b" = "README.md" ] || [ "$b" = "TRIAGE.md" ]; } && continue
      printf '%s %s\n' "$b" "${d:-root}"
    done
  done
)
[ -z "$dup_places" ] || dup_places+=$'\n'
while IFS= read -r b; do
  [ -n "$b" ] || continue
  where=$(printf '%s' "$dup_places" | awk -v b="$b" '$1 == b { printf "%s%s", (n++ ? ", " : ""), ($2 == "root" ? "issues/" : "issues/" $2 "/") }')
  printf 'DUPLICATE: %s exists in more than one place: %s\n' "$b" "$where"
  printf '    the open count is wrong until one copy is removed; compare them before deleting\n'
  fail=1
done < <(printf '%s' "$dup_places" | awk 'NF { n[$1]++ } END { for (b in n) if (n[b] > 1) print b }' | sort)
# A doc filed under fixed/ or retired/ whose status line still reads a BARE
# "OPEN" is either a stale header or a live bug hiding in the closed pile --
# both worth a look, and invisible to every other check here. 18 were found on
# 2026-09-15; the one that looked worst (an ArrayList(Waker) tracer said to be
# blocking the channel rewrite) turned out to be a stale header, but only
# reading the CODE established that.
#
# Narrow on purpose: a doc that says "was OPEN", "OPEN -> fixed" or carries a
# FIXED marker in the same line is a normal, honest narration of history.
closed_docs=()
for f in issues/fixed/*.md issues/retired/*.md; do
  [ -f "$f" ] && closed_docs+=("$f")
done
# The first status line among each doc's first 14, as `<path><TAB><line>`. The C
# locale makes `length` and `substr` count bytes, as `cut -c` does.
while IFS=$'\t' read -r f line; do
  [ -n "$f" ] || continue
  printf '%s: filed as closed but its status line still reads OPEN\n' "$f"
  printf '    %s\n' "$line"
  fail=1
done < <(
  [ ${#closed_docs[@]} -eq 0 ] || LC_ALL=C awk '
    FNR <= 14 && !(FILENAME in seen) && tolower($0) ~ /^\*\*status/ {
      seen[FILENAME] = 1
      if ($0 ~ /[Ww]as|FIX|RETIRED/) next
      if (index($0, "OPEN")) printf "%s\t%s\n", FILENAME, substr($0, 1, 100)
    }
  ' "${closed_docs[@]}"
)

# ---------------------------------------------------------------------------
# CHECK 3: every open bug doc carries a Severity verdict, and every doc under
# questions/ carries a Recommendation.
#
# Severity is the triage vocabulary defined in issues/README.md (S1 trust of
# output, S2 bounded functional defect, S3 quality). A root doc without one
# cannot be sorted against the rest of the pile, so "what to fix first" has to
# be re-derived from prose by every reader. Added 2026-09-28 together with
# the initial severity pass over every then-open doc.
#
# questions/ docs are design decisions, not defects: they carry no Severity,
# but each must carry a ## Recommendation section so the queue is always in a
# decidable state rather than an open-ended list of options.
# ---------------------------------------------------------------------------
open_docs=()
for f in issues/*.md; do
  b=${f##*/}
  [ "$b" = "README.md" ] || [ "$b" = "TRIAGE.md" ] && continue
  open_docs+=("$f")
done
# `grep -L` names the docs that have no matching line, in argument order.
while IFS= read -r f; do
  [ -n "$f" ] || continue
  printf '%s: open bug doc with no **Severity:** S1|S2|S3 line (scale: issues/README.md)\n' "$f"
  fail=1
done < <([ ${#open_docs[@]} -eq 0 ] || grep -LE '^\*\*Severity:\*\* S[123]' "${open_docs[@]}")
question_docs=()
for f in issues/questions/*.md; do
  [ -f "$f" ] && question_docs+=("$f")
done
# One line per finding, `R <path>` or `S <path>`, in argument order. The work is
# in END so that an empty doc, which has no line to match, is still reported.
while read -r kind f; do
  case "$kind" in
    R) printf '%s: design question with no ## Recommendation section (state a position for the maintainer)\n' "$f" ;;
    S) printf '%s: questions/ doc carries a Severity line — design decisions are not bugs; drop it\n' "$f" ;;
    *) continue ;;
  esac
  fail=1
done < <(
  [ ${#question_docs[@]} -eq 0 ] || LC_ALL=C awk '
    /^## Recommendation/ { rec[FILENAME] = 1 }
    /^\*\*Severity:\*\* S[123]/ { sev[FILENAME] = 1 }
    END {
      for (i = 1; i < ARGC; i++) {
        if (!(ARGV[i] in rec)) print "R " ARGV[i]
        if (ARGV[i] in sev) print "S " ARGV[i]
      }
    }
  ' "${question_docs[@]}"
)

# Every path under issues/ that exists. A citation of one needs no further look,
# so the shell loop below reads only the few that may not resolve.
present=$(
  for p in issues/* issues/*/*; do
    [ -e "$p" ] && printf '%s\n' "$p"
  done
)
# The awk stage splits each `grep -n` hit into its file, line and text and
# prints one record per path the text cites, `<path><US><file><US><line><US><text>`
# (US is byte 0x1f), and leaves the verdict on an unknown path to the shell.
while IFS=$'\x1f' read -r p file line text; do
  [ -e "$p" ] && continue
  # issues/TRIAGE.md is UNTRACKED and gitignored since 2026-10-07: a locally
  # generated index (scripts/gen-issue-triage.py), never committed, so prose
  # citing it is correct even though it is absent from a fresh checkout.
  [ "$p" = "issues/TRIAGE.md" ] && continue
  printf '%s:%s: does not resolve -> %s\n    %s\n' "$file" "$line" "$p" "$(printf '%s' "$text" | sed 's/^[[:space:]]*//' | cut -c1-100)"
  fail=1
done < <(grep -rnE "issues/(fixed/|retired/|questions/|repros/|patches/)?[A-Za-z0-9._-]+\.(md|yo|patch)" \
           --exclude-dir=.git --exclude-dir=yo-out --exclude-dir=node_modules . 2>/dev/null |
         LC_ALL=C awk '
           FILENAME != "-" { present[$0] = 1; next }
           {
             i = index($0, ":"); file = substr($0, 1, i - 1); rest = substr($0, i + 1)
             i = index(rest, ":"); line = substr(rest, 1, i - 1); text = substr(rest, i + 1)
             # case 3 heuristic: a quoted shell command naming the path
             if (index(text, "git mv") || index(text, "grep -rn") || index(text, "ls issues")) next
             s = text
             while (match(s, /issues\/(fixed\/|retired\/|questions\/|repros\/|patches\/)?[A-Za-z0-9._-]+\.(md|yo|patch)/)) {
               p = substr(s, RSTART, RLENGTH)
               if (!(p in present)) printf "%s\037%s\037%s\037%s\n", p, file, line, text
               s = substr(s, RSTART + RLENGTH)
             }
           }
         ' <(printf '%s\n' "$present") -)
if [ $fail -eq 0 ]; then echo "issues/: no duplicated docs, all cited paths resolve, every open doc triaged"; fi
exit $fail
