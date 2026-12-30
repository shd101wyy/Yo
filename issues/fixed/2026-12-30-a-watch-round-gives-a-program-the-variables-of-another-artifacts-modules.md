# A round of `yo build --watch` gives a program the variables of a module that only another artifact imports

**Severity:** S3 (dead code and data in a development build; no release had it)

**Status:** fixed for v0.2.98, before the release that would have had it.

A build with two artifacts, of which only `other` imports `std/log`:

```yo ignore
exe :: build.executable(.{ name : "app", root : "./src/main.yo", emit_c_to : "out.c" });
other :: build.executable(.{ name : "other", root : "./src/other.yo", emit_c_to : "out2.c" });
```

The first round of the watch is right. After an edit of `main.yo` the C of `app` has `std/log`'s variable `_global_sink`,
its types and its start-up code, 180 lines that a clean build does not have:

```
FAIL a-variable-of-std-in-one-artifact 1: 1 files changed, rc 0
  the C differs in 180 lines
```

**Cause.** The watch evaluates the modules of std that any artifact of the last round used (`_hold_std`). The statements
that initialize a module's variables are recorded when it is evaluated (`g_module_level_init_exprs`), and codegen
writes all that are recorded. So each program of the next round got those of every module the watch held. The cases of
`tests/rebuild` had no artifact with a variable of std that another one lacks.

**Fix.** Every evaluated module but the prelude's sleeps until the program imports it (`mm_put_modules_to_sleep`,
`_wake_module`, `src/module-manager.yo`), as the modules of an image of std do.

**Test.** `tests/rebuild/a-variable-of-std-in-one-artifact` (`scripts/bootstrap/rebuild_gate.py`).
