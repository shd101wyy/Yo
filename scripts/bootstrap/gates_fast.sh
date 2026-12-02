#!/bin/bash
# gates_fast.sh — TIER 1 gates (~12 min): everything except stage2/stage3/fixpoint.
# Use on every change while batching; run scripts/bootstrap/fixpoint_only.sh for
# the stage-2/stage-3 byte-identity gate before pushing.
#   S1=<binary> P=<prefix> scripts/bootstrap/gates_fast.sh
#
# EXIT CODE: 0 only if every gate passed. Each failure is echoed with a `FAIL:`
# prefix and counted, so this is usable both interactively and as a CI step.
set -u
cd "$(dirname "$0")/../.." || exit 2
S1=${S1:-/tmp/s1}
P=${P:-fast}
# Mirror CI: every job that runs these gates sets YO_TEST_LEAK_VERDICT=0 (the
# staging ratchet of issues/fixed/self-hosted-emit-leaks-remaining-classes.md,
# kept for issues/2026-10-18-four-compile-test-cases-fail-the-local-leak-verdict-on-develop.md), so
# a local run without it failed six batteries on LeakSanitizer verdicts CI
# never sees. Export YO_TEST_LEAK_VERDICT=1 to see them.
export YO_TEST_LEAK_VERDICT=${YO_TEST_LEAK_VERDICT:-0}
# GATE 7 runs the CLI cases in sandboxes, and S1 may be staged outside this
# checkout (CI's /tmp/yo-stage1) — where the exe-relative walk-up finds
# neither std/ nor pack/. The harness passes YO_STD through.
fails=0
fail() {
  echo "FAIL: $*"
  fails=$((fails + 1))
}
# Dump the tail of a gate's log on failure. The per-gate logs live in /tmp and are
# NOT uploaded by CI, so without this a CI failure here is just `FAIL: battery
# imm_string rc=1` with no way to tell a clang error from a timeout from a failed
# assertion. Keep it bounded so the CI log stays readable.
dump_log() {
  local f=$1
  [ -f "$f" ] || { echo "  (no log at $f)"; return; }
  # Failure markers first, WITH context. The tail alone is not enough: a battery
  # file with one failing test among 116 prints its `✗` line hundreds of lines
  # before the summary, so `tail` showed only passing tests (this is exactly how
  # async_await's failing test stayed hidden). Keep both — the markers say WHICH
  # test failed, the tail says how the run ended.
  local markers
  markers=$(grep -nE '✗|error:|Error:|undefined reference|Memory leak|Assertion|SIGSEGV|SIGABRT|panic' "$f" | head -25)
  if [ -n "$markers" ]; then
    echo "  ---- failure markers in $f ----"
    echo "$markers" | sed 's/^/  /'
  fi
  echo "  ---- tail of $f ----"
  tail -40 "$f" | sed 's/^/  /'
  echo "  ---- end $f ----"
}

echo "=== T1 GATE -1: S1 parses this tree ==="
# A stale S1 fails EVERY gate below identically, which reads exactly like
# branch fallout. Measured 2026-10-12: a local battery staged S1 from the
# shared main checkout's yo-out (yo 0.2.37, built 2026-09-19, predating the
# decision-42 `&mut T` sigils) and reported 53 failures, every log tailing
# `error[E0008]: paren-less function and operator calls` at std/prelude.yo.
# The exe-relative std walk-up makes it worse: `check ./src` silently parsed
# the OTHER checkout's std (where the binary lives), not this one. CI is safe
# by construction — S1 is the stage1 artifact built from this tree — so this
# guard is for local batteries. One prelude parse turns the whole cascade
# into a single named cause. It never substitutes another binary: a battery
# must test the S1 it was given, or none.
if ! s1_probe="$("$S1" check "$PWD/std/prelude.yo" --std-path "$PWD/std" 2>&1)"; then
  fail "S1 is unusable on this tree: $("$S1" --version 2>/dev/null | head -1) at $S1 cannot parse $PWD/std/prelude.yo — stage S1 from THIS checkout's yo-out"
  printf '%s\n' "$s1_probe" | head -6 | sed 's/^/  /'
  echo "T1_ABORTED (${P}): S1 cannot parse this tree"
  exit 1
fi

