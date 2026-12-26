# The solver spawn does not quote its paths, so a solver or a temp dir with a space cannot run

**Severity:** S3 — a Z3 under a directory whose path contains a space never runs; no wrong verdict results. Since no command proves (PROOF_KERNEL K0), the spawn is reached by the verifier's tests under `YO_TEST_Z3=1`, not by a user's `yo check`.

**Status:** OPEN, seen on develop 7c281c71f9.

**Found:** 2026-11-26, by lane `dov-sd`, while moving the solver cache.

## Reproducer

A stand-in solver in a directory with a space, and a program at `tmp/fixme.yo` that calls the spawn:

```bash
mkdir -p "/tmp/with space"
printf '#!/bin/sh\necho unsat\n' > "/tmp/with space/z3"
chmod +x "/tmp/with space/z3"
```

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ run_z3_script } :: import("../src/verifier/z3.yo");
main :: (fn() -> unit)({
  binary := String.from("/tmp/with space/z3");
  script := String.from("(check-sat)\n");
  match(
    run_z3_script(&binary, &script),
    .Ok(out) => println(`ok ${out}`),
    .Err(e) => println(`err ${e}`)
  );
});
export(main);
```

It prints:

```text
err verify: z3 exited with status 127
sh: 1: /tmp/with: not found
```

## Root cause

`src/verifier/z3.yo` runs the solver through `system(3)` with the paths interpolated bare: `run_z3_script` builds `${binary} -smt2 ${script_path} > ${out_path} 2>&1`, and `_z3_run_version` builds `${binary} --version > ${out_path} 2>&1`. `sh` (and `cmd.exe` on Windows) split the command at the space. The script and output paths come from `temp_dir()`, which on Windows is under the user's profile.

## Fix direction

Quote every path in the two command lines. `cmd /c` strips the first and last quote of a command line that starts with one, so on Windows the whole command needs one more pair of quotes around it. A test needs a solver in a directory with a space (`YO_TEST_Z3=1`).
