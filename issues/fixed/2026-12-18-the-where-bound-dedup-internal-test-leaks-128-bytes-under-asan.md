# The where-bound dedup test in `tests/internal/type-trait-methods.test.yo` leaks 128 bytes under ASan

**Severity:** S3: one internal test ("a where-bound restated on each method of a generic impl is recorded once") fails its leak verdict locally, with LeakSanitizer reporting `128 byte(s) leaked in 4 allocation(s)`. The other 18 tests in the file pass.

- Filed: 2026-12-18, by the `v0292/v122q2` lane. Pre-existing: measured identically on the unmodified tree `origin/integ/v0291` at `4674428bd1` with that tree's own stage 1 (`yo-base`, built 13:24) and on the lane's head `29fa675163` with its stage 1 (`yo-s1`, built from `f527d45077`'s `src/`; `git diff f527d45077..29fa675163 -- src std build.yo` is empty).
- Root cause: the **same defect** filed as `issues/fixed/2026-12-08-a-try-inside-a-return-skips-the-drop-of-a-local-its-call-lends.md`: the `try`'s error exit of `return(.Ok(try(_evaluate_funcval_runtime_call(…, &runtime_arg_exprs, …))))` in `_evaluate_function_call_unanchored` (`src/evaluator/calls/function.yo:17193-17217`) drops the arm's other locals but not `runtime_arg_exprs`. This test is another reproducer of that bug (a def-time trial's error leaves through that exit).
- Status: closed with that issue, which develop fixed on 2026-12-23. This test was not run again under the leak verdict.
- Not a CI gate: `test.yml`'s `compiler-internal-tests-selfhosted` job sets `YO_TEST_LEAK_VERDICT: "0"` (line 2545), and `leak-verdict.yml`'s allowlist does not include this file.

## Reproducer

```bash
YO_MAIN_STACK_MB=4096 yo test tests/internal/type-trait-methods.test.yo --std-path ./std --parallel 1 -v \
  --test-name-pattern 'restated on each method' --compile-timeout-ms 3000000
```

(`--compile-timeout-ms` only because the box was loaded: the default 600 s deadline tripped once.)

Head stage 1 (`tmp/yo-s1`, 128 B in 4 allocations, `rc=1`; log `tmp/leak-head.log`):

```text
  ✗ a where-bound restated on each method of a generic impl is recorded once
    Memory leak detected:
    
    =================================================================
    ==285069==ERROR: LeakSanitizer: detected memory leaks
    
    Direct leak of 64 byte(s) in 2 object(s) allocated from:
        #0 0x5555557171e7 in malloc (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2/tests/internal/.yo_selftest_batch_7404_1_0.bin+0x1c31e7)
        #1 0x55555591b241 in __yo_fs_1455388579056167499 .yo_selftest_batch_7404_1_0.bin.c
        #2 0x55555591a924 in __yo_fs_14599567250676758341 .yo_selftest_batch_7404_1_0.bin.c
        #3 0x5555558bbbd9 in __yo_fs_12531262027745821973 .yo_selftest_batch_7404_1_0.bin.c
        #4 0x55555678a070 in yo_id_14682997111331130602000000 .yo_selftest_batch_7404_1_0.bin.c
        #5 0x555555a6c01c in yo_id_12493397352798551869000000 .yo_selftest_batch_7404_1_0.bin.c
        #6 0x555555983cd4 in yo_id_10364937992798152684000000 .yo_selftest_batch_7404_1_0.bin.c
        #7 0x555555964560 in yo_id_15068870872988044365000000 .yo_selftest_batch_7404_1_0.bin.c
        #8 0x555555d3577f in yo_id_11011104020503190559000000 .yo_selftest_batch_7404_1_0.bin.c
        #9 0x555556bf0f56 in yo_id_11832630201685951382000000 .yo_selftest_batch_7404_1_0.bin.c
        #10 0x555555a9b915 in yo_id_12214967997312749504000000 .yo_selftest_batch_7404_1_0.bin.c
        #11 0x55555691e1f1 in yo_id_13549148862181396715000000 .yo_selftest_batch_7404_1_0.bin.c
        #12 0x555556816b94 in yo_id_7702286702291991552000000 .yo_selftest_batch_7404_1_0.bin.c
        #13 0x55555676d080 in yo_id_14682997111331130602000000 .yo_selftest_batch_7404_1_0.bin.c
        #14 0x555555a6c01c in yo_id_12493397352798551869000000 .yo_selftest_batch_7404_1_0.bin.c
        #15 0x555555983cd4 in yo_id_10364937992798152684000000 .yo_selftest_batch_7404_1_0.bin.c
        #16 0x555555964560 in yo_id_15068870872988044365000000 .yo_selftest_batch_7404_1_0.bin.c
        #17 0x555555d3577f in yo_id_11011104020503190559000000 .yo_selftest_batch_7404_1_0.bin.c
        #18 0x555556cabb9e in yo_id_8491177997307369240000000 .yo_selftest_batch_7404_1_0.bin.c
        #19 0x555556c7c5ac in yo_id_16359087409801919076000000 .yo_selftest_batch_7404_1_0.bin.c
        #20 0x555555ab047b in yo_id_10598357496817050511000000 .yo_selftest_batch_7404_1_0.bin.c
        #21 0x55555596e41a in yo_id_10364937992798152684000000 .yo_selftest_batch_7404_1_0.bin.c
        #22 0x555555964560 in yo_id_15068870872988044365000000 .yo_selftest_batch_7404_1_0.bin.c
        #23 0x555555d3577f in yo_id_11011104020503190559000000 .yo_selftest_batch_7404_1_0.bin.c
        #24 0x555556f43206 in yo_id_11082691529674094615000000 .yo_selftest_batch_7404_1_0.bin.c
        #25 0x555556f35b7a in yo_id_3888801403773540605000000 .yo_selftest_batch_7404_1_0.bin.c
        #26 0x55555595f08f in yo_id_1087304794705139000000 .yo_selftest_batch_7404_1_0.bin.c
        #27 0x5555557d54b3 in yo_id_12577491709189372020000000 .yo_selftest_batch_7404_1_0.bin.c
        #28 0x5555557ca0b1 in yo_id_6128025385514829891000000 .yo_selftest_batch_7404_1_0.bin.c
        #29 0x5555557c5b0e in yo_id_5097420147945882726000000 .yo_selftest_batch_7404_1_0.bin.c
    
    Direct leak of 64 byte(s) in 2 object(s) allocated from:
        #0 0x5555557171e7 in malloc (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2/tests/internal/.yo_selftest_batch_7404_1_0.bin+0x1c31e7)
        #1 0x55555591b241 in __yo_fs_1455388579056167499 .yo_selftest_batch_7404_1_0.bin.c
        #2 0x55555591a924 in __yo_fs_14599567250676758341 .yo_selftest_batch_7404_1_0.bin.c
        #3 0x5555558bbbd9 in __yo_fs_12531262027745821973 .yo_selftest_batch_7404_1_0.bin.c
        #4 0x55555678a070 in yo_id_14682997111331130602000000 .yo_selftest_batch_7404_1_0.bin.c
        #5 0x555555a6c01c in yo_id_12493397352798551869000000 .yo_selftest_batch_7404_1_0.bin.c
        #6 0x555555983cd4 in yo_id_10364937992798152684000000 .yo_selftest_batch_7404_1_0.bin.c
        #7 0x555555964560 in yo_id_15068870872988044365000000 .yo_selftest_batch_7404_1_0.bin.c
        #8 0xyo: error: 1 test(s) failed
555555d3577f in yo_id_11011104020503190559000000 .yo_selftest_batch_7404_1_0.bin.c
        #9 0x555556bf0f56 in yo_id_11832630201685951382000000 .yo_selftest_batch_7404_1_0.bin.c
        #10 0x555555a9b915 in yo_id_12214967997312749504000000 .yo_selftest_batch_7404_1_0.bin.c
        #11 0x55555691e1f1 in yo_id_13549148862181396715000000 .yo_selftest_batch_7404_1_0.bin.c
        #12 0x555556816b94 in yo_id_7702286702291991552000000 .yo_selftest_batch_7404_1_0.bin.c
        #13 0x55555676d080 in yo_id_14682997111331130602000000 .yo_selftest_batch_7404_1_0.bin.c
        #14 0x555555a6c01c in yo_id_12493397352798551869000000 .yo_selftest_batch_7404_1_0.bin.c
        #15 0x555555983cd4 in yo_id_10364937992798152684000000 .yo_selftest_batch_7404_1_0.bin.c
        #16 0x555555964560 in yo_id_15068870872988044365000000 .yo_selftest_batch_7404_1_0.bin.c
        #17 0x555555d3577f in yo_id_11011104020503190559000000 .yo_selftest_batch_7404_1_0.bin.c
        #18 0x555556ca957f in yo_id_16342342387847963369000000 .yo_selftest_batch_7404_1_0.bin.c
        #19 0x555556c7c1e0 in yo_id_16359087409801919076000000 .yo_selftest_batch_7404_1_0.bin.c
        #20 0x555555ab35ab in yo_id_10598357496817050511000000 .yo_selftest_batch_7404_1_0.bin.c
        #21 0x55555596e41a in yo_id_10364937992798152684000000 .yo_selftest_batch_7404_1_0.bin.c
        #22 0x555555964560 in yo_id_15068870872988044365000000 .yo_selftest_batch_7404_1_0.bin.c
        #23 0x555555d3577f in yo_id_11011104020503190559000000 .yo_selftest_batch_7404_1_0.bin.c
        #24 0x555556f43206 in yo_id_11082691529674094615000000 .yo_selftest_batch_7404_1_0.bin.c
        #25 0x555556f35b7a in yo_id_3888801403773540605000000 .yo_selftest_batch_7404_1_0.bin.c
        #26 0x55555595f08f in yo_id_1087304794705139000000 .yo_selftest_batch_7404_1_0.bin.c
        #27 0x5555557d54b3 in yo_id_12577491709189372020000000 .yo_selftest_batch_7404_1_0.bin.c
        #28 0x5555557ca0b1 in yo_id_6128025385514829891000000 .yo_selftest_batch_7404_1_0.bin.c
        #29 0x5555557c5b0e in yo_id_5097420147945882726000000 .yo_selftest_batch_7404_1_0.bin.c
    
    SUMMARY: AddressSanitizer: 128 byte(s) leaked in 4 allocation(s).
    

Test Summary
─────────────────────────────────
1 failed
1 total
rc=1
```

Base stage 1 (`~/Workspace/Yo-wt/v92-v122q2-base/tmp/yo-base`, unmodified `4674428bd1`; log `~/Workspace/Yo-wt/v92-v122q2-base/tmp/ab-yo-base.txt`, same 4 allocations, `rc=1`):

```text
  ✗ a where-bound restated on each method of a generic impl is recorded once
    Memory leak detected:
    
    =================================================================
    ==3138306==ERROR: LeakSanitizer: detected memory leaks
    
    Direct leak of 64 byte(s) in 2 object(s) allocated from:
        #0 0x5654e9f741e7  (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2-base/tests/internal/.yo_selftest_batch_2996154_1_0.bin+0x1c31e7)
        #1 0x5654ea178241  (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2-base/tests/internal/.yo_selftest_batch_2996154_1_0.bin+0x3c7241)
        #2 0x5654ea177924  (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2-base/tests/internal/.yo_selftest_batch_2996154_1_0.bin+0x3c6924)
        #3 0x5654ea118bd9  (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2-base/tests/internal/.yo_selftest_batch_2996154_1_0.bin+0x367bd9)
        #4 0x5654eafe7070  (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2-base/tests/internal/.yo_selftest_batch_2996154_1_0.bin+0x1236070)
        ...
    Direct leak of 64 byte(s) in 2 object(s) allocated from:
        #0 0x5654e9f741e7  (/home/yiyiwang/Workspace/Yo-wt/v92-v122q2-base/tests/internal/.yo_selftest_batch_2996154_1_0.bin+0x1c31e7)
        ...
    SUMMARY: AddressSanitizer: 128 byte(s) leaked in 4 allocation(s).
```

## Root cause (symbolized)

The kept batch (`YO_KEEP_BATCH=1`, compiled with `-g`, run with `llvm-symbolizer`) maps every frame of both stacks:

```text
Direct leak of 64 byte(s) in 2 object(s) allocated from:
    #0 0x5555557171e7 in malloc (/tmp/kept.bin+0x1c31e7)
    #1 0x55555591b241 in __yo_fs_1455388579056167499 …bin.c:104283:48      (ArrayList.push: the growth allocate)
    #2 0x55555591a924 in __yo_fs_14599567250676758341 …bin.c:104212:54      (ArrayList.push: grow)
    #3 0x5555558bbbd9 in __yo_fs_12531262027745821973 …bin.c:104171:72      (ArrayList.push)
    #4 0x55555678a070 in yo_id_14682997111331130602000000 …bin.c:506244:13  (`runtime_arg_exprs.push(Rc.clone(evaled_arg))`, src/evaluator/calls/function.yo:15992)
```

`yo_id_14682997111331130602000000` is `_evaluate_function_call_unanchored`. Frame #4 is `runtime_arg_exprs.push(...)` at `src/evaluator/calls/function.yo:15992`: one 32-byte `ArrayList(AstExpr)` element per leaked call (2 calls per stack, 2 stacks). Frame #13, the same `yo_id_…` recursed, is the evaluator evaluating a default/argument expression (`...bin.c:499732`, `try_to_implement_function_by_function_type`). Of the function's three returns while `runtime_arg_exprs` is live, the C emitted for `return(.Ok(try(_evaluate_funcval_runtime_call(…, &runtime_arg_exprs, …))))` (`src/evaluator/calls/function.yo:17193-17217`) has an error-exit epilogue at `.bin.c:510577-510642` that drops 59 locals and **not** `__yo_v_runtime_arg_exprs`; the normal exit at `.bin.c:510656-510721` and the comptime-return exit at `.bin.c:510456-510533` drop it (`yo_id_4683339436075136311000822(&(__yo_v_runtime_arg_exprs))`). A def-time trial of a generic impl's method fails (the test's `analyze_document` over the `where(Kw <: Ord(Kw))` fixture exercises this) and leaves through that error exit without dropping `runtime_arg_exprs`, so its backing array is never freed.

This is the same defect as `issues/fixed/2026-12-08-a-try-inside-a-return-skips-the-drop-of-a-local-its-call-lends.md`, whose fix direction is "make the `try` error exit drop every live local that it does not move, lent ones included" and whose test is `tests/internal/verifier-list-len.test.yo`. This test is a further reproducer of that issue.

The order-dependent detail: the two stacks differ at frames #18–#20 — `_c2_eval_direct_field` (`src/evaluator/values/impl.yo:6352`, `…bin.c:735348`) called from `_force_field_eval` (`…bin.c:729559` → `713563`) for the first stack, and `_c2_eval_inner_field` (`src/evaluator/values/impl.yo:6411`, `…bin.c:730042`) for the second — the two kinds of member the generic impl evaluates.

## Test

The test exists already, and it is the one that fails. The fix (the shared `try`-error-exit drop fix tracked in the 2026-12-08 issue) makes it pass under the leak verdict.