echo "=== T1 GATE 0: repros ==="
for r in issues/repros/box-eq-comptime-int-forall-leak.yo issues/repros/arc-spawn-capture-split.yo; do
  n=$(basename "$r" .yo)
  timeout 900 "$S1" compile "$r" --optimize 2 -o "/tmp/${P}_${n}" &> "/tmp/${P}_${n}.log"
  rc=$?
  echo "$n compile_rc=$rc"
  if [ "$rc" != "0" ]; then
    fail "repro $n compile_rc=$rc"
    dump_log "/tmp/${P}_${n}.log"
  fi
done
# Compile-COST ratchet: a twelve-interpolation template string (a ~24-deep
# method chain after desugaring) must compile within 120 s. Before the
# receiver-once fix the evaluator cost 2^depth here — ten interpolations were
# 67 s / 10.7 GB, twelve would have been ~18 min
# (issues/fixed/debug-probe-line-costs-gigabytes-at-compile-time.md).
r=issues/repros/template-ten-interpolations-is-linear.yo
n=$(basename "$r" .yo)
timeout 120 "$S1" compile "$r" --optimize 2 -o "/tmp/${P}_${n}" &> "/tmp/${P}_${n}.log"
rc=$?
echo "$n compile_rc=$rc (120 s ratchet)"
if [ "$rc" != "0" ]; then
  fail "repro $n compile_rc=$rc (the template-chain compile-cost ratchet)"
  dump_log "/tmp/${P}_${n}.log"
fi

echo "=== T1 GATE 1: battery (with HOLLOW detection) ==="
for t in tests/comptime.test.yo tests/prelude.test.yo tests/arc.test.yo tests/async-await.test.yo tests/io/bufio.test.yo tests/fs/file.test.yo tests/fs/temp.test.yo tests/fs/walker.test.yo tests/sys/signal.test.yo tests/basic.test.yo tests/closure.test.yo tests/module-struct-unification.test.yo tests/fn.test.yo tests/rc.test.yo tests/ref-field-borrow.test.yo tests/module.test.yo tests/operator-grouping.test.yo tests/algebraic-effects.test.yo; do
  name=$(basename "$t" .test.yo); d=$(dirname "$t")
  rm -f "$d"/.yo_selftest_batch_*
  # YO_KEEP_BATCH=1 is LOAD-BEARING — do not remove it. It is read by the
  # SELF-HOSTED runner (src/main.yo:1522), which otherwise DELETES its
  # .yo_selftest_batch_<index>.{yo,bin,bin.c} artifacts next to the test file.
  # The hollow check below needs the .bin.c to exist; without this var every
  # file reports hollow=NA and the gate fails 20/20. (The retired TypeScript
  # runner had no counterpart for it, which is why older notes call it dead. It
  # is not. measure_one.sh and hollow_sweep69.sh set it for the same reason.)
  YO_KEEP_BATCH=1 timeout 1200 "$S1" test "$t" &> "/tmp/${P}_${name}.log"
  rc=$?
  # Check EVERY batch, not a hardcoded `.yo_selftest_batch_1.bin.c`: the runner
  # now splits a file's tests into batches of TEST_BATCH_SIZE (mirroring TS's
  # DEFAULT_TEST_BATCH_SIZE=100), so the artifacts are
  # `.yo_selftest_batch_<file>_<batch>.bin.c` and a big file emits several. A
  # hardcoded name reported hollow=NA for every file once batching landed, and
  # would silently skip batches 2..N even if it still matched batch 1.
  # hollow_sweep69.sh already globs the same way.
  batch_cs=$(ls "$d"/.yo_selftest_batch_*.bin.c 2>/dev/null)
  hollow=NA
  if [ -n "$batch_cs" ]; then
    hollow=0
    for c in $batch_cs; do
      if sed -n '/^void __yo_user_main() {/,/^}/p' "$c" | grep -q 'Failed to transpile'; then hollow=1; fi
    done
  fi
  echo "$name rc=$rc hollow=$hollow $(grep -oE '[0-9]+ passed' "/tmp/${P}_${name}.log" | tail -1)"
  if [ "$rc" != "0" ]; then
    fail "battery $name rc=$rc"
    dump_log "/tmp/${P}_${name}.log"
  fi
  # A HOLLOW batch is the failure mode that once counted 33 files green while
  # running nothing (issues/retired/yo-self-hollow-test-batch-main.md) — a `__yo_user_main`
  # containing "Failed to transpile" means the test body never ran.
  [ "$hollow" = "1" ] && fail "battery $name is HOLLOW (test body did not transpile)"
  [ "$hollow" = "NA" ] && fail "battery $name produced no batch .c — hollow state unknown"
