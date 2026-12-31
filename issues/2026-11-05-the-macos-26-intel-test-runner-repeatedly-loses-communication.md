# The macos-26-intel test runner repeatedly loses communication during "Run tests"

**Severity:** S2 (CI infrastructure, raised from S3 on 2026-11-30): no compiler defect, but it now reds the release gate (`native.yml`) on three develop batteries in a row, and each occurrence costs a rerun of a leg that takes 60–125 minutes.

**Status:** open. Filed 2026-11-05 by the fix-forward agent after the third battery in four days lost a `test (macos-26-intel)` shard this way.

## Occurrences

Every one is a `test (macos-26-intel) shard i/4` job of `test.yml`, killed inside the **Run tests** step (`yo test ./tests … --c-compiler clang --shard i/4`). The only annotation is GitHub's: "The hosted runner lost communication with the server. Anything in your workflow that terminates the runner process, starves it for CPU/Memory, or blocks its network access can cause this error."

| Date | Run | Job | Shard | Ran for |
| --- | --- | --- | --- | --- |
| 2026-11-01 | 41324778903 | 124915802099 | 1/4 | 45 min |
| 2026-11-01 | 41324778903 | 124915802094 | 2/4 | 92 min |
| 2026-11-04 | 41781197316 (seed bump to v0.2.74) | 126435940865 | 2/4 | 50 min |
| 2026-11-04 | 41783521590 | 126497007322 | 1/4 | 52 min |
| 2026-11-04 | 41783521590 | 126497007177 | 2/4 | 68 min |
| 2026-11-04 | 41917783443 | 126918747899 | 1/4 | 64 min |

In the develop runs checked (back to 2026-11-01), no other runner image shows this message, and the other macOS leg, `macos-latest` (arm64), has none. An ordinary red macOS-Intel shard looks different: 41668995729's shard 1/4 ends in `Process completed with exit code 1`.

## What is known

- The runner dies while the test suite runs, never in checkout, toolchain install or the suite-compiler build. A network block would hit the downloads first, so the likelier cause is GitHub's "starves it for CPU/Memory". The macOS Intel image is the smallest machine in the matrix (4 vCPU, 14 GB).
- The occurrences start on 2026-11-01, during the VBD flips. Those flips raised the compiler's own peak memory: the full compile of `src/main.yo` by 27% and the max RSS of `check src/main.yo` by 34%. `yo test` compiles one batch at a time (`--parallel` is accepted but ignored), so the peak is one batch compile, from `--test-batch-size` test files merged into one program, plus the runner itself.
- Not yet measured: the leg's peak memory, and which batch is compiling when the runner drops.

## Recommendation

Do two things, in this order:

1. **Measure before changing the matrix.** Add a background sampler to the macOS-Intel `Run tests` step (`vm_stat`/`memory_pressure` every 30 s into a log uploaded with `if: always()`). That tells memory starvation apart from a GitHub-side drop. If it is memory, lower that leg's `--test-batch-size` or split it into more shards. The leg is about 80 minutes, so more shards also cut the critical path.
2. **Until then, one automatic retry of a lost-communication leg.** AGENTS.md's rule is one manual rerun per flaky job, and this job now needs that rerun on most batteries. A rerun policy confined to this message (not to test failures) keeps a real failure red on its first occurrence.

Moving the shard to `macos-latest` would drop x86_64 macOS coverage, which nothing else in the matrix provides, so it is not recommended.

## Update 2026-11-10: the loss is not specific to macos-26-intel, and the data does not show memory growth

Three more losses on develop, on two other runner types, all with the same annotation ("The hosted runner lost communication with the server...") and all with `gh api repos/shd101wyy/Yo/actions/jobs/<id>/logs` returning HTTP 404 `BlobNotFound` (the log blob never lands):

| Date | Run (sha) | Job | Lost in | Ran for | Normal for that step |
| --- | --- | --- | --- | --- | --- |
| 2026-11-08 | 42502891207 (f23081973) | test (macos-26-intel) shard 2/4, 128822793948 | Compile the suite compiler natively | 49 min | 5-8 min (the other three shards ran 48-56 min of tests) |
| 2026-11-08 | 42532190979 (b1af0cd01) | test-wasm32_wasi, 128889041895 | Run WASI tests | 78 min | whole job 66-80 min (green runs 42605340282, 42708865105) |
| 2026-11-09 | 42708865105 (fe58873dd) | test suite (ubuntu-24.04-arm) shard 2/4, 129516870451 | Run tests | 56 min | 24-26 min |
| 2026-11-09 | 42708865105 (fe58873dd) | test (macos-26-intel) shard 1/4, 129522337326 | Run tests | 84 min | 50-70 min (siblings 69-94 min) |

Measured from step timings of the last eight develop batteries with a completed `test` leg (11-07 a25a71ee1 through 11-09 fe58873dd):

