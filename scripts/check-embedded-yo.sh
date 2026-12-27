#!/usr/bin/env bash
# Compile-and-run every Yo program EMBEDDED in a shell script, PowerShell
# script or workflow file in this repository.
#
# Why this exists
# ---------------
# `yo check ./std`, `yo check ./src` and the language suite cover the three
# directories that hold `.yo` files. They do not cover Yo source that lives
# INSIDE another file — and nine such programs gate the release, the install
# experience and CI:
#
#   * the hello world `scripts/install.sh` / `scripts/install.ps1` compile with
#     the release they just downloaded (their verification step);
#   * the hello world `.github/workflows/install-scripts.yml` compiles after a
#     real install, on POSIX and on Windows, and on Windows an async program
#     (a spawn and two awaits) is built and run by `yo build run`;
#   * the hello world `.github/workflows/release.yml` compiles against each
#     freshly built bundle (three sites: bundle smoke, musl container smoke,
#     portable-C smoke);
#   * the recursion probe `scripts/bootstrap/probe-stack-sizing.sh` compiles in
#     the static musl bundle job (N1e-1's E0926 broke it on develop, 2026-11-04).
#
# A language change that removes a form one of those uses lands green on every
# required check. `install-scripts.yml` is paths-filtered to the two installer
# files plus itself, and `release.yml` only runs at release time — so the
# breakage surfaces to a USER, at install time, with a diagnostic that reads
# like a broken release. That is exactly what happened when the `open(...)`
# builtin was removed: see
# issues/fixed/installer-verification-snippet-is-outside-every-per-pr-gate.md.
#
# Every snippet is EXTRACTED from its host file, never copied here. A copy
# drifts, and drift is the failure being prevented. Extraction that yields
# nothing is itself a failure, so moving a here-doc marker cannot silently turn
# this check vacuous.
#
# Usage:
#   scripts/check-embedded-yo.sh <path-to-yo> [workdir]
#
# Run from the repository root. Exits nonzero if any snippet fails to extract,
# fails to compile, or prints something other than what its host file asserts.

set -uo pipefail

YO=${1:?usage: check-embedded-yo.sh <path-to-yo> [workdir]}
WORK=${2:-$(mktemp -d)}
mkdir -p "$WORK"

# The snippets are compiled from a scratch directory, and <path-to-yo> is
# routinely a stage-1 staged OUTSIDE this checkout (CI's /tmp/yo-stage1), where
# the exe-relative walk-up finds no std/. Pin std to the checkout being
# checked — these are the snippets THIS tree ships, so they must be checked
# against THIS tree's std.
if [ -z "${YO_STD:-}" ] && [ -d "$PWD/std" ]; then
  export YO_STD="$PWD/std"
fi

fails=0
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }

# Strip the common leading indentation of a here-doc that was embedded in a
# YAML block scalar (`run: |`), where the indent belongs to the YAML and not to
# the program.
dedent() {
  awk '
    NR == 1 { match($0, /^[ \t]*/); n = RLENGTH }
    { print substr($0, n + 1) }
  ' "$1"
}

# check <label> <expected-stdout> <source-file>
check() {
  label=$1 expect=$2 src=$3
  if [ ! -s "$src" ]; then
    fail "$label: extraction produced nothing — the surrounding markers moved; update this script"
    return
  fi
  if ! "$YO" compile "$src" -o "$src.bin" > "$src.log" 2>&1; then
    fail "$label: does not compile"
    sed 's/^/    /' "$src.log"
    return
  fi
  got=$("$src.bin" 2>&1)
  if [ "$got" != "$expect" ]; then
    fail "$label: printed '$got', host file asserts '$expect'"
    return
  fi
  echo "ok: $label"
}

#---------------------------------------------------------
# 1+2. scripts/install.sh and scripts/install.ps1
#
# Both installers verify by compiling AND running a hello world, and both
# assert the same line — so they must embed the same program.
#---------------------------------------------------------
awk '/cat > "\$YO_TEMP_DIR\/hello.yo" <<.YOEOF.$/{f=1;next} f&&/^YOEOF$/{exit} f' \
  scripts/install.sh > "$WORK/install_sh.yo"
