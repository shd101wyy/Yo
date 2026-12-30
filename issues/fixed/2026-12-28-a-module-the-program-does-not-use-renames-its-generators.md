# A module the program does not use renames its generators

**Severity:** S3 (the C is right; it is another text, so a cache that is keyed by it misses, and the image of std cannot be compared)
**Filed:** 2026-12-28, found by comparing the C of `src/main.yo` with and without an image of std (`plans/backlog/COMPILE_TIME.md` §5).
**Fixed:** 2026-12-28, in the pull request that added the image.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ HashMap } :: import("std/collections/hash-map");
main :: (fn() -> unit)({
  mut(m) := HashMap(i32, i32).new();
  _ := m.insert(i32(1), i32(5));
  println(m.keys().cloned().collect(ArrayList(i32)).len());
});
export(main);
```

`yo compile main.yo --skip-c-compiler --emit-c-to a.c`, then the same with an import of a module that makes a `HashMap(u8, u16)` and is not used: the struct of the generator `gen@std:/collections/hash-map.yo:1625:5` (`keys`) and every type over it have other names.

## Cause

The id of a generator, of a coroutine and of a closure's capture struct is a hash of a key, without the numbers of its type variables. The key also spells the types it captures, and the id of an instance of a generic type ends in a count (`struct_collections__hash_map_HashMap_r7c2_n282`: the 282nd instance made at that place), so every instance made before counted.

Two names had the same fault for another count, the id of an expression: the hidden subject of a constant inside a pattern (`__yo_pat_s419192_0`), and the formatter of a template inside a clause (`__yo_tpl_419136`), which the message of a failed clause prints.

A closure in a clause that captures the result (`ensures(g_names.with({ raw : &raw.*, r : &r }(m) => ...))`) had it twice: the hidden name of the result (`__yo_contract_ret_419201`) is a field of the capture struct, so the struct's id changed with it, and so did the order of the fields, which was that of a hash map's keys. And the key of a capture struct names the function around the closure by its id, whose last six digits count how often that function was evaluated.

Two more were in the C of `src/main.yo` alone. A type variable was numbered by its order among all that the emitter had asked about, and it asks for names that never reach the C: the methods of an unresolved `ArrayList(Tuple(K, V))` had the variables of `HashMap` or their own, by which module was evaluated first. And the structs of the async state machines were sorted by what embeds what from the walk of a hash map, whose keys, the blocks' names before they are emitted, start with the module that asked first.

## Fix

`without_minted_numbers` (`src/utils.yo`) leaves these numbers out of what is hashed. Two keys that differ in them alone are told apart as before, by a suffix. The pattern's subject is now numbered in its function, as the other hidden locals are (`_counted_name_role_len`, `src/codegen/utils/index.yo`), and a clause's text has no digits after a name that the parser made (`without_minted_digits`). Captures stand in the order of their names without such digits (`in_unminted_order`), and the id of the capture struct is made from the names without them.

A name's type variables and evaluation counts are numbered within the name, and a name that is the same as an earlier one but for them gets its order among those behind it (`emitted_ids`). The state machines are walked in the order of the blocks (`emit_deferred_async_block_struct_definitions`).

Test: `tests/cli-cases/an-unused-module-leaves-the-c-unchanged` calls `keys()`, a function with such a pattern and such a clause, one with such a closure, and a future of `std/async`, and `tests/internal/stable-ids.test.yo` has the function.
