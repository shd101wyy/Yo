# An unwound `fetch_package` frame double-frees a match binding it moved into a local

**Status:** RETIRED 2026-12-08 (lane v86-e5, ERRORS_AS_VALUES E-5): `ctl` and `unwind` are deleted, and with them the mechanism this bug lives in; a failure is a `Result` value now.

**Severity:** S2 — a double free (ASan `attempting double-free`, the test binary aborts) when an effect handler `unwind`s out of `fetch_package` after its fast path ran: the aborted frame's local walk drops both the match binding `d` and the local `known_dir` the binding was moved into. Bounded: only an `unwind` out of the task reaches the walk here (the CLI's handlers exit the process, so `yo build`'s E1504 prints and exits cleanly), and `unwind` itself is being deleted (`plans/reference/ERRORS_AS_VALUES.md`); whether a plain task abort (a `timeout` or `select` loser) reaches the same drop is not established.

- Filed: 2026-12-03 (lane v84-buildfix, while writing the E1504 test of `issues/fixed/2026-12-02-yo-build-uses-a-modified-store-tree-and-trees-are-writable.md`).
- Status: open. Not minimized: a hand-written task with the same shape (a `String` local assigned from `match(…, .Ok(d) => d, .Err(msg) => { throw; String.new() })` inside an `if`, an await, a throw the handler unwinds) does NOT reproduce; there `d` is not lifted into the state struct and the local carries a moved flag.

## Reproducer

The test below, appended to `tests/internal/fetch.test.yo` on branch `v0284/buildfix` (it needs that branch's `fetch_package(…, repair, …)` and `set_tree_writable`, plus `{ AnyError, Exception, IoExn } :: import("std/error")` and `{ YoError } :: import("../../src/error.yo")`), run with `yo test tests/internal/fetch.test.yo --parallel 1 --test-name-pattern "without repair"`:

```yo ignore
/// The E1504 assertion of the capture-free handler below.
_fm_expect_e1504 :: (fn(err : &AnyError) -> unit)(
  match(
    downcast(&err.*, YoError),
    .Some(ye) => match(
      ye.diagnostics.get_cloned(usize(0)),
      .Some(d) => match(
        &d.code,
        .Some(c) => assert(c.* == "E1504", `the failure is E1504, got ${c}`),
        .None => assert(false, "the primary diagnostic carries no code")
      ),
      .None => assert(false, "a diagnostic group must have an entry")
    ),
    .None => assert(false, `the failure must be a coded YoError, got: ${err.*.*}`)
  )
);
test("fetch_package: without repair (yo build) a mutated stored tree is error[E1504]", {
  // `yo build` re-hashes every store tree it compiles against; a tree that
  // no longer hashes to its name is reported with the repair command rather
  // than silently replaced.
  root := temp_dir().join(Path.new(String.from("yo_fm_store_e1504")));
  mk := Exception(
    throw : (
      err -> {
        assert(false, `fixture io failed: ${err.*}`);
        unwind(());
      }
    )
  );
  ioexn := IoExn(io : io, exn : mk);
  fx := _fm_fixture(&root, io, ioexn);
  no_lock := Option(String).None;
  first := io.await(
    fetch_package(fx.cache.clone(), String.from("fmdep"), fx.repo.clone(), fx.sha.clone(), &no_lock, &no_lock, false, false, true, false, io, mk),
    ioexn
  );
  io.await(set_tree_writable(&first.dir, true, io), ioexn);
  io.await(write_string(Path.new(`${first.dir}/lib.yo`), String.from("VERSION :: `9.9.9`;\n"), io), ioexn);
  locked_commit := Option(String).Some(fx.sha.clone());
  locked_integrity := Option(String).Some(first.integrity.clone());
  exn := Exception(
    throw : (
      err -> {
        _fm_expect_e1504(&err);
        unwind(());
      }
    )
  );
  io.await(
    fetch_package(fx.cache.clone(), String.from("fmdep"), fx.repo.clone(), fx.sha.clone(), &locked_commit, &locked_integrity, false, false, false, false, io, exn),
    IoExn(io : io, exn : exn)
  );
  assert(false, "a mutated tree must not be reused without repair");
});
```

## Output (tree binary of `v0284/buildfix`, 2026-12-03)

```text
  ✗ fetch_package: without repair (yo build) a mutated stored tree is error[E1504]
    ==3091226==ERROR: AddressSanitizer: attempting double-free on 0x75d19b5f7100 in thread T1:
    SUMMARY: AddressSanitizer: double-free (…/tests/internal/.yo_selftest_batch_3088110_1_0.bin+0x12f358)
```

Symbolized (`YO_KEEP_BATCH=1`, `addr2line -f`): both frees come from `<fetch_package's io.async block>_state_dispose_locals` ← `__yo_sm_drop_locals` ← `<block>_state_dispose` ← `__yo_dispose_dispatch` ← `__yo_decr_rc`; the two calls free the `String` fields at struct offsets `0x2a0` and `0x2f0`, which an `offsetof` over the emitted struct names as `var_known_dir_…` and `var_d_…`.

## Root cause (partial)

`fetch_package` (`src/fetch.yo`) does `(known_dir : String) = String.new(); if(expected.len() > usize(0), { known_dir = match(store_tree_dir(…), .Ok(d) => d, .Err(msg) => { e.exn.throw(…); String.new() }); });` and awaits afterwards. In its state machine the arm binding `d` is lifted into the frame, and the dispose walk drops it with no moved-flag guard although its value was moved into `known_dir`, which the walk drops too. Why `d` is lifted here and not in the hand-written task above is the open question; the fix is in the lifting or in the walk's moved-flag bookkeeping (`src/codegen/async/`), not in `fetch.yo`.

## Test (to land with the fix)

The reproducer above, as a case of `tests/internal/fetch.test.yo`: E1504 is thrown, the handler unwinds, and the batch exits cleanly under ASan.
