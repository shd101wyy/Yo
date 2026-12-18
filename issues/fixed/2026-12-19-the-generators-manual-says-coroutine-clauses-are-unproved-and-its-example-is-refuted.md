# The GENERATORS manual says coroutine per-step clauses are unproved, and its example is refuted

**Severity:** S3 — an outdated manual page: `docs/en-US/GENERATORS.md` and `docs/zh-CN/GENERATORS.md` say a function with `accepts`, `yields` or `completes` is reported `subset-error` by `yo verify`, never `ok` (CV-1a's state; CV-1b landed in v0.2.90 and proves them). Its example's unreachable arms call `assert(false)`, which under S6a's flip (every module a command proves is proved) `yo check` refutes, failing the docs-checks gate on the two examples.

- Filed: 2026-12-19, by the `v91-s6a` lane, from `scripts/check-docs.py` on the S6a head (m5).
- Status: fixed on `v0291/s6a`.

## Reproducer

`docs/en-US/GENERATORS.md` (the `exchange` example) and `docs/zh-CN/GENERATORS.md`:

```yo
exchange :: (
  fn(
    ensures(accepts(c, a => ((a >= i64(0)) && (a < i64(1000)))), yields(c, (a, v) => (v == (a * i64(2)))), completes(c, (a, r) => (r >= a)))
  ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
)(
  coro((first : i64) => {
    second := yield(first * i64(2));
    first + second
  })
);

main :: (fn() -> unit)({
  mut(c) := exchange();
  match(c.resume(i64(5)), .Yielded(v) => assert(v == i64(10), "5 doubled"), .Complete(_) => assert(false, "not done"));
  match(c.resume(i64(7)), .Yielded(_) => assert(false, "done"), .Complete(r) => assert(r == i64(12), "5 + 7"));
});
export(main);
```

```text
  ok       fn@...:5 [verify+] — 2 obligation(s) proved
  refuted  fn@...:13 [verify+]
    fn@...:13/assert: REFUTED  counter-example: __yo_resume1 = (...Complete #x4000000000000000)
    fn@...:13/assert~3: REFUTED  counter-example: ...
```

## Root cause

The page (PR #2501) was written when CV-1b was not yet merged; CV-1b (#2503) landed thirty seconds later and proves the clauses, and the page's unreachable `assert(false)` arms are refuted by a proved module's walk. S6a's flip makes `yo check` on a doc example prove its module, so the docs-checks job fails on those two blocks.

## Fix

The clause bullets in both GENERATORS pages, `FORMAL_VERIFICATION.md` (en/zh), the subset table rows and `.github/instructions/yo-design.instructions.md` say CV-1b's rule; the example's arms assert what the clauses prove (`r >= a`, `v == a * 2`); `pack/context.md` says "proved (CV-1b)". Verified by `scripts/check-docs.py --yo bin/yo-m5 --jobs 4` (rc 0).
