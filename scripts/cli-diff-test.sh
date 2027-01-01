#!/usr/bin/env bash
#
# cli-diff-test.sh — golden test harness for CLI SUBCOMMANDS.
# See plans/archive/P1_CLI_PARITY.md §1.
#
# `scripts/diff-test.sh` compares stdout + exit code, which is the right verdict
# for a compiled program. It is useless for `init`/`fetch`/`install`/`cache`/
# `build`/`doc`, whose real output is a DIRECTORY TREE, a cache mutation, or an
# artifact set. This harness runs the subcommand in an isolated sandbox and
# scores the trees as well as stdout+rc against per-case recorded goldens.
#
# It began as a TWO-COMPILER differential (self-hosted vs the TypeScript
# reference) and the name is from that era. The TS compiler was deleted with
# `src/` (P2.5), so goldens are now the only reference — which is exactly the
# post-retirement form the golden mode was built for while both arms still
# existed (plans/archive/P2_5_RETIRE_EXECUTION.md step 12).
#
# Why it exists: in this codebase "ported" can mean "type-checks and is
# unreachable", and `check` cannot tell those apart. `init_project` was 239
# complete, type-checking lines wired to no subcommand; the first time it ran it
# returned rc=139 where the reference returned rc=0.
#
# ── Case layout ────────────────────────────────────────────────────────────
#   tests/cli-cases/<name>/
#     cmd        REQUIRED. One command per line; each line is a shell-quoted
#                argv appended to the compiler binary, run in the sandbox
#                project dir. `#` comments and blank lines are ignored. A line
#                starting with `!` is instead a bash command run in the
#                sandbox project dir with the sandbox HOME — the edit between
#                two builds that an argv cannot make (a source file, `yo.toml`,
#                a store tree). Its output and rc are recorded like a
#                command's; keep it portable (no `sed -i`). `$REPO_ROOT`
#                names the checkout under test.
#     fixture/   OPTIONAL. Copied into the sandbox project dir before running.
#                Files named `*.fixture` are copied with that suffix STRIPPED
#                (`messy.yo.fixture` → `messy.yo`) — for fixtures that must be
#                misformatted `.yo` (the fmt cases), which may not live in the
#                repo as `.yo` or the repo-tree `fmt --check` gate would flag
#                them (same convention as formatter_fixtures/*.input).
#     ignore     OPTIONAL. One path glob per line; matching paths are dropped
#                from the tree comparison (globs match the `./`-prefixed
#                relative path, e.g. `./yo-out/*`).
#     opts       OPTIONAL. KEY=VALUE lines:
#                  stdout=strict|ignore   (default strict)
#                  framing=strict|refit   (default refit; strict validates the
#                                          RAW LSP stream's framing — exact
#                                          CRLFCRLF header terminators and
#                                          exact Content-Length — before any
#                                          normalization; refit recomputes
#                                          headers after path substitution
#                                          and tolerates loose terminators)
#                  stdout_keep=<ERE>      keep ONLY stdout lines matching this
#                                         extended regex before comparing. For
#                                         cases whose output legitimately cannot
#                                         match line-for-line — `build run` shells
#                                         out to a compile, and the two compilers
#                                         emit different (equivalent) C, so clang's
#                                         diagnostics carry different line numbers.
#                                         Prefer this over stdout=ignore: it keeps
#                                         asserting the output that IS comparable
#                                         (the built program's own stdout, the
#                                         build summary) instead of discarding all
#                                         of it.
#                  stdout_keep_match=<ERE> keep ONLY the matched SUBSTRING of
#                                         matching stdout lines (grep -oE).
#                                         For pinning the DIAGNOSTIC inside a
#                                         wrapper line whose remainder is
#                                         environment-specific: a case then
#                                         stops passing on ANY failure and
#                                         starts asserting THE failure. A
#                                         pattern that matches nothing is
#                                         vacuous and fails the case.
#                  stdout_sort=1          sort the lines that are left. For a
#                                         case that asserts WHICH lines come
#                                         out, where their order follows the
#                                         path of the checkout.
#                  cwd=<dir>              run the yo commands in this directory
#                                         of the sandbox project
#                  network=1              (skipped unless --network is passed)
#                  offline=0              run without YO_OFFLINE=1, which every
#                                         other case without network=1 gets:
#                                         a case that fetches a local git
#                                         dependency (./remote.git) needs it,
#                                         since --offline fetches nothing
#                  backend=c              the case is about the C of a program,
#                                         or about a C compiler that reads no
#                                         LLVM IR: it runs with YO_BACKEND=c,
#                                         whatever backend the run has
#                  timeout=<seconds>      (default 300, per command)
#                  env=K=V                extra environment for the run (one
#                                         per line, repeatable). `<PROJ>` and
#                                         `<HOME>` in the value expand to the
#                                         sandbox paths — needed for
#                                         cache-precedence / std-resolution
#                                         cases whose whole point is the env.
#     expected_rc          REQUIRED to score. Golden files recorded via
#     expected_stdout      --record. expected_stdout is absent for
#     expected_tree        stdout=ignore cases; expected_tree /
#     expected_home_tree   expected_home_tree are `snapshot_tree` manifests.
#
# The run gets its own HOME, so `~/.cache/yo` mutations are part of what is
# scored rather than leaking into the user's real cache. Both the project tree
# and the HOME tree are compared.
#
# ── Goldens are the reference ───────────────────────────────────────────────
# The harness runs the case under $YO_SELF_BIN and compares rc, normalized
# stdout, the project tree and the HOME tree against the case's recorded golden
# files. The harness injects YO_STD, so the environment is
# explicit rather than inherited. A case with no recorded goldens is a failure
# (NO-GOLDEN), not a skip — a silently unscored case is indistinguishable from
# a passing one.
#
# Re-record ONLY for an intended behavior change, and review the golden diff in
# the same commit as the change that caused it: that diff is the review surface.
#
#   scripts/cli-diff-test.sh [case ...]            # score against goldens
#   scripts/cli-diff-test.sh --record [case ...]   # (re)record the goldens
#
# ── The backend ─────────────────────────────────────────────────────────────
# A case without `backend=c` runs through the default backend of this machine,
# and `YO_BACKEND=c|llvm scripts/cli-diff-test.sh` through the other one, with
# the same goldens. What only says that LLVM had the functions is left out of
# the comparison: the files a build leaves beside its output
# (`<output>_ir.ll`, `<output>_chunk000.c`, …), and the lines that count
# functions and files.
#
# ── Per-case verdicts (same vocabulary as scripts/diff-test.sh) ─────────────
#   PASS         the run matches the recorded goldens
#   GOLDEN-DIFF  it does not (rc, stdout, project tree, or HOME tree)
#   NO-GOLDEN    the case has no expected_rc — record it or fix the case
#   RECORDED     (--record only) goldens written from this run
#   SKIP         case declared network=1 and --network was not passed
#
# Usage:
#   scripts/cli-diff-test.sh [case ...] [--cases-dir DIR] [--filter SUBSTR]
#                            [--network] [--keep] [-v] [--golden] [--record]
#                            [--shard I/N]
#
# `--golden` is accepted and ignored: golden scoring is the only mode now that
# the TS reference is gone. It is kept so existing callers keep working.
#
# With no case arguments every case under --cases-dir (default
# tests/cli-cases) runs. `--shard I/N` keeps the cases whose index in that
# byte-sorted list (or in the named cases' order) is I modulo N, so N runs
# with I = 0..N-1 score every case once (test.yml's `cli-cases` job).
#
# Env:
#   YO_SELF_BIN        path to the self-hosted binary (default /tmp/yo-self-bin)
#   YO_MAIN_STACK_MB   stack for the self-hosted binary (default 4096)
#
# EXIT: 0 only if every non-SKIP case is PASS.