| `Run tests` step | 11-07 a25a71ee1 | 11-08 40e10e7e9 | 11-08 f23081973 | 11-09 3ff5d6f05 | 11-09 367f37489 | 11-09 f8c70b02a (shard 3 died in 7 min, red for another reason) |
| --- | --- | --- | --- | --- | --- | --- |
| ubuntu-24.04-arm shards 0-3 (min) | 23 23 24 21 | 24 24 24 21 | 22 24 24 23 | 23 23 25 22 | 23 24 26 24 | 23 23 24 - |
| macos-26-intel shards 0-3 (min) | 49 50 55 44 | 55 58 62 74 | 55 56 - 48 | 64 63 68 76 | 71 54 72 85 | 99 70 57 - |

What this says:

- **ubuntu-24.04-arm (4 vCPU, 16 GB) is flat**: every shard is 21-26 min in every battery, with the same files, before and after #1837-#1840 and the later borrow/liveness work. A per-file RSS growth that pushed a shard toward the RAM limit would first show as swap slowdowns; there are none. The shard that was lost normally ends at 24-25 min and was still "running" at 56 min, so it was frozen or the runner was gone for the last half hour, not slowly finishing.
- **macos-26-intel (4 vCPU, 14 GB) is slow and noisy**: the same shard varies 44-99 min between batteries with no code change in the shard's files, and its compile step varies 5-15 min. It trends up (shard 3: 44, 74, 48, 76, 85), which cannot come from the compiler's footprint alone because the identical binary on arm does not move. This is the shared-host contention the leg's Intel hardware already had, and the longer a job runs, the more exposure to a drop.
- **`yo test` does not parallelise**: `--parallel` is ignored by the runner, one batch compiles at a time (`--test-batch-size` files merged into one program), and `test.yml` sets no `YO_TEST_MAX_RSS_MB`. Only the steady state is measured: the per-file `profile: file ... rss=` lines are not printed by the CI `--verbose` call and the lost jobs' logs are gone, so peak RSS in CI is unknown, not shown to be fine.
- The losses straddle a GitHub Actions incident (2026-11-09 18:12Z-~19:00Z) only for 42677134002; the 2026-11-08 losses and the 11-09 23:35Z-01:11Z ones are outside it.

**Verdict:** flake or infrastructure (VM loss), not a compiler memory regression, with one gap: nothing in CI records memory, so "OOM" is neither proved nor excluded for the intel leg. The mitigation order in the Recommendation above stands; a sampler step cannot help a lost runner by itself (its upload step never runs, and the live log blob is what 404s), so write the samples with a `trap`-free background loop to the job log every 30 s (`vm_stat`/`free -m` lines survive up to the last flushed chunk) and, separately, decide whether to add a retry-on-"lost communication" policy; that is a maintainer decision about CI, not a code fix.

## Update 2026-11-11: 24 losses since 2026-10-25, none before; memory measured and ruled out

Two develop batteries in a row (42896112313 on cd99fc50c, shard 0/4, died in "Compile the suite compiler natively" after 46 min; 42936276334 on f784ff74f, shard 2/4, died in "Run tests" after 92 min) each lost one `test (macos-26-intel)` shard with the same annotation and no log (`BlobNotFound`). The previous battery, 42865362929 on 26a422d55, was green. The scan below covers every non-green `test.yml` run from 2026-10-20 to 2026-11-11 (645 runs, annotations API, `gh api repos/shd101wyy/Yo/check-runs/<job-id>/annotations`), so it supersedes the partial tables above.

### The complete list

24 jobs carry the "lost communication" annotation: 22 on macos-26-intel (shard 0: 5, shard 1: 8, shard 2: 7, shard 3: 2), one on `test suite (ubuntu-24.04-arm)` and one on `test-wasm32_wasi`.

