# A method search that registers an impl is remembered for the next epoch

**Severity:** S2
**Status:** fixed

`find_methods_from_generic_impls` (`src/evaluator/values/impl.yo`) remembers its answers for one trait-impl epoch. The search can itself register a pending impl, which moves the epoch. Found by reading, while the lane on the evaluator's cost looked for what else depends on the epoch.

## Root cause

1. `epoch := trait_impl_epoch()` is read before the search, say 7.
2. The search forces a pending impl: the epoch is 8. A nested search asks `_fmg_cache_get(..., 8)`, which clears the front cache and marks it as epoch 8.
3. The outer search ends and calls `_fmg_cache_put(..., 7, ...)`. The map behind is marked 7, so its entry is dropped by the next question. The front cache has no epoch of its own in `_fmg_cache_record_fast`: the answer goes into the cache marked 8.
4. The next question for the same receiver object, name and module in epoch 8 gets the answer found while the impl was not registered yet: a method of that impl is missing from it.

## Fix

`_fmg_cache_put` records nothing when the epoch moved during the search. The next question searches again.

No test: no program is known in which step 4 is asked before the epoch moves again. One was tried: a pending impl whose registration loads a module that holds a second impl of the searched method. The second impl is not visible from the caller, so both compilers answer alike. The other caches of this kind already compare the epoch before they record (`_gr_owned_drops`, `type_lacks_copy_for_flip`).