set -uo pipefail
# The scorecard is an associative array (`declare -A`, bash 4+). macOS's
# /bin/bash 3.2 died on it AFTER every case ran nothing and still exited 0, a
# false green (issues/fixed/2026-10-15-cli-diff-test-exits-0-under-bash-3-2.md).
if (( BASH_VERSINFO[0] < 4 )); then
  echo "cli-diff-test.sh: needs bash 4 or newer (this is ${BASH_VERSION}); run it with a newer bash" >&2
  exit 2
fi

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
# On Windows the root is `C:/Users/...`, but an LSP reply spells it as a file
# URI with the colon percent-encoded (`file:///C%3A/Users/...`, often with a
# lowercase drive letter), which the literal substitution below never matched:
# a golden recorded there carried the recorder's own path. Both URI spellings,
# with the path's leading `/`, are rewritten to <REPO> too, so
# `file:///C%3A/...` normalizes to `file://<REPO>/...` as a POSIX root does.
# Empty elsewhere.
REPO_ROOT_URI_UPPER=""
REPO_ROOT_URI_LOWER=""
if [[ "$REPO_ROOT" =~ ^([A-Za-z]):(/.*)$ ]]; then
  _drive="${BASH_REMATCH[1]}"
  _rest="${BASH_REMATCH[2]}"
  REPO_ROOT_URI_UPPER="/$(printf '%s' "$_drive" | tr '[:lower:]' '[:upper:]')%3A${_rest}"
  REPO_ROOT_URI_LOWER="/$(printf '%s' "$_drive" | tr '[:upper:]' '[:lower:]')%3A${_rest}"
fi
cd "$REPO_ROOT" || exit 2

YO_SELF_BIN="${YO_SELF_BIN:-/tmp/yo-self-bin}"
export YO_MAIN_STACK_MB="${YO_MAIN_STACK_MB:-4096}"

CASES_DIR="tests/cli-cases"
FILTER=""
VERBOSE=0
NETWORK=0
KEEP=0
RECORD=0
declare -a WANTED=()
SHARD=""

usage() { sed -n '2,121p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cases-dir) CASES_DIR="$2"; shift 2 ;;
    --filter)    FILTER="$2"; shift 2 ;;
    --shard)     SHARD="$2"; shift 2 ;;
    --network)   NETWORK=1; shift ;;
    --keep)      KEEP=1; shift ;;
    --golden)    shift ;;   # no-op: golden scoring is the only mode
    --record)    RECORD=1; shift ;;
    -v|--verbose) VERBOSE=1; shift ;;
    -h|--help)   usage 0 ;;
    -*)          echo "unknown flag: $1" >&2; usage 2 ;;
    *)           WANTED+=("$1"); shift ;;
  esac
done

[[ -d "$CASES_DIR" ]] || { echo "error: cases dir not found: $CASES_DIR" >&2; exit 2; }
[[ -x "$YO_SELF_BIN" ]] || echo "warning: YO_SELF_BIN not found/executable: $YO_SELF_BIN (every case will GOLDEN-DIFF)" >&2

# The version the binary reports (`yo --version` = `yo X.Y.Z`, or a
# `git describe` form for a tree build). Output that cites the toolchain (the
# context pack's `yo X.Y.Z — pack-version: N` header) normalizes it to
# `yo <VERSION>`, so no golden pins a release number and every bump would
# otherwise re-record it. Dots are escaped for the ERE below.
YO_SELF_VERSION="$("$YO_SELF_BIN" --version 2>/dev/null | sed -n 's/^yo //p' | head -1)"
YO_SELF_VERSION_RE="${YO_SELF_VERSION//./\\.}"