| Date | Run | Job | Leg | Ran for | Step it was in |
| --- | --- | --- | --- | --- | --- |
| 2026-10-25 | 40152812164 | 121063833913 | intel 0/4 | 52 min | not recorded |
| 2026-10-25 | 40208251681 | 121229667205 | intel 0/4 | 47 min | not recorded |
| 2026-10-26 | 40281614774 | 121450199340 | intel 2/4 | 45 min | not recorded |
| 2026-10-26 | 40319341850 | 121605586724 | intel 3/4 | 52 min | not recorded |
| 2026-10-27 | 40520726671 | 122327061578 | intel 1/4 | 65 min | not recorded |
| 2026-10-28 | 40622912600 | 122615841907 | intel 2/4 | 60 min | not recorded |
| 2026-10-30 | 41059825875 | 124105996302 | intel 3/4 | 64 min | not recorded |
| 2026-10-30 | 41059825875 | 124105996663 | intel 1/4 | 81 min | not recorded |
| 2026-10-31 | 41192537744 | 124548806495 | intel 0/4 | 52 min | not recorded |
| 2026-11-01 | 41324778903 | 124915802094 | intel 2/4 | 92 min | not recorded |
| 2026-11-01 | 41324778903 | 124915802099 | intel 1/4 | 45 min | not recorded |
| 2026-11-03 | 41616447027 | 125885873746 | intel 1/4 | 50 min | not recorded |
| 2026-11-04 | 41781197316 | 126435940865 | intel 2/4 | 50 min | Compile the suite compiler natively |
| 2026-11-04 | 41783521590 | 126497007177 | intel 2/4 | 68 min | Run tests |
| 2026-11-04 | 41783521590 | 126497007322 | intel 1/4 | 52 min | Run tests |
| 2026-11-04 | 41917783443 | 126918747899 | intel 1/4 | 64 min | Run tests |
| 2026-11-05 | 42020243410 | 127280177784 | intel 1/4 | 85 min | Run tests |
| 2026-11-05 | 42059169876 | 127396017962 | intel 0/4 | 59 min | Run tests |
| 2026-11-08 | 42502891207 | 128822793948 | intel 2/4 | 49 min | Compile the suite compiler natively |
| 2026-11-08 | 42532190979 | 128889041895 | wasi | 79 min | Run WASI tests |
| 2026-11-09 | 42708865105 | 129516870451 | arm suite 2/4 | 56 min | Run tests |
| 2026-11-09 | 42708865105 | 129522337326 | intel 1/4 | 84 min | Run tests |
| 2026-11-10 | 42896112313 | 130210906606 | intel 0/4 | 46 min | Compile the suite compiler natively |
| 2026-11-11 | 42936276334 | 130293420870 | intel 2/4 | 92 min | Run tests |

### What the scan shows

- **It started on 2026-10-25, not on 2026-11-01 and not with the Nov 10-11 merges.** Of the macos-26-intel jobs of develop pushes: 0 of 114 lost from 2026-10-20 to 2026-10-24, 14 of 246 (5.7%) from 2026-10-25 to 2026-11-04, 6 of 122 (4.9%) from 2026-11-05 to 2026-11-11. At a 5% rate, 114 clean jobs happen about 1 time in 600, so the onset is real. The first loss is in 40152812164 (push of cf3adb02b, 2026-10-25). The day around it landed `--allocator debug` (3b908095f), the macro-fixture deletion and a dozen evaluator fixes; nothing in them touches the runner, and three of the losses precede any test.
- **Three losses happen in "Compile the suite compiler natively"** (11-04, 11-08, 11-10): one single-threaded `clang -O2` of the cross-emitted C, minutes after checkout, before any test file runs. A test cannot cause those.
- **Only 3 of the 24 jobs overlap a githubstatus.com Actions incident window** (Actions incidents on 10-21, 10-26, 10-30, 11-04 x3, 11-05 x2, 11-09 x2, 11-10 are listed by `https://www.githubstatus.com/api/v2/incidents.json`); the 2026-11-10 and 2026-11-11 losses are outside every incident.
- **The runner image did not change**: `macos-26` 20260824.0517.1 on 2026-10-24 and on 2026-11-10 (runner 2.338.0 and 2.338.2).
- **Exposure grew.** The median green macos-26-intel job of a develop push took 40 min (10-20..10-24), 43 min (10-25..11-04) and 64 min (11-05..11-11); the longest 63, 124 and 184 min. A longer job meets more of whatever kills the VM, but the 0-of-114 baseline had 63-minute jobs too.
- **The job log is small, so a log flood is not it**: a healthy shard's log is 0.7-0.9 MB (3.8-4.6 k lines).

### Memory, measured

Linux x86_64, the first failing sha's binary (cd99fc50c), `/usr/bin/time -v`, one `yo test <file> --c-compiler clang` per file, over the exact file lists `--shard 0/4` and `--shard 2/4` select at cd99fc50c (172 files, all passed; the shard 1/3 files were not measured):

| Measurement | Max RSS |
| --- | --- |
| `clang -O2` of the 136 MB emitted compiler C (the "Compile the suite compiler natively" step; 12 min on this box) | 1.88 GB |
| Largest test file, shard 0 (`tests/derive.test.yo`) | 1.04 GB |
| Next five, shard 0 (`comptime`, `http/http`, `send_sync`, `async/channel`, `closure_capture_list`) | 0.68-0.80 GB |
| Largest test file, shard 2 (`tests/async_await.test.yo`, also the slowest at 2 min 38 s) | 0.76 GB |
| Median file, both shards | 0.55 GB |

The figure is the largest single process of the `yo test` tree (the batch compile child), and `yo test` runs one batch at a time. The files #1885-#1890 added (`dyn_pointer_kinds`, `unsized_places`, `unsized_pointers`, `brace_record_dot`) are small: `unsized_pointers` peaks at 0.56 GB, the others sit in the median. Against 14 GB that rules out memory starvation by our code on this leg. The 26a422d55 comparison was not taken: with a 1 GB ceiling there is no top offender to compare. macOS may differ from Linux by a constant factor, not by 10x; the arm64 Linux leg that lost a shard in 42708865105 has run flat at 21-26 min for weeks.

