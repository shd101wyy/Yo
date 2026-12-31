# A module that fails is evaluated again for each file that imports it

**Severity:** S3 (the messages are right; a check of a project with one error can take ten times as long as one without)
**Filed:** 2026-12-28, found by random edits in markdown-yo (`plans/backlog/COMPILE_TIME.md` §5.6).
**Fixed:** 2026-12-28.

## Reproducer

In markdown-yo 0.0.40, line 9892 of `src/common/entities.yo`: write `usize(1)` as `u32(1)`. `yo check src` is still running
after 14 minutes of CPU time; without the error it takes 2.5. `entities.yo` has 10,000 lines, and most of the 54 files reach it.

```yo
// bad.yo; three files import it
width :: (fn() -> usize)(i32(1));
export(width);
```

`YO_DEBUG_WARM=1 yo check uses` prints `[warmload] MISS path=.../bad.yo` three times.

## Cause

`demand_load_module` (`src/module-manager.yo`) looks in the cache of evaluated modules, and only a module that evaluated without
an error is in it. `yo check <directory>` goes on after a file that fails, so every file that imports the module evaluated it
from the start, up to the same error.

## Fix

The error is kept beside the cache (`register_failed_module`, `src/evaluator/module-loader.yo`) and given to every later
import. It is not kept when the module saw the unfinished exports of another one (an import cycle: from another entry it can
succeed) or when the time limit of a test ended it. Any edited file, in `check --watch` and in the language server, clears it.

Test: `tests/cli-cases/a-failing-module-is-evaluated-once`.