# Portable timeout (macOS ships none by default).
if command -v timeout >/dev/null 2>&1; then TIMEOUT_BIN=(timeout)
elif command -v gtimeout >/dev/null 2>&1; then TIMEOUT_BIN=(gtimeout)
else TIMEOUT_BIN=(); fi
run_with_timeout() {
  local secs="$1"; shift
  if [[ ${#TIMEOUT_BIN[@]} -gt 0 ]]; then "${TIMEOUT_BIN[@]}" "$secs" "$@"; else "$@"; fi
}

# Every sed in the captured-stream path must run in BINARY mode. Cygwin/MSYS
# sed opens its input in text mode and silently strips the \r out of every
# CRLF pair, which deletes the CRs of the LSP base protocol's `Content-Length:
# N\r\n\r\n` headers — every lsp-* golden (recorded on POSIX, where sed is
# byte-exact) then GOLDEN-DIFFs on a Windows host on framing bytes alone
# (found 2026-10-06 scoring lsp-member-definition after the develop merge:
# `tr -d '\r'` on the golden made it byte-identical to the normalized run).
# GNU sed's --binary flag opens files in binary mode; it exists only on builds
# with a text/binary distinction (Cygwin, MSYS), so probe it and fall back to
# plain sed — which is already byte-exact on POSIX — everywhere else.
if printf 'x\r\n' | sed --binary -e p 2>/dev/null | od -An -c | grep -q '\\r'; then
  SED=(sed --binary)
else
  SED=(sed)
fi

# Artifacts that are legitimately allowed to differ byte-for-byte between runs
# (emitted C, object files, linked binaries) or that are pure noise. A case may
# add more via its own `ignore` file. Kept deliberately short: a too-broad
# default here is how a tree comparison goes quietly hollow.
DEFAULT_IGNORES=(
  './yo-out/*' '*/yo-out/*'
  '*.o' '*.a' '*.dylib' '*.so' '*.out' '*.bin'
  '*.yo.c' '*.bin.c'
  '*.pdb'
  './.DS_Store' '*/.DS_Store'
  # The shared build cache of the sandbox HOME: its names are hashes of this
  # machine's compiler and C toolchain. The cases about it read what `yo` says.
  './.cache/yo/objects/*' './.cache/yo/pruned'
)

strip_ansi() { "${SED[@]}" $'s/\x1b\\[[0-9;]*m//g'; }

# Rewrite everything environment-specific out of a captured stream so a run is
# comparable to a golden recorded on another machine: sandbox roots, the repo
# root, wall-clock durations and byte counts. Order matters — the sandbox paths
# are longest and must go first.
#
# <PRELUDE_EXPRS> is not environment-specific, it is TREE-specific: `check` prints
# the prelude's own top-level expression count, so every PR that adds or removes a
# top-level expr in std/prelude.yo turned two unrelated cases (check-watch-once,
# check-forward-ref-async-body) red and demanded a re-record that carried no
# information. The count is incidental to what those cases test. Only the line
# DIRECTLY AFTER the prelude's own `parsing` line is rewritten, so a fixture's
# `parsed N top-level exprs` — which is exactly what those cases DO test — is
# still compared exactly.
# <CONTEXT_KEY> is RELEASE-specific the same way <VERSION> is: `yo context`'s
# index key hashes the toolchain version (a new compiler must rebuild the
# index — context_tree_key in src/doc/context-index.yo), so the progress line
# `Building the context index for ... (key <12 hex>)...` changed in all twelve
# context cases on the v0.2.40 bump. Only that `(key <hex>)` form is rewritten.
# $1 = project dir, $2 = home dir
normalize_stream() {
  local proj="$1" home="$2"
  # On Windows the sandboxed child is a native exe that spells the sandbox
  # paths the Windows way (C:/Users/.../Temp/tmp.X/...) while $proj/$home
  # carry the MSYS spelling (/tmp/tmp.X/...). A substitution anchored on the
  # MSYS spelling then never matches the child's output, so any
  # stdout_keep_match over <PROJ>/<HOME> scores the case as a vacuous
  # NO-GOLDEN instead of the assertion it is (init-existing,
  # install-offline-empty-cache; found 2026-10-04 re-recording the init-*
  # goldens). cygpath -m gives the forward-slash Windows spelling the Yo
  # toolchain prints; there is no cygpath elsewhere, where both spellings
  # coincide anyway.
  #
  # The `.exe` strip one stage down is the same Windows-only convergence:
  # `yo build` names its artifact `yo-out/<target>/bin/app.exe` there and
  # `bin/app` on POSIX, so the suffix is dropped from yo-out/ paths at a
  # word boundary and goldens stay platform-neutral (a no-op on POSIX).
  local proj_m="" home_m=""
  if command -v cygpath >/dev/null 2>&1; then
    proj_m="$(cygpath -m "$proj")"
    home_m="$(cygpath -m "$home")"
  fi
  # FIRST, before any line-anchored rewrite below: in binary mode a Windows
  # child's lines still end in \r, which defeats every `$` anchor (the
  # <PRELUDE_EXPRS> rewrite missed and `parsed 1278` leaked into the stream).
  converge_crlf_line_noise \
    | strip_ansi \
    | "${SED[@]}" -e "s|$proj|<PROJ>|g" \
          -e "s|$home|<HOME>|g" \
          -e "s|$REPO_ROOT|<REPO>|g" \
    | if [[ -n "$REPO_ROOT_URI_UPPER" ]]; then "${SED[@]}" -e "s|$REPO_ROOT_URI_UPPER|<REPO>|g" -e "s|$REPO_ROOT_URI_LOWER|<REPO>|g"; else cat; fi \
    | if [[ -n "$proj_m" ]]; then "${SED[@]}" -e "s|$proj_m|<PROJ>|g" -e "s|$home_m|<HOME>|g"; else cat; fi \
    | "${SED[@]}" -E -e 's/[0-9]+(\.[0-9]+)?[[:space:]]*(ms|seconds|s([^A-Za-z0-9_]|$))/<TIME>\3/g' \
             -e 's/(^|[^A-Za-z0-9_])[0-9a-f]{40}([^A-Za-z0-9_]|$)/\1<SHA1>\2/g' \
             -e 's/(^|[^A-Za-z0-9_])[0-9a-f]{64}([^A-Za-z0-9_]|$)/\1<SHA256>\2/g' \
             -e 's/\(key [0-9a-f]{12}\)/(key <CONTEXT_KEY>)/g' \
             -e 's/(^|[^A-Za-z0-9_])(aarch64|arm64|x86_64|i686)-(apple-|unknown-|pc-)?(macos|darwin|linux-gnu|linux-musl|windows-msvc|windows-gnullvm|windows-gnu|windows)([^A-Za-z0-9_]|$)/\1<TARGET>\5/g' \
             -e 's#(yo-out/[^[:space:]]*)\.exe([[:space:]]|$)#\1\2#g' \
    | "${SED[@]}" -E -e '\|^check: parsing .*std/prelude\.yo$|{n; s/^check: parsed [0-9]+ top-level exprs$/check: parsed <PRELUDE_EXPRS> top-level exprs/;}' \
    | if [[ -n "$YO_SELF_VERSION_RE" ]]; then "${SED[@]}" -E -e "s/(^|[^A-Za-z0-9_])yo ${YO_SELF_VERSION_RE}([^A-Za-z0-9_.-]|\$)/\1yo <VERSION>\2/g"; else cat; fi \
    | refit_lsp_frames
}

# LSP base-protocol frames (`Content-Length: N\r\n\r\n<body>`) declare the BYTE
# length of a body that the substitutions above may have shortened or
# lengthened (a `file://<REPO>/std/...` definition target stands in for a
# path whose length differs per machine), which made the header — not the
# body — host-dependent (PR #491's Linux gate). Recompute every header from
# its normalized body, so a golden still pins that the server frames each
# reply with the exact byte count of what it sent. Streams without frames
# pass through untouched.
refit_lsp_frames() {
  # A body ends at the next header, at the harness's own `rc=N` trailer, or
  # at the end of the stream.
  perl -0777 -Mbytes -pe 's/Content-Length: \d+(\r?\n\r?\n)(.*?)(?=Content-Length: |rc=\d+\n\z|\z)/"Content-Length: " . length($2) . $1 . $2/gse'
}

# The only CARRIAGE RETURNS a golden may carry are the LSP headers' own
# CRLFCRLF terminators — protocol CONTENT, not line endings. Everything else
# in a POSIX-recorded golden ends in bare LF, while a Windows child's
# C-runtime text mode ends its ordinary lines in CRLF (the `yo: error:`
# trailer of lsp-exit-without-shutdown, measured: `...lists them)\r\n` from
# both the v0.2.52 seed and a tree build, vs the golden's bare `\n`), which
# both diffs the trailer line and inflates the last LSP frame's refitted
# Content-Length by one. Converge the host noise: park ONLY the headers — a
# CRLFCRLF that follows `Content-Length: <digits>`, since an ordinary blank
# line between two CRLF lines is the same four bytes with no marker to tell
# it apart (explain-list's paragraph break) — behind a sentinel, drop every
# remaining CR that immediately precedes an LF (never a CR that stands alone
# — progress bars keep their \r), put the headers back. A no-op on POSIX,
# where streams carry no stray CRLF.
converge_crlf_line_noise() {
  perl -0777 -Mbytes -pe '
    s/(Content-Length: \d+)\r\n\r\n/$1\x01\x02\x03/g;
    s/\r\n/\n/g;
    s/\x01\x02\x03/\r\n\r\n/g;
  '
}

# framing=strict (plans/archive/LSP_AUDIT_2026-09-29.md §6.3): validate the RAW
# stream's LSP framing BEFORE any normalization. The refit above recomputes
# every Content-Length from its (substituted) body and tolerates loose
# \r?\n\r?\n terminators by design — the body is the review surface — which
# means it cannot catch a server that frames sloppily (the Windows
# text-mode CRLF-doubling class, issues/fixed/
# lsp-windows-text-mode-framing-breaks-every-client.md). This can: every
# header block must be exactly one `Content-Length: <digits>` line
# terminated by exactly CRLF CRLF, the declared length must be exactly the
# bytes that follow, and the stream must end clean (only the harness's own
# `rc=N` trailer may trail).
check_strict_lsp_framing() {
  perl -e '
    my $file = $ARGV[0];
    open(my $h, "<", $file) or die "open $file: $!\n";
    binmode($h);
    my $s = do { local $/; <$h> };
    # The harness echoes the command line ("$ yo lsp") into the stream
    # before the child output begins; it is not part of the LSP stream.
    $s =~ s/\A\$ [^\n]*\n//;
    my $off = 0;
    my $frames = 0;
    while ($off < length($s)) {
      my $rest = substr($s, $off);
      last if $rest =~ /\Arc=\d+\n?\z/;
      my $term = index($s, "\r\n\r\n", $off);
      die "framing=strict: no exact \\r\\n\\r\\n terminator after byte $off\n" if $term < 0;
      my $head = substr($s, $off, $term - $off);
      die "framing=strict: header block at byte $off is not exactly one Content-Length line (hex head: " . unpack("H*", substr($head, 0, 40)) . ")\n"
        unless $head =~ /\AContent-Length: (\d+)\z/;
      my $len = $1;
      my $remaining = length($s) - ($term + 4);
      die "framing=strict: byte $off declares Content-Length $len but only $remaining bytes remain\n" if $len > $remaining;
      $off = ($term + 4) + $len;
      $frames++;
    }
    print STDERR "framing=strict: $frames frames strictly framed\n";
  ' "$1"
}

# Emit "<relpath>\t<sha>" for every regular file under $1, skipping ignored
# paths. Symlinks are recorded by their target rather than followed.
# $1 = root, $2 = newline-separated extra ignore globs
snapshot_tree() {
  local root="$1" extra="$2"
  [[ -d "$root" ]] || return 0
  local -a globs=("${DEFAULT_IGNORES[@]}")
  while IFS= read -r g; do
    [[ -z "$g" || "$g" == \#* ]] && continue
    globs+=("$g")
  done <<< "$extra"

  ( cd "$root" || return 0
    find . \( -type f -o -type l \) 2>/dev/null | LC_ALL=C sort | while IFS= read -r p; do
      local skip=0 g
      for g in "${globs[@]}"; do
        # shellcheck disable=SC2053
        [[ "$p" == $g ]] && { skip=1; break; }
      done
      [[ $skip -eq 1 ]] && continue
      if [[ -L "$p" ]]; then
        printf '%s\tsymlink:%s\n' "$p" "$(readlink "$p")"
      else
        printf '%s\t%s\n' "$p" "$(shasum -a 256 "$p" 2>/dev/null | cut -d' ' -f1)"
      fi
    done
  )
}

# Show WHY the tree differs from its golden: which paths are one-sided, and
# which differ in content. The golden side has no live root, so content
# mismatches are reported by path only (the recorded hash is all we kept).
# $1 = golden manifest, $2 = this run's manifest.
explain_golden_tree_diff() {
  local m_gold="$1" m_self="$2"
  [[ -f "$m_gold" ]] || { echo "    (no recorded golden manifest)"; return; }
  diff <(cut -f1 "$m_gold") <(cut -f1 "$m_self") | sed -n 's/^< /    only-in-golden: /p;s/^> /    only-in-self:   /p'
  local p sha_gold sha_self
  while IFS=$'\t' read -r p sha_gold; do
    sha_self="$(grep -F -m1 "$(printf '%s\t' "$p")" "$m_self" | cut -f2)"
    [[ -z "$sha_self" || "$sha_gold" == "$sha_self" ]] && continue
    echo "    content-differs (vs recorded golden hash): $p"
  done < "$m_gold"
}

# Apply the case's stdout filters to $1 in place: stdout_keep keeps matching
# LINES, stdout_keep_match keeps only the matched SUBSTRINGS (grep -oE), and
# stdout_sort sorts what is left.
apply_stdout_filters() {
  local f="$1"
  # `-e` is required, not stylistic: a pattern that begins with a dash — which
  # any case asserting a CLI FLAG in a diagnostic must use, e.g.
  # `--deny does not know the outcome` — is otherwise parsed by grep as an
  # option, the match silently yields nothing, and the case scores
  # "matched nothing — vacuous" instead of failing for the real reason.
  if [[ -n "$stdout_keep" ]]; then
    grep -E -e "$stdout_keep" "$f" > "$f.kept" || true
    mv "$f.kept" "$f"
  fi
  if [[ -n "$stdout_keep_match" ]]; then
    grep -oE -e "$stdout_keep_match" "$f" > "$f.kept" || true
    mv "$f.kept" "$f"
  fi
  if [[ "$stdout_sort" == 1 ]]; then
    LC_ALL=C sort "$f" > "$f.kept"
    mv "$f.kept" "$f"
  fi
}

# Read `KEY=VALUE` from a case's opts file. $1 = case dir, $2 = key, $3 = default
opt() {
  local f="$1/opts" k="$2" d="$3" v
  [[ -f "$f" ]] || { printf '%s' "$d"; return; }
  v="$(grep -E "^${k}=" "$f" | tail -1 | cut -d= -f2-)"
  printf '%s' "${v:-$d}"
}

# ── collect cases ───────────────────────────────────────────────────────────
declare -a CASES=()
if [[ ${#WANTED[@]} -gt 0 ]]; then
  for w in "${WANTED[@]}"; do
    if [[ -d "$w" ]]; then CASES+=("$w")
    elif [[ -d "$CASES_DIR/$w" ]]; then CASES+=("$CASES_DIR/$w")
    else echo "error: no such case: $w" >&2; exit 2; fi
  done
else
  while IFS= read -r d; do
    CASES+=("$d")
  done < <(find "$CASES_DIR" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort)
fi
# Every directory here is a case, and `cmd` is what runs it. A directory
# without one used to be skipped silently, so a case whose `cmd` was never
# committed (goldens only) was never scored and still read as a green run.
for d in "${CASES[@]}"; do
  [[ -f "$d/cmd" ]] || { echo "error: case $(basename "$d") has no cmd file (every directory under $CASES_DIR is a case)" >&2; exit 2; }
done
[[ ${#CASES[@]} -eq 0 ]] && { echo "error: no cases found under $CASES_DIR" >&2; exit 2; }
if [[ -n "$SHARD" ]]; then
  if ! [[ "$SHARD" =~ ^([0-9]+)/([0-9]+)$ ]] || (( BASH_REMATCH[2] < 1 || BASH_REMATCH[1] >= BASH_REMATCH[2] )); then
    echo "error: --shard expects I/N with I < N, got '$SHARD'" >&2; exit 2
  fi
  shard_i=${BASH_REMATCH[1]} shard_n=${BASH_REMATCH[2]}
  declare -a SHARDED=()
  for k in "${!CASES[@]}"; do
    (( k % shard_n == shard_i )) && SHARDED+=("${CASES[$k]}")
  done
  echo "shard $SHARD: ${#SHARDED[@]} of ${#CASES[@]} cases"
  CASES=("${SHARDED[@]}")
  [[ ${#CASES[@]} -eq 0 ]] && { echo "error: shard $SHARD selects no case" >&2; exit 2; }
fi

# A case has a HOME of its own and no network, and on Linux and Windows `yo` compiles with its own C toolchain: found, or
# fetched, once for all cases, here.
TOOLCHAIN=
if [[ "$(uname)" == Linux || "$(uname)" == MINGW* || "$(uname)" == MSYS* ]]; then
  TOOLCHAIN=${YO_TOOLCHAIN_DIR:-$("$YO_SELF_BIN" toolchain path 2>/dev/null)}
  if [[ -z "$TOOLCHAIN" ]]; then
    "$YO_SELF_BIN" toolchain install >&2 || exit 2
    TOOLCHAIN=$("$YO_SELF_BIN" toolchain path)
  fi
  TOOLCHAIN=${TOOLCHAIN%$'\r'}
fi

# ── run the case ────────────────────────────────────────────────────────────
# Runs every line of the case's `cmd` in a fresh sandbox.
# Stops at the first non-zero rc (later commands would score noise).
# $1 = case dir, $2 = sandbox root, $3 = timeout
# Reads the case's `env=K=V` opts from the global CASE_ENV_RAW (one K=V per
# line; `<PROJ>`/`<HOME>` expand to this run's sandbox paths).
# Writes $2/stdout.raw and echoes the final rc.
run_case() {
  local cdir="$1" sand="$2" tmo="$3"
  local proj="$sand/proj" home="$sand/home"
  mkdir -p "$proj" "$home"
  [[ -d "$cdir/fixture" ]] && cp -R "$cdir/fixture/." "$proj/"
  # Strip the `.fixture` suffix (see the case-layout doc): lets a case ship a
  # deliberately-misformatted `.yo` without tripping the repo fmt gate.
  find "$proj" -name '*.fixture' -type f 2>/dev/null | while IFS= read -r fx; do
    mv "$fx" "${fx%.fixture}"
  done

  [[ "$(opt "$cdir" backend "")" == c ]] && export YO_BACKEND=c

  # Windows keeps a cache in %LOCALAPPDATA%, which HOME does not move: the case would share the user's own, and one that
  # collects it would delete from it (issues/fixed/2027-01-01-on-windows-the-cli-cases-use-the-cache-of-the-user.md).
  if [[ "$(uname)" == MINGW* || "$(uname)" == MSYS* ]]; then export XDG_CACHE_HOME="$home/.cache"; fi

  local -a envkv=() kv
  # A case is hermetic unless it declares network=1: YO_OFFLINE=1 lets no
  # command fetch. A case that fetches a local git dependency declares
  # offline=0 and runs without it.
  if [[ "$(opt "$cdir" network 0)" != "1" ]] && [[ "$(opt "$cdir" offline 1)" != "0" ]]; then
    envkv+=("YO_OFFLINE=1")
  fi
  if [[ -n "$TOOLCHAIN" ]]; then envkv+=("YO_TOOLCHAIN_DIR=$TOOLCHAIN"); fi
  while IFS= read -r kv; do
    [[ -z "$kv" ]] && continue
    kv="${kv//<PROJ>/$proj}"
    kv="${kv//<HOME>/$home}"
    envkv+=("$kv")
  done <<< "${CASE_ENV_RAW:-}"

  local rc=0 line cwd
  cwd="$proj/$(opt "$cdir" cwd "")"
  cwd="${cwd%/}"
  # A case may provide a `stdin` file (raw bytes, e.g. framed LSP messages
  # for `yo lsp`); commands read /dev/null otherwise so an accidentally
  # interactive subcommand can never hang the harness. Resolve it to an
  # ABSOLUTE path HERE: the redirect below is evaluated after `cd "$proj"`,
  # where a relative $cdir no longer exists — the original inline
  # `[[ -f "$cdir/stdin" ]]` check silently fell back to /dev/null on every
  # run, which made the lsp-handshake case vacuous (empty golden, rc=0).
  local stdin_file=/dev/null
  [[ -f "$cdir/stdin" ]] && stdin_file="$(cd "$cdir" && pwd)/stdin"
  : > "$sand/stdout.raw"
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    if [[ "$line" == \!* ]]; then
      local shcmd="${line#\!}"
      {
        echo "\$ !${shcmd}"
        ( cd "$proj" && HOME="$home" REPO_ROOT="$REPO_ROOT" env ${TOOLCHAIN:+"YO_TOOLCHAIN_DIR=$TOOLCHAIN"} bash -c "$shcmd" 2>&1 < /dev/null )
        rc=$?
        echo "rc=$rc"
      } >> "$sand/stdout.raw"
      [[ $rc -ne 0 ]] && break
      continue
    fi
    local -a argv=()
    eval "argv=($line)"
    {
      echo "\$ yo ${argv[*]}"
      ( cd "$cwd" && HOME="$home" YO_ORIGINAL_CWD="$cwd" YO_STD="$REPO_ROOT/std" \
          run_with_timeout "$tmo" env ${envkv[@]+"${envkv[@]}"} "$YO_SELF_BIN" "${argv[@]}" 2>&1 \
          < "$stdin_file" )
      rc=$?
      echo "rc=$rc"
    } >> "$sand/stdout.raw"
    [[ $rc -ne 0 ]] && break
  done < "$cdir/cmd"
  echo "$rc"
}

# ── main loop ───────────────────────────────────────────────────────────────
declare -A COUNT=( [PASS]=0 [SKIP]=0 [GOLDEN-DIFF]=0 [NO-GOLDEN]=0 [RECORDED]=0 [FRAMING]=0 )
declare -a REPORT=()
total=0

for cdir in "${CASES[@]}"; do
  name="$(basename "$cdir")"
  [[ -n "$FILTER" && "$name" != *"$FILTER"* ]] && continue
  total=$((total + 1))

  if [[ "$(opt "$cdir" network 0)" == "1" && $NETWORK -eq 0 ]]; then
    COUNT[SKIP]=$(( COUNT[SKIP] + 1 ))
    REPORT+=("SKIP|$name|network=1, pass --network to run")
    continue
  fi

  tmo="$(opt "$cdir" timeout 300)"
  stdout_mode="$(opt "$cdir" stdout strict)"
  stdout_keep="$(opt "$cdir" stdout_keep '')"
  stdout_keep_match="$(opt "$cdir" stdout_keep_match '')"
  stdout_sort="$(opt "$cdir" stdout_sort '')"
  extra_ignores=""
  [[ -f "$cdir/ignore" ]] && extra_ignores="$(cat "$cdir/ignore")"
  CASE_ENV_RAW=""
  [[ -f "$cdir/opts" ]] && CASE_ENV_RAW="$(grep -E '^env=' "$cdir/opts" | cut -d= -f2- || true)"

  # `pwd -P` resolves /var -> /private/var on macOS. Without it the sandbox path
  # a child sees via its own cwd differs from the one we hand it in
  # YO_ORIGINAL_CWD, and every path the tool prints relative to its cwd picks up
  # a spurious `../../..` prefix that looks like a real divergence.
  work="$(cd "$(mktemp -d)" && pwd -P)"

  run_rc="$(run_case "$cdir" "$work/run" "$tmo")"
  # framing=strict gate on the RAW stream (see check_strict_lsp_framing) —
  # a sloppily framed stream must fail even when the normalized golden
  # comparison would pass.
  if [[ "$(opt "$cdir" framing refit)" == "strict" && -f "$work/run/stdout.raw" ]]; then
    if ! check_strict_lsp_framing "$work/run/stdout.raw"; then
      COUNT[FRAMING]=$(( COUNT[FRAMING] + 1 ))
      REPORT+=("FRAMING|$name|strict LSP framing check failed on the raw stream")
      echo "── FRAMING  $name  (strict LSP framing check failed on the raw stream)" >&2
      if [[ $KEEP -eq 1 ]]; then echo "  kept sandbox: $work" >&2; else chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"; fi
      continue
    fi
  fi
  # A module's internal name (`root:/x.yo`, `store:/<hash>/x.yo`, `std:/x.yo`) is
  # for ids, table keys and the C, where a `#line` may hold it: a person reads a
  # path (`module_text`, `source_display_path`). Looked for in the RAW output, so
  # that no `stdout_keep` hides it. A case that records is held to it too.
  named="$(grep -av '^#line ' "$work/run/stdout.raw" | grep -aE '(^|[^[:alnum:]_])(root|store|std):/[^/[:space:]]*[^[:space:]]*\.yo' | head -5 | cut -c1-240)"
  if [[ -n "$named" ]]; then
    COUNT[GOLDEN-DIFF]=$(( COUNT[GOLDEN-DIFF] + 1 ))
    REPORT+=("GOLDEN-DIFF|$name|a module's internal name in the output")
    { echo "── GOLDEN-DIFF  $name  (a module's internal name in the output)"; printf '%s\n' "$named" | sed 's/^/      /'; } >&2
    if [[ $KEEP -eq 1 ]]; then echo "  kept sandbox: $work" >&2; else chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"; fi
    continue
  fi
  normalize_stream "$work/run/proj" "$work/run/home" < "$work/run/stdout.raw" > "$work/run.out"
  if [[ "${YO_BACKEND:-}" != c && "$(opt "$cdir" backend "")" != c ]]; then
    extra_ignores+=$'\n*_ir.ll\n*_ir[0-9][0-9][0-9].ll\n*_chunk[0-9][0-9][0-9].c\n*_chunk_headers.c'
    said='^\[emit\] llvm: printed [0-9]+ of '
    grep -q '^chunks: ' "$cdir/expected_stdout" 2>/dev/null || said+='|^chunks: [0-9]+ unit'
    grep -vE "$said" "$work/run.out" > "$work/run.kept" || true
    mv "$work/run.kept" "$work/run.out"
  fi
  apply_stdout_filters "$work/run.out"
  snapshot_tree "$work/run/proj" "$extra_ignores" > "$work/run.proj.manifest"
  snapshot_tree "$work/run/home" "$extra_ignores" > "$work/run.home.manifest"

  # A keep-match pattern that matched NOTHING is a vacuous assertion (typo'd
  # pattern, changed diagnostic) — never record it and never pass it.
  if [[ -n "$stdout_keep_match" && ! -s "$work/run.out" ]]; then
    COUNT[NO-GOLDEN]=$(( COUNT[NO-GOLDEN] + 1 ))
    REPORT+=("NO-GOLDEN|$name|stdout_keep_match matched nothing — vacuous")
    { echo "── NO-GOLDEN  $name  (stdout_keep_match matched nothing — vacuous)"; tail -20 "$work/run/stdout.raw" | cut -c1-240 | sed 's/^/      /'; } >&2
    if [[ $KEEP -eq 1 ]]; then echo "  kept sandbox: $work" >&2; else chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"; fi
    continue
  fi

  if [[ $RECORD -eq 1 ]]; then
    printf '%s\n' "$run_rc" > "$cdir/expected_rc"
    if [[ "$stdout_mode" != "ignore" ]]; then
      cp "$work/run.out" "$cdir/expected_stdout"
    else
      rm -f "$cdir/expected_stdout"
    fi
    cp "$work/run.proj.manifest" "$cdir/expected_tree"
    cp "$work/run.home.manifest" "$cdir/expected_home_tree"
    COUNT[RECORDED]=$(( COUNT[RECORDED] + 1 ))
    REPORT+=("RECORDED|$name|rc=$run_rc")
    echo "── RECORDED  $name  (rc=$run_rc)" >&2
  elif [[ ! -f "$cdir/expected_rc" ]]; then
    COUNT[NO-GOLDEN]=$(( COUNT[NO-GOLDEN] + 1 ))
    REPORT+=("NO-GOLDEN|$name|no expected_rc — record with --record")
    echo "── NO-GOLDEN  $name  (no expected_rc — record with --record)" >&2
  else
    exp_rc="$(cat "$cdir/expected_rc")"
    reasons=""
    [[ "$exp_rc" != "$run_rc" ]] && reasons="$reasons rc(golden=$exp_rc,run=$run_rc)"
    if [[ "$stdout_mode" != "ignore" ]]; then
      if [[ ! -f "$cdir/expected_stdout" ]] || ! cmp -s "$cdir/expected_stdout" "$work/run.out"; then
        reasons="$reasons stdout"
      fi
    fi
    if [[ ! -f "$cdir/expected_tree" ]] || ! cmp -s "$cdir/expected_tree" "$work/run.proj.manifest"; then
      reasons="$reasons tree"
    fi
    if [[ ! -f "$cdir/expected_home_tree" ]] || ! cmp -s "$cdir/expected_home_tree" "$work/run.home.manifest"; then
      reasons="$reasons home"
    fi

    if [[ -z "$reasons" ]]; then
      verdict=PASS; detail="rc=$run_rc (golden)"
    else
      verdict=GOLDEN-DIFF; detail="rc=$run_rc;$reasons"
    fi
    COUNT[$verdict]=$(( COUNT[$verdict] + 1 ))
    REPORT+=("$verdict|$name|$detail")

    if [[ "$verdict" != "PASS" || $VERBOSE -eq 1 ]]; then
      {
        echo "── $verdict  $name  ($detail)"
        if [[ "$reasons" == *stdout* ]]; then
          echo "    stdout diff (golden < / run >):"
          diff "$cdir/expected_stdout" "$work/run.out" 2>/dev/null | head -40 | sed 's/^/      /'
        fi
        if [[ "$reasons" == *tree* ]]; then
          echo "    project tree:"
          explain_golden_tree_diff "$cdir/expected_tree" "$work/run.proj.manifest"
        fi
        if [[ "$reasons" == *home* ]]; then
          echo "    HOME tree:"
          explain_golden_tree_diff "$cdir/expected_home_tree" "$work/run.home.manifest"
        fi
      } >&2
    fi
  fi

  if [[ $KEEP -eq 1 ]]; then
    echo "  kept sandbox: $work" >&2
  else
    # Store trees land read-only; restore write permission so rm can unlink.
    chmod -R u+w "$work" 2>/dev/null
    rm -rf "$work"
  fi
done

# ── scorecard ───────────────────────────────────────────────────────────────
echo
echo "CLI golden scorecard"
echo "──────────────────────────────────────────────"
for r in "${REPORT[@]}"; do
  IFS='|' read -r verdict name detail <<< "$r"
  if [[ "$verdict" != "PASS" || $VERBOSE -eq 1 ]]; then
    printf '  %-10s %s  (%s)\n' "$verdict" "$name" "$detail"
  fi
done
echo "──────────────────────────────────────────────"
if [[ $RECORD -eq 1 ]]; then
  printf 'RECORDED %d  SKIP %d  (total %d)\n' "${COUNT[RECORDED]}" "${COUNT[SKIP]}" "$total"
else
  # Keep this line's shape: gates_fast.sh GATE 7 greps it for `GOLDEN-DIFF 0`
  # and `NO-GOLDEN 0` as defence-in-depth behind the exit code.
  printf 'PASS %d  GOLDEN-DIFF %d  NO-GOLDEN %d  FRAMING %d  SKIP %d  (total %d)\n' \
    "${COUNT[PASS]}" "${COUNT[GOLDEN-DIFF]}" "${COUNT[NO-GOLDEN]}" "${COUNT[FRAMING]}" "${COUNT[SKIP]}" "$total"
fi

# NO-GOLDEN counts as a failure: an unscored case is indistinguishable from a
# passing one, so a missing golden must never be a silent skip.
FAILED=$(( COUNT[GOLDEN-DIFF] + COUNT[NO-GOLDEN] + COUNT[FRAMING] ))
[[ $FAILED -gt 0 ]] && exit 1
exit 0