### Observation: `--shard i/n` shifts the files of every shard whenever a test file is added

`--shard` stripes the sorted file list (`index % n`), so adding one file moves every later file one shard over. Between 26a422d55 and f784ff74f four test files were added (`brace_record_dot`, `dyn_pointer_kinds`, `unsized_places`, `unsized_pointers`), and every shard's list changed: only 12 of shard 2/4's 86 files at f784ff74f were also in shard 2/4 at 26a422d55 (12 of 86 for shard 1, 12 of 86 for shard 3, 13 of 87 for shard 0). At cd99fc50c, before `brace_record_dot` landed, shard 0/4 still shared 85 of its 86 files with 26a422d55. So "shard 2 failed" at f784ff74f is not "the same files as the shard that was green on 26a422d55", and a per-shard duration series (the 44-99 min per shard in the tables above) mixes different files from battery to battery; nothing in a failure set can be attributed to a shard's contents. Not a cause of the losses (the loss is the VM, not a file), but it removes the one thing that would have made a repeated shard number meaningful.

### Verdict

Infrastructure (the hosted macOS Intel VM or its agent), S3 as filed. No file or test of ours is implicated by anything measured: peak memory is 1-2 GB of 14 GB, three losses precede the tests, and the onset (2026-10-25) is a date, not a diff. The remaining unknowns are the VM's disk and process/file-descriptor headroom, which no measurement here covers.

### Recommendation (replaces the earlier ordering; nothing else changes)

