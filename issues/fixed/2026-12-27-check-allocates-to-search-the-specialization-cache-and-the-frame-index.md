# `yo check` allocates to search the specialization cache and the frame index

**Severity:** S3: a cost, no wrong answer.

**Fixed:** 2026-12-27, v0.2.95.

Found 2026-12-27 by lane check-cost, in a sampled profile of the allocation calls of `yo check src/main.yo` (one call in 9,973; 2,501 M calls in all, compiler `0c73f7650a`).

## Causes

| Where | Calls | What was copied |
| --- | --- | --- |
| `_find_specialization_cache` (`src/evaluator/calls/helper.yo`) | 127 M | the whole cache entry of the function, on each lookup: two lists and a string for each of its specializations |
| `_frame_index_refresh` (`src/env.yo`) | 113 M | the name of every variable of a frame, each time a copy of the frame is indexed |
| `_marker_name_of`, `_is_prelude_marker_trait` (`src/evaluator/trait-checking.yo`) | 111 M | the five marker names, and a list of all bindings of each name to read the last one |

## Fix

- The cache is searched in place. Only a specialization whose compile-time arguments match is copied.
- The index maps the hash of a name to a position. A reader compares the name at that position and follows the chain of equal hashes.
- `get_trait_type_from_env` and `bound_self_type` ask for the innermost binding (`find_variable_in_env`), which builds no list. `fnv1a64` no longer copies the string it reads.

The answers do not change. The measured effect is in the pull request.