done

echo "=== T1 GATE 2: corpus golden scoring ==="
# The codegen corpus, scored against tests/codegen-bootstrap/goldens/. This was
# a differential against the TypeScript compiler until that compiler was deleted
# with src/ (P2.5 step 13); diff-test.sh is golden-only now, so this gate
# ABSORBED the former GATE 2b, which ran the identical command with --golden.
#
# The goldens were recorded with THIS GATE'S OWN FLAGS (--optimize 2; diff-test.sh's --release option emits exactly that) — they are
# behavior-affecting, so score with the same ones. An intended behavior change
# re-records in the same commit:
#   scripts/diff-test.sh tests/codegen-bootstrap --release --parallel 4 --record
YO_SELF_BIN=$S1 scripts/diff-test.sh tests/codegen-bootstrap --release --parallel 4 &> "/tmp/${P}_corpus.log"
corpus_rc=$?
corpus=$(tail -1 "/tmp/${P}_corpus.log")
echo "CORPUS_RC=$corpus_rc  $corpus"
# The exit code is the signal (diff-test.sh counts GOLDEN-DIFF and NO-GOLDEN as
# failures), so it leads; the token checks stay as defence-in-depth.
#
# Do NOT reinstate a bare `grep ' DIFF 0'` here: "GOLDEN-DIFF 0" contains that
# substring, so it used to pass by accident, while an unconditional
# `grep 'SELF-FAIL 0'` failed EVERY golden run however clean — runs 31856743929
# and 31865473380 both scored "PASS 155 GOLDEN-DIFF 0 NO-GOLDEN 0 (total 155)"
# and still failed the gate (issues/fixed/tier1-gate2-always-fails-in-golden-mode.md).
[ "$corpus_rc" -eq 0 ] || {
  fail "corpus golden scoring rc=$corpus_rc: $corpus (re-record with --record if the change is intended)"
  dump_log "/tmp/${P}_corpus.log"
}
echo "$corpus" | grep -qE 'GOLDEN-DIFF 0( |$)' || {
  fail "corpus golden scoring reported a GOLDEN-DIFF: $corpus"
  dump_log "/tmp/${P}_corpus.log"
}
echo "$corpus" | grep -qE 'NO-GOLDEN 0( |$)' || {
  fail "corpus golden scoring has files with no golden: $corpus"
  dump_log "/tmp/${P}_corpus.log"
}

echo "=== T1 GATE 3: check ./std ==="
YO_MAIN_STACK_MB=4096 "$S1" check ./std &> "/tmp/${P}_std.log"
std_rc=$?
echo "STD_RC=$std_rc  $(tail -1 "/tmp/${P}_std.log")"
if [ "$std_rc" != "0" ]; then
  fail "check ./std rc=$std_rc"
  dump_log "/tmp/${P}_std.log"
fi

echo "=== T1 GATE 4: check ./src ==="
# The compiler type-checking ITSELF. GATE 3 only covers ./std, which left two
# ported-but-unwired libraries (build-runner.yo, version-cache.yo — ~1600 lines)
# type-checked by nothing at all: they are outside main.yo's import closure, so
# the stage-2/stage-3 compiles never touch them either. This is also the
# workload that exposed the -O0 stack-exhaustion class (AGENTS.md), hence the
# explicit stack bump.
YO_MAIN_STACK_MB=4096 "$S1" check ./src &> "/tmp/${P}_yoself.log"
yoself_rc=$?
echo "YOSELF_RC=$yoself_rc  $(tail -1 "/tmp/${P}_yoself.log")"
if [ "$yoself_rc" != "0" ]; then
  fail "check ./src rc=$yoself_rc"
  dump_log "/tmp/${P}_yoself.log"
fi