awk '/^  \$hello = @.$/{f=1;next} f&&/^.@$/{exit} f' \
  scripts/install.ps1 > "$WORK/install_ps1.yo"

check "scripts/install.sh verify snippet"  "Yo is installed" "$WORK/install_sh.yo"
check "scripts/install.ps1 verify snippet" "Yo is installed" "$WORK/install_ps1.yo"
if [ -s "$WORK/install_sh.yo" ] && [ -s "$WORK/install_ps1.yo" ]; then
  if ! diff -u "$WORK/install_sh.yo" "$WORK/install_ps1.yo" > "$WORK/installers.diff" 2>&1; then
    fail "install.sh and install.ps1 verify DIFFERENT programs"
    sed 's/^/    /' "$WORK/installers.diff"
  fi
fi

#---------------------------------------------------------
# 3+4. .github/workflows/install-scripts.yml (POSIX + Windows legs)
#
# Indented inside a YAML block scalar, so dedent before compiling.
#---------------------------------------------------------
awk '/cat > hello.yo <<.EOF.$/{f=1;next} f&&/^ *EOF$/{exit} f' \
  .github/workflows/install-scripts.yml > "$WORK/iw_posix.raw"
# The Windows leg holds two here-strings: the hello world of "Verify —
# compile + run a program" and the async program of "yo init + yo build run".
# Every one is extracted, to iw_win_1.raw, iw_win_2.raw, …; fewer than two is a
# moved marker
# (issues/fixed/2026-12-10-the-windows-build-run-smoke-in-install-scripts-yml-is-outside-the-embedded-yo-gate.md).
rm -f "$WORK"/iw_win_*.raw
awk -v out="$WORK/iw_win_" '/^ *@.$/{f=1;n++;next} f&&/^ *.@ \| Set-Content/{f=0;next} f{print > (out n ".raw")}' \
  .github/workflows/install-scripts.yml
dedent "$WORK/iw_posix.raw" > "$WORK/iw_posix.yo"
check "install-scripts.yml POSIX smoke"   "installed ok" "$WORK/iw_posix.yo"
n_win=$(ls "$WORK"/iw_win_*.raw 2>/dev/null | wc -l)
if [ "$n_win" -lt 2 ]; then
  fail "install-scripts.yml Windows: $n_win here-string(s) extracted, expected 2 — the surrounding markers moved; update this script"