1. **Release handling.** A lost macos-26-intel job on a release-candidate battery gets `gh run rerun <id> --failed` (AGENTS.md's one rerun). A second loss on the same tip counts as infrastructure only if the rerun's lost job is a different shard or a different step; the same shard and step lost twice is investigated (disk, descriptors and process count on that leg) before the release goes ahead.
2. **Record what the VM does before it dies**, because a lost runner's logs never land: in the `Run tests` and "Compile the suite compiler natively" steps of the macOS Intel leg start a background loop that prints `df -h /`, `vm_stat | head -4` and `ps -A | wc -l` every 30 s (printed lines survive up to the last flushed chunk). That settles disk and process headroom, the two causes this document cannot rule out. If a retry-on-"lost communication" policy is wanted, it belongs in the same maintainer decision as the sampler.
3. Keep the leg: moving its shards to `macos-latest` drops x86_64 macOS coverage (see above).

## Update 2026-11-25: two more losses on consecutive develop batteries

| Date | Run | Job | Shard | Step | Ran for |
| --- | --- | --- | --- | --- | --- |
| 2026-11-24 | 45447738994 (01673f592) | 138709110628 | 1/4 | Compile the suite compiler natively | 51 min |
| 2026-11-25 | 45534578147 (b25971e82) | 138975944670 | 3/4 | Run tests | 64 min |
| 2026-11-25 | 45554702069 (33d2498cf) | 139047057052 | 0/4 | Compile the suite compiler natively | 52 min (after 49 min queued) |
| 2026-11-25 | 45554702069 (33d2498cf) | 139047057055 | 3/4 | Run tests | 79 min |

Both carry only the "hosted runner lost communication" annotation, and the log blob is missing (HTTP 404). The rest of each battery was green. The two losses are on different shards and in different steps, so recommendation 1 counts them as infrastructure: the first one's battery was superseded by green 45460102665 (78a71eae1), and the second one got `gh run rerun --failed`. Recommendation 2's VM sampler has still not been added. Each loss costs a rerun of a 50–65 minute leg on the release path.

The 33d2498cf battery lost two intel shards at once (the rest was green, `merge-gate` red). Shard 0 started at 08:13:13Z after 49 min queued, entered the compile step at 08:13:42Z (normally 5-9 min) and was declared lost at 09:05:15Z: 51 min inside one single-threaded `clang -O2`. Shard 3 started its tests at 07:31:03Z and was lost at 08:43:39Z, 72 min in. That makes four losses in the last three develop batteries (01673f592, b25971e82, 33d2498cf x2), three of them in or after a 51-72 min stretch.

### Sharding 4 to 6 ways: measured, not done

The brief's premise is that exposure grows with job length, so cutting the macos-26-intel shards from about 64 min to about 43 min would cut the rate. The step timings of the last nine green develop batteries (11-22 through 11-25; `gh api repos/shd101wyy/Yo/actions/runs/<id>/jobs`) argue against it:

- **The account runs 5 macOS jobs at once, and the matrix already has 6.** In all nine batteries exactly one of the six macOS jobs (two macos-latest shards, four intel shards) waited 37-69 min in the queue (`started_at - created_at` 2234-4117 s; 33d2498cf's lost shard 0 queued 49 min as well); the other five started within 2-9 s. A 6-way intel split makes eight macOS jobs for five slots: three queue, not one. The comment above the matrix already says the four intel shards "take most of" the account's macOS slots.
- **Wall clock does not shrink under a slot limit.** The macOS work is about 4 x 65 + 2 x 55 = 370 job-min; five slots bound the battery near 75 min, and the sixth job's queue time plus run time already puts it at 90-125 min. Splitting the intel shards finer moves job-minutes between jobs and adds two more compiles of the suite compiler (5-13 min each on the intel leg in those batteries) to the total.
- **The loss does not follow job length.** Five losses listed here (2026-11-04, 11-08, 11-10, 11-24 and the new shard 0 one) are inside the compile step, after 46-52 min of a job whose compile step takes 5-13 min, so the VM froze while doing a task that normally ends in minutes, not because the job was long. A shorter shard would still contain that compile step, the one step every shard shares.

So the 4-way sharding stays. The sampler below is what can say whether disk, memory, swap or the process table moves before a loss; a sharding change waits for that data and for a larger account macOS concurrency.

### Sampler landed

`scripts/ci-vm-sampler.sh` (sourced by the macOS Intel leg only, in "Compile the suite compiler natively" and "Run tests") prints, every 30 s into the step's streamed log: the UTC time, `df -h /`, `vm_stat | head -6`, `sysctl vm.swapusage`, the process count and the five processes with the largest RSS (KiB, pid, command). The loop stops with the step (an `EXIT` trap). After the next loss on the intel leg, read the last block before the log ends (`gh run view --job <id> --log` while the job is still running, or the log blob if it lands): that closes recommendation 2. Recommendation 1 (one `gh run rerun --failed` per lost job on a release-candidate battery) is unchanged.

## Update 2026-11-26: the first Windows loss, and the sampler cannot be read for a lost job

### A Windows shard was lost in the same battery as an intel shard

| Date | Run | Job | Shard | Ran for |
| --- | --- | --- | --- | --- |
| 2026-11-25 | 45617416692 (fc89e3195, develop) | 139341464958 | `test (windows-latest)` 3/4 | 76 min (16:23:35Z to 17:39:38Z) |
| 2026-11-25 | 45617416692 (fc89e3195, develop) | 139341465067 | `test (macos-26-intel)` 2/4 | 71 min (16:21:08Z to 17:32:15Z) |

Both jobs concluded `failure` with no failed step recorded and one annotation, the "hosted runner lost communication with the server" text. Both log blobs are gone (`gh api repos/shd101wyy/Yo/actions/jobs/<id>/logs` returns `BlobNotFound` for the intel job). The rest of the battery was green; `merge-gate` was the only other red job.

This is the first `windows-latest` loss in this document. Every earlier entry was on `macos-26-intel`, so "the loss is intel-only" no longer holds, and a cause local to the intel VM image (the sampler's premise: disk, memory, swap or the process table on that VM) is now one hypothesis among several. Two losses on two different OSes in one battery, started 2.5 min apart and lost within 7 min of each other, point at something shared on GitHub's side (the runner-to-service connection) more than at anything in this repository's jobs. Nothing here rules the intel-specific causes out; the Windows loss means the sampler, which exists only on the intel leg, cannot explain every loss.

### The sampler's "read it live" path does not exist through `gh`

The 2026-11-25 section says to read the sampler's last block with `gh run view --job <id> --log` while the job is still running. That does not work:

- The log blob of a lost job does not exist afterwards (the 404 above), the same as for every earlier loss, so the lines the sampler printed are not recoverable.
- `gh run view --job <id> --log` refuses a job that is in progress ("logs will be available when it is complete"), so a job cannot be read before it is lost either. GitHub's web UI streams a running job's log, but nothing there is saved once the job is lost, and a human would have to be watching the right job for the minutes before the loss.

As landed, the sampler therefore cannot answer recommendation 2 for any loss that follows the usual pattern.

### Options

1. **Emit the samples as annotations.** Have `scripts/ci-vm-sampler.sh` print one `::notice::` line per interval (UTC time, free disk, `vm_stat` free pages, swap used, process count, the top RSS process). Annotations are attached to the check run and survive after the log blob is gone: the "lost communication" annotation above is read back through the check-run annotations API (`gh api repos/shd101wyy/Yo/check-runs/<job-id>/annotations`) for both lost jobs even though their logs 404. Limits to design for: GitHub caps the annotations of one type per step (10 notices per step, as documented; verify on a trial) and per job, so the interval has to be coarse (one `::notice::` every 8-10 minutes, not every 30 s), with the 30-second detail dropped or kept only in the streamed log. Whether notices posted from a step that later dies are retained, rather than uploaded only when the step finishes, is not established; it needs one trial job (kill the runner process mid-step on a throwaway branch) before relying on it. `GITHUB_STEP_SUMMARY` does not help: it is uploaded when the step ends.
2. **Drop the sampler.** It cannot be read for the failure it was written for, it runs only on the intel leg, and the Windows loss weakens its premise. Dropping it removes a background loop from two steps and leaves the rerun policy (recommendation 1) as the only response.

### Recommendation

Option 1, as a one-battery experiment with the interval at 10 minutes: it costs one short `::notice::` line per interval, it is the only route found by which the data can survive a loss, and the same line can be added to the Windows leg if the experiment works. If the next loss shows no sampler annotation on the lost job, take option 2 and stop investing in sampling; the pattern (both OSes, no failed step, no log) then needs a report to GitHub Support with the run and job ids in this document. The CI change is a maintainer decision and is not part of this documentation batch.

## Update 2026-11-30: three native.yml batteries in a row, ours or the platform's

Three consecutive finished `native.yml` batteries on develop each lost one `test (macos-26-intel)` shard with the same annotation ("The hosted runner lost communication with the server...") and no log (`gh api repos/shd101wyy/Yo/actions/jobs/<id>/logs` is HTTP 404 for all three, `--allow-escape-sequences` or not):

| Date | Run (sha) | Job | Shard | Step it was in | Ran for |
| --- | --- | --- | --- | --- | --- |
| 2026-11-30 | 46325360332 (0eace61eb, the v0.2.81 tip) | 141562957735 | 0/3 | Compile the suite compiler natively (still `in_progress`, normally 5-9 min) | 49 min |
| 2026-11-30 | 46349825810 (e2909c05e) | 141639032440 | 1/3 | Run tests (started 05:09Z) | 79 min |
| 2026-11-30 | 46369505041 (ea6de8063) | 141706353593 | 1/3 | Run tests (started 07:57Z) | 99 min |

A fourth loss precedes them: 46159889079 (2026-11-28), job 141049528884, shard 2/3, 66 min. Of the 50 non-cancelled macos-26-intel jobs of the last 60 `native.yml` runs (2026-11-28 to 2026-11-30), 4 were lost (8%, against 5% over 2026-10-25 to 2026-11-11 above) and 5 more failed on real test failures (exit code 1, fixed forward). The 38 non-cancelled `macos-latest` (arm64) jobs of the same runs have no loss (4 failed on the same real test failures).

### Verdict: the platform, not our tests

- **Nothing of ours differs between green and red.** The last green intel battery (46284560977 on 639163e54) and the first red one (46325360332 on 0eace61eb) are separated by `git diff 639163e54..0eace61eb`: no file under `tests/` or `scripts/`, the `SEED_VERSION` pin in six workflows, the `CURRENT_YO_VERSION` string in `src/version.yo`, and comment-only edits elsewhere in `src/`. The shard assignment (`--shard i/3`, striping the sorted test list) is therefore identical, and shard 0 passed on 639163e54 and was lost on 0eace61eb inside the compile step, before it ran any file.
- **One loss is in the compile step again.** Job 141562957735 died inside "Compile the suite compiler natively", one single-threaded `clang -O2` of the cross-emitted C that starts 40 s after checkout and runs before any test file: the fifth such loss (11-04, 11-08, 11-10, 11-24 above). A test cannot starve that step.
- **The other two are not a growth in memory.** The sampler (`scripts/ci-vm-sampler.sh`) is readable in a job that completes: in the green shard 2/3 of 46369505041 (job 141706353658, 73 min, 144 "Run tests" samples), `df -h /` stays at 12 GiB used of 325 GiB, free plus speculative memory never drops below 2.9 GiB (active at most 5.6 GiB), the process count stays within 491-508, and the VM has no swap configured (`vm.swapusage: total = 0.00M`). Those lines are exactly what is lost with a lost job (404), so the three failures above have no samples. Earlier measurement: a test file peaks at 1.04 GB, one `clang -O2` of the compiler C at 1.88 GB, against 14 GB.
- **No public GitHub report names this runner.** The incident feed (`githubstatus.com/api/v2/incidents.json`) has one Actions incident in the window (2026-11-29 03:22Z, minor), before all four losses; `actions/runner-images` has no open issue for macos-26-intel runner loss (the nearest is #15265, an arm64 data-volume I/O error under compile load, a different symptom and image). That is not evidence of health: it means this repository is the only one documenting it.
- **Durations are noisy, not rising on our side.** The same shard takes 59-133 min between batteries with identical file lists (shard 0 of 46369505041 needed 125 min for "Run tests" alone, against 75-109 min on the green batteries before). A longer job is exposed longer, but the compile-step losses show the VM also dies when the job is short.

### What to do

1. **Release gate.** A lost intel shard on a release-candidate tip gets `gh run rerun <run-id> --failed` (rerun only after the run has completed; GitHub refuses a rerun of a run still in progress). The rule of the 2026-11-11 update stands: a second loss of the same shard in the same step on the same tip is investigated, a different shard or step is infrastructure. Today's three losses are three different run/shard/step combinations, so they count as infrastructure.
2. **Do not change the matrix on this evidence**: sharding finer was ruled out on 2026-11-25 (the account's five-slot macOS cap), the loss does not follow our files, and `macos-latest` would drop x86_64 macOS coverage.
3. **Automating the rerun is a CI decision, not made here.** `gh run rerun` needs a completed run, so it has to be a separate `workflow_run` workflow on develop that reads the failed jobs' annotations ("lost communication", via `gh api repos/shd101wyy/Yo/check-runs/<job-id>/annotations`), reruns once (`run_attempt == 1`) and leaves every other failure red. Such a workflow only runs from the default branch, so it cannot be tried on a lane branch; it would need one develop merge and one lost-runner battery to see it work.
4. **If the rate stays at 5-8% per job**, report the run and job ids above (and the 24 + 2 of the earlier tables) to GitHub Support: the pattern (no failed step, no log, repeated on one image, in the compile step too) is theirs to explain.

## Update 2026-12-02: four more losses in three batteries

These four losses carry the same annotation and have no failed step:

| Date | Run (sha) | Job | Shard | Ran for |
| --- | --- | --- | --- | --- |
| 2026-12-01 | 46655706517 (22b0e1247) | 142719318128 | 0/3 | 1 h 42 min |
| 2026-12-01 | 46668181147 (bdeaed6db) | 142822209781 | 2/3 | 74 min (cancelled) |
| 2026-12-02 | 46780563200 (e62ebb66c) | 143144946715 | 0/3 | 81 min |
| 2026-12-02 | 46780563200 (e62ebb66c) | 143144946635 | 1/3 | 48 min |

This is the first time two shards were lost in one run. Each loss is a different combination of run, shard and step, so under rule 1 above they all count as infrastructure. Run 46780563200 got `gh run rerun --failed`.

## Update 2026-12-10: four more losses in four batteries

Each has the same annotation, no failed step and no log:

| Date | Run (sha) | Job | Shard | Ran for |
| --- | --- | --- | --- | --- |
| 2026-12-08 | 48469659405 (acbe87e5e) | 148948986377 | 1/3 | — |
| 2026-12-09 | 48348546343 | 148503074082 | 2/3 | 52 min |
| 2026-12-10 | 48576964183 (04822a3f5) | 149303425833 | 1/3 | 65 min |
| 2026-12-10 | 48596969152 (62b4b9440) | 149375851527 | 0/3 | 74 min |

The 12-10 losses come from two consecutive batteries on different shards, and the pre-E-6c-2 tip acbe87e5e had one too. That matches rule 1: these are infrastructure, not one PR's code. Newer native runs cover the same code, so neither 12-10 run was rerun. Recommendations 3 and 4 above are still open.

## Update 2026-12-15: the same shard lost twice on the v0.2.89 tip, and the loss is declared 45 minutes late

`native.yml` run 49465021143 on 239c917dc (the v0.2.89 union, #2468–#2488) lost `test (macos-26-intel) shard 2/3` on its first attempt and on its rerun, both inside "Run tests", with the usual annotation and no log blob (`BlobNotFound`). Every other leg of the run was green, including both intel siblings and both `macos-latest` (arm64) shards, which run every file of the intel shard 2/3 under the same compiler.

| Attempt | Job | Run tests started | Declared lost | Job length |
| --- | --- | --- | --- | --- |
| 1 | 152349900014 | 07:41:34Z | 08:36:43Z (55 min into Run tests) | 65 min |
| 2 | 152418564305 | 09:43:36Z | 10:34:00Z (50 min into Run tests) | 60 min |

Recommendation 1 above says the same shard lost twice in the same step gets investigated. This is that investigation. It found no test cause.

### A loss is declared about 45 minutes after the runner dies

The scan below covers every `macos-26-intel` job of the non-cancelled develop `native.yml` runs from 2026-12-01 to 2026-12-15, including rerun attempts: 282 jobs, of which 23 were lost.

- **No lost job ended sooner than 45 minutes after it started.** Two were lost in "Set up job", before checkout, and each ended exactly 45 min after it started: 150598324060 (66e14c4d3) at 10:31:49Z–11:16:49Z, and 149503020803 (7d20cdb7c) at 20:50:49Z–21:35:47Z. The six compile-step losses listed above ended 46–52 min after their job started, although that step begins about a minute in and takes 5–13 min.
- **So the step a lost job is recorded in, and how long it ran, say nothing about what was running when the VM died.** GitHub declares the loss about 45 min after its last contact with the runner. Under that lag, the two deaths above happened about 10 and 5 min into "Run tests", 20 and 15 min into the job.
- **The files running then have not changed shard.** The sorted list gained `tests/coroutines.test.yo` and lost `tests/spec/pragma-no-contracts.test.yo` in the union, so only the files between those two moved shards (indices 30–93 of the 125). Indices 0–29 of shard 2/3 are the same files as at 0e671ae4b, the last green battery, where this shard passed in 93 min. Ordered by the 0e671ae4b timings, the first 10 minutes of the shard are `allocator`, `asm`, `async-await` (259 s), `async-generic-param-capture`, `async-trait-default-await`, `async-while-in-match-arm`, `async/combinators`, `async/fusion`, `async/join-handle-parameter` and `async/mutex`. All of them passed on `macos-latest` at 239c917dc, with per-file times within ±15 s of 0e671ae4b. None of them spawns a process, sends a signal or opens a socket. The only file I/O is two small temp files in `async-generic-param-capture`.
- **Deaths fall in every step and in every shard, mostly early in the job.** Of the 23 losses, 9 were in shard 0/3, 8 in 1/3 and 6 in 2/3. With the 45-min lag, 15 of the 23 died in the first 25 minutes of their job. Three died at minute 0, two of them recorded in "Set up job", where nothing of this repository runs yet.

### Base rate

Fifteen of the 180 intel jobs since 2026-12-07 were lost: 8.3% per job, against 5% in October and November. If losses are independent, a rerun of a lost job is lost again about one time in twelve. The two earlier reruns of a lost intel job this month (46780563200, 48348546343) were green. Two losses of one shard in a row, on their own, do not single out the shard's files.

### What the completed shards of the failing run measured

The sampler (`scripts/ci-vm-sampler.sh`) is readable in the jobs that finished: shards 0/3 and 1/3 of 49465021143, against the three intel shards of 49460584083 (0e671ae4b).

| Measure | 0e671ae4b (3 shards) | 239c917dc (shards 0, 1) |
| --- | --- | --- |
| Lowest free + speculative memory | 2.37–2.63 GiB | 2.34–2.37 GiB |
| Largest `yo-suite` RSS during Run tests | 521–594 MB | 437–496 MB |
| Process count | 552–591 | 559–586 |
| Sum of per-file times over the 248 files both runs ran in shards 0 and 1 | 150 min | 155 min |

Memory, the process table and per-file times did not move. The shard is about 78 min of tests at 239c917dc (82 min at 0e671ae4b). Green intel shard 2/3 jobs since 2026-12-01 took a median of 85 min and at most 139 min, against the leg's 240-minute `timeout-minutes`, so the union did not push the shard past any limit.

Linux replay: the CI command (`yo test ./tests … --bail --verbose --c-compiler clang --shard 2/3`), run with the develop compiler (src/ equal to 239c917dc) on a Linux x86_64 box under `/usr/bin/time -v`, passed the first 14 files of the shard, `allocator` through `bench-black-box`, which cover the death window. Peak RSS was 578 MB. The run was stopped there; the box was loaded, so it was far slower than the runner.

### Verdict

Infrastructure, as for every earlier entry: the second loss is the base rate, not a regression from any PR of the union. The release path is a third attempt of the failed job (`gh run rerun 49465021143 --failed`). `release.yml`'s gate reads the latest completed `push` run of `native.yml` for the exact SHA, so a dispatched run cannot stand in for it.

### Change to recommendation 1

With a 45-minute lag, "the same step" means nothing: any death in the first ~45 minutes of a step is recorded in that step. Recommendation 1 now reads: estimate each loss's death point as the declared time minus 45 min, and map it to the file the shard was running then (the per-file times of the last green battery give the order). Investigate when two losses of the same shard land in the same file **and** that file or the runtime it exercises changed since the last green battery. Otherwise give the job one more rerun. A third loss of the same shard on one SHA is investigated whatever its death point.

## Update 2026-12-22: two more losses in the v0.2.91 cycle

Each has the same annotation ("The hosted runner lost communication with the server"), no failed step and no log:

| Date | Run (sha) | Job | Shard | Ran for |
| --- | --- | --- | --- | --- |
| 2026-12-21 | 50758809648 (4a3eccd511) | 156652856314 | 2/3 | 51 min |
| 2026-12-21 | 50838178833 (056aeee4c2) | 156961875789 | 0/3 | 55 min |

Different shards on consecutive batteries, and neither battery's other shards failed, so rule 1 applies: infrastructure. Neither was rerun, because newer native runs cover the same code. Runs 50648047552 and 50653122894, which the coordinator's log listed as losses, show every intel shard green on their latest attempt, so they are not counted here.

## Update 2026-12-25: two losses on one day

| Date | Run (sha) | Job | Shard | Ran for |
| --- | --- | --- | --- | --- |
| 2026-12-25 | 51766565556 (ca5ff5db39) | 160083997121 | 0/3 | 85 min |
| 2026-12-25 | 51788130827 (d318566092) | 160146073546 | 2/3 | 45 min |

Both have the annotation of the earlier losses, and they are different shards of two batteries, so rule 1 applies: infrastructure.