echo "=== T1 GATE 5: CLI subcommands actually RUN (execution differential) ==="
# `check` proves a subcommand type-checks. It does NOT prove anything ever calls
# it. `init` shipped as 239 complete, type-checking lines wired to no subcommand
# — so it had never been executed once, and the first run SIGSEGV'd on an
# `io.await` in an `if` condition that codegen miscompiled silently
# (issues/fixed/yo-self-init-segfaults-on-first-run.md).
#
# That is the class this gate exists for: "ported" here can mean "type-checks
# and is unreachable", and only running the thing tells them apart. Assert the
# artifacts, not just rc=0 — the original bug created the directories and then
# died, so a directory-only check would have passed it.
init_dir="/tmp/${P}_init"
rm -rf "$init_dir" && mkdir -p "$init_dir"
(cd "$init_dir" && timeout 300 "$S1" init probe --name probe) &> "/tmp/${P}_init.log"
init_rc=$?
missing=""
for f in yo.toml build.yo src/main.yo src/lib.yo tests/main.test.yo .gitignore README.md; do
  [ -f "$init_dir/probe/$f" ] || missing="$missing $f"
done
echo "INIT_RC=$init_rc  missing=[${missing:-none}]"
if [ "$init_rc" != "0" ] || [ -n "$missing" ]; then
  fail "init execution differential rc=$init_rc missing=[${missing:-none}]"
  dump_log "/tmp/${P}_init.log"
fi

echo "=== T1 GATE 6: fmt (self-hosted check + write idempotence) ==="
# History: this was a TS-vs-self differential while the two formatters were
# being reconciled (339 divergent files → 17 → 0; root causes recorded in
# plans/archive/P1_CLI_PARITY.md §7, resolution measured 2026-08-11 over all 865
# files). The TS pre-check is gone per plans/archive/P2_5_RETIRE_EXECUTION.md step 14;
# what replaces the differential's value is (a) the tree must be
# self-fmt-clean, and (b) write mode must be a NO-OP on a check-clean tree —
# a diff there is a check/write divergence, the class --check alone can't see.
# The fmt-check/fmt-write cli-cases (GATE 7) pin the formatter's OUTPUT.
#
# Clear GATE 1's leftovers first. It runs with YO_KEEP_BATCH=1 (the hollow check
# needs the emitted .c), which leaves generated `.yo_selftest_batch_*.yo` next to
# the test files — machine-generated and NOT fmt-clean, so `fmt --check ./tests`
# would report them and this gate would fail on its own debris.
find ./tests -name '.yo_selftest_batch_*' -delete 2>/dev/null

# issues/ contributes its Markdown only (a repro under issues/repros/ may be
# unformatted on purpose), as in test.yml's fmt step.
YO_MAIN_STACK_MB=4096 "$S1" fmt --check ./std ./tests ./src ./docs ./plans ./.github ./README.md $(git ls-files 'issues/*.md') &> "/tmp/${P}_fmt_self.log"
fmt_self_rc=$?
echo "FMT_SELF_RC=$fmt_self_rc"
if [ "$fmt_self_rc" != "0" ]; then
  fail "self-hosted fmt --check reports the tree unformatted"
  dump_log "/tmp/${P}_fmt_self.log"
else
  # Compare the diff CONTENT before/after the write, not cleanliness — a local
  # tree may carry unrelated in-flight edits, and a bare `git checkout` here
  # would destroy them. Files already dirty before the gate are never restored.
  fmt_pre_diff="$(git diff -- std tests yo-self | shasum -a 256)"
  fmt_pre_dirty="$(git diff --name-only -- std tests yo-self)"
  YO_MAIN_STACK_MB=4096 "$S1" fmt ./std ./tests ./src &> "/tmp/${P}_fmt_write.log"
  fmt_post_diff="$(git diff -- std tests yo-self | shasum -a 256)"
  if [ "$fmt_pre_diff" = "$fmt_post_diff" ]; then
    echo "FMT_IDEMPOTENT=1"
  else
    fail "fmt write mode changed a check-clean tree (check/write divergence)"
    git diff --stat -- std tests yo-self | head -20
    # Restore only what the WRITE touched: dirty-now minus dirty-before.
    git diff --name-only -- std tests yo-self | while IFS= read -r fmt_f; do
      printf '%s\n' "$fmt_pre_dirty" | grep -qxF "$fmt_f" || git checkout -- "$fmt_f"
    done
  fi
fi

