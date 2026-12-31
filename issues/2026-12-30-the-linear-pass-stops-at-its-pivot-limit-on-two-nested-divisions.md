# `--report`: `q = t / 60`, then `q / 60` and `q % 60`, stops at the pivot limit; the same split written with subtractions is proved

**Severity:** S3 (the check stays and runs; the way most people write this split is not proved).

**Found:** 2026-12-30 by the proved-arm pilot (`scripts/eval/proved`, task `to-clock`), with the released v0.2.97. It is the only line of the pilot that stopped at a limit.

## Reproducer

```yo
Clock :: struct(hours : u32, minutes : u32, seconds : u32);
split_a :: (fn(total : u32, ensures(((r.hours * u32(3600)) + (r.minutes * u32(60)) + r.seconds) == total)) -> (r : Clock))({
  q := (total / u32(60));
  Clock(hours : (q / u32(60)), minutes : (q % u32(60)), seconds : (total % u32(60)))
});
split_b :: (fn(total : u32, ensures(((r.hours * u32(3600)) + (r.minutes * u32(60)) + r.seconds) == total)) -> (r : Clock))({
  rest := (total % u32(3600));
  Clock(hours : (total / u32(3600)), minutes : (rest / u32(60)), seconds : (rest % u32(60)))
});
split_c :: (fn(total : u32, ensures(((r.hours * u32(3600)) + (r.minutes * u32(60)) + r.seconds) == total)) -> (r : Clock))({
  q := (total / u32(60));
  h := (q / u32(60));
  Clock(hours : h, minutes : (q - (h * u32(60))), seconds : (total - (q * u32(60))))
});
export(split_a, split_b, split_c);
```

`yo check f.yo --report`, the lines of `ensures`:

```text
split_a: ensures: runs (no proof was found (limit: pivots))
split_b: ensures: runs (no proof was found (limit: pivots))
split_c: ensures: proved
```

In the task the signature has `ensures(r.minutes < u32(60))` and `ensures(r.seconds < u32(60))` before this clause. With them `split_b` is proved and `split_a` still is not.

## Cause

Not traced. Each `/` and `%` brings its own equation and bounds into the linear pass, so `q / 60` and `q % 60` are one division stated twice. Written as `split_c` does it, each
division is there once, and the proof is found.