fi
for raw in "$WORK"/iw_win_*.raw; do
  [ -e "$raw" ] || continue
  k=$(basename "$raw" .raw); k=${k#iw_win_}
  dedent "$raw" > "$WORK/iw_win_$k.yo"
  check "install-scripts.yml Windows smoke $k" "installed ok" "$WORK/iw_win_$k.yo"
done

#---------------------------------------------------------
# 5. .github/workflows/release.yml — three `printf` one-liners
#
# Shape: printf '%s\n' 'line' 'line' 'line' > <path>/hello.yo
# Re-run the printf itself rather than re-parsing its quoting, then require all
# three sites to agree: they smoke the same bundle three different ways.
#---------------------------------------------------------
grep -n "printf '%s\\\\n' .* > .*hello\.yo" .github/workflows/release.yml \
  > "$WORK/release_sites.txt"
site_count=$(wc -l < "$WORK/release_sites.txt" | tr -d ' ')
if [ "$site_count" = "0" ]; then
  fail "release.yml: found no hello-world printf sites — the shape changed; update this script"
fi
n=0
while IFS= read -r line; do
  n=$((n + 1))
  lineno=${line%%:*}
  body=${line#*:}
  args=${body#*printf }
  args=${args%% > *}
  # `eval` of a printf whose arguments come from this repository's own
  # workflow file — the alternative is re-implementing shell quoting.
  eval "printf $args" > "$WORK/release_$n.yo" 2>"$WORK/release_$n.evalerr" || {
    fail "release.yml:$lineno: could not re-run its printf"
    sed 's/^/    /' "$WORK/release_$n.evalerr"
    continue
  }
  check "release.yml:$lineno bundle smoke" "hello from the yo seed" "$WORK/release_$n.yo"
  if [ "$n" -gt 1 ] && ! diff -q "$WORK/release_1.yo" "$WORK/release_$n.yo" > /dev/null 2>&1; then
    fail "release.yml:$lineno smokes a DIFFERENT program than the first site"
  fi
done < "$WORK/release_sites.txt"

#---------------------------------------------------------
# 6. scripts/bootstrap/probe-stack-sizing.sh (the musl bundle job's probe)
#
# The script itself runs the probe under 1 MB and 64 MB stacks; here it only
# has to compile and print its sum on the default stack.
#---------------------------------------------------------
awk "/cat > \"\\\$WORK\/probe.yo\" <<'YO'\$/{f=1;next} f&&/^YO\$/{exit} f" \
  scripts/bootstrap/probe-stack-sizing.sh > "$WORK/probe_stack.yo"
check "probe-stack-sizing.sh probe" "ok, sum = 125000750000" "$WORK/probe_stack.yo"

# Compiled, not run: CI runs these only where this box cannot (a Docker
# container as root; the site build; the I/O budget and bench jobs), and none
# is under the directories `yo check` and the suites cover. E-3b removed the
# `IoExn` forms all four used and develop went red on two jobs
# (issues/fixed/2026-12-05-yo-compiled-by-ci-outside-the-checked-directories-kept-the-removed-ioexn-forms.md).
compiles() {
  label=$1 src=$2
  if [ ! -s "$src" ]; then
    fail "$label: extraction produced nothing — the surrounding markers moved; update this script"
    return
  fi
  if ! "$YO" compile "$src" --skip-c-compiler -o "$WORK/compile-only" > "$WORK/compile-only.log" 2>&1; then
    fail "$label: does not compile"
    sed 's/^/    /' "$WORK/compile-only.log"
    return
  fi
  echo "ok: $label (compiles)"
}
awk "/cat > \/tmp\/probe.yo <<'EOF'\$/{f=1;next} f&&/^ *EOF\$/{exit} f" \
  .github/workflows/test.yml > "$WORK/docker_probe.raw"
dedent "$WORK/docker_probe.raw" > "$WORK/docker_probe.yo"
compiles "test.yml Docker default-seccomp probe" "$WORK/docker_probe.yo"
# The leak verdict's probe is a test and leaks on purpose, so it is run with the
# verdict off, where it must pass (`yo check` does not judge a test's body, and
# accepts the form that was red). E1001 refused its bare `__yo_malloc` and the weekly
# run was red before it judged a test
# (issues/fixed/2026-12-27-the-leak-verdict-probe-calls-the-allocator-outside-unsafe.md).
awk "/cat > \/tmp\/leak-probe.test.yo <<'EOF'\$/{f=1;next} f&&/^ *EOF\$/{exit} f" \
  .github/workflows/leak-verdict.yml > "$WORK/leak_probe.raw"
dedent "$WORK/leak_probe.raw" > "$WORK/leak_probe.test.yo"
if [ ! -s "$WORK/leak_probe.test.yo" ]; then
  fail "leak-verdict.yml probe: extraction produced nothing — the surrounding markers moved; update this script"
elif ! YO_TEST_LEAK_VERDICT=0 "$YO" test "$WORK/leak_probe.test.yo" --parallel 1 > "$WORK/leak_probe.log" 2>&1; then
  fail "leak-verdict.yml probe: does not pass with the leak verdict off"
  sed 's/^/    /' "$WORK/leak_probe.log"
else
  echo "ok: leak-verdict.yml probe (runs)"
fi
compile_only_files="scripts/build-site.yo scripts/bench/io-budget.yo scripts/bench/io-bench.yo scripts/bench/async-chain.yo scripts/bench/async-vs-libuv/std-vs-raw.yo scripts/bench/arena-tokenizer.yo"
for f in $compile_only_files; do
  compiles "$f" "$f"
done

echo "EMBEDDED_YO: sites=$((2 + 1 + n_win + site_count + 1 + 1 + 1 + $(echo $compile_only_files | wc -w))) failures=$fails"
[ "$fails" = "0" ] || exit 1