echo "=== T1 GATE 7: CLI subcommand cases (golden scoring) ==="
# GATE 5 runs `init` and asserts its artifacts. This runs the whole cli-cases
# corpus in isolated sandboxes (own project dir, own HOME) and scores exit code,
# stdout, the project tree and the HOME tree against each case's recorded
# goldens (expected_rc / expected_stdout / expected_tree / expected_home_tree).
# See tests/cli-cases/README.md. Every case under tests/cli-cases/ is live;
# there is no pending/ holding area.
#
# This was a differential against the TypeScript CLI until that arm went with
# src/ (P2.5 step 12); cli-diff-test.sh is golden-only now, so this gate
# ABSORBED the former GATE 7b, which ran the identical command with --golden. A
# case with no goldens scores NO-GOLDEN and fails, so nothing goes unscored, and
# an intended behavior change must re-record in the same commit
# (scripts/cli-diff-test.sh --record <case>).
# T1_SKIP_CLI=1 skips this gate: CI runs it as test.yml's `cli-cases` job, in
# three stripes on their own runners (plans/CI_ONE_HOUR.md phase 2). Local runs
# leave it unset and get every gate.
if [ "${T1_SKIP_CLI:-0}" = "1" ]; then
  echo "SKIPPED (T1_SKIP_CLI=1): test.yml's cli-cases job scores the CLI cases"
else
  YO_SELF_BIN=$S1 scripts/cli-diff-test.sh &> "/tmp/${P}_clidiff.log"
  clidiff_rc=$?
  echo "CLIDIFF_RC=$clidiff_rc  $(tail -1 "/tmp/${P}_clidiff.log")"
  if [ "$clidiff_rc" != "0" ]; then
    fail "CLI golden scoring failed (re-record with scripts/cli-diff-test.sh --record if the change is intended)"
    dump_log "/tmp/${P}_clidiff.log"
  fi
  # Defence in depth behind the exit code, which cli-diff-test.sh's own summary
  # line advertises: if a refactor ever breaks the rc plumbing, a nonzero
  # GOLDEN-DIFF or NO-GOLDEN still fails this gate rather than scoring silently.
  clidiff_tail=$(tail -1 "/tmp/${P}_clidiff.log")
  case "$clidiff_tail" in
    *"GOLDEN-DIFF 0"*"NO-GOLDEN 0"*) ;;
    *) fail "CLI golden scorecard is not clean: $clidiff_tail"
       dump_log "/tmp/${P}_clidiff.log" ;;
  esac
fi

echo "=== T1 GATE 8: embedded Yo programs compile ==="
# Yo source that lives INSIDE another file is covered by nothing else here:
# GATE 3/4 check ./std and ./src, GATE 1 runs tests/, and none of them can see
# the hello worlds embedded in the two install scripts, in
# install-scripts.yml, or in release.yml's three bundle smokes. Those decide
# whether a user's install succeeds and whether a release publishes, and the
# workflows carrying them are paths-filtered or release-time only — so a
# language change that removes a form one of them uses lands green and breaks
# the installer for real users (it did, when the `open(...)` builtin was
# removed: issues/fixed/installer-verification-snippet-is-outside-every-per-pr-gate.md).
#
# The checker EXTRACTS each snippet from its host file, compiles it, runs it,
# and compares stdout against the line that host file itself asserts.
scripts/check-embedded-yo.sh "$S1" "/tmp/${P}_embyo" &> "/tmp/${P}_embyo.log"
embyo_rc=$?
echo "EMBYO_RC=$embyo_rc  $(tail -1 "/tmp/${P}_embyo.log")"
if [ "$embyo_rc" != "0" ]; then
  fail "embedded Yo programs failed (rc=$embyo_rc)"
  dump_log "/tmp/${P}_embyo.log"
fi

echo "=== T1 GATE 9: docs links, en/zh parity and the pack cap ==="
# K5 of plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md: every relative link
# and #anchor in docs/ and the READMEs resolves, docs/en-US links nothing
# outside itself, and each en-US/zh-CN page pair agrees on ```yo blocks and H2
# headings, and pack/context.md stays within 24 KB. Seconds, and no compiler.
# The examples check (each complete-program
# ```yo block through the compiler, ~5 min with 4 jobs) is CI's `docs-checks`
# job; locally: python3 scripts/check-docs.py --yo "$S1" --changed origin/develop
python3 scripts/check-docs.py --checks links,parity,pack &> "/tmp/${P}_docs.log"
docs_rc=$?
echo "DOCS_RC=$docs_rc"
if [ "$docs_rc" != "0" ]; then
  fail "docs links/parity/pack findings (rc=$docs_rc)"
  dump_log "/tmp/${P}_docs.log"
fi

echo "=== T1_DONE (${P}) failures=${fails} ==="
[ "$fails" = "0" ] || exit 1
