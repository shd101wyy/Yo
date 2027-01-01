# std against Rust's std: names aligned, shapes not (STD_RUST_ALIGNMENT)

**Status: BACKLOG, adopted 2026-11-25: the findings, class D, the S-0..S-6 / P-1..P-4 PR plan, and all six open questions (Q4-Q6 by the coordinator; Q1-Q3 answered by the maintainer the same day, §6).**
Source: Fable 5.2's audit of `std/` against Rust's std (VERDICTS-82), delivered 2026-11-25 on origin/develop `8da9761d1`. The
audit read signature dumps of the 110 non-test `std/` files outside `std/libc` and `std/sys` (the prelude, collections,
string, fmt, io, fs, path, env, time, sync, thread, process, net, error, hash and mem signature by signature, the rest by
exported names) and ran probes against a v0.2.79 + 40 commits binary whose std matches develop. Probe ids (`a1`..`d5`) below
name that probe set, kept with the audit and not in this repository; every claim a probe backs also holds on the tree.
Inputs: `VALUES_BY_DEFAULT.md` decisions 20, 39, 43, 49; [`REFERENCES_AND_ORIGINS`](REFERENCES_AND_ORIGINS.md) §3 and §8;
VERDICTS-70, -73, -74, -78; [`RUST_ADOPTION_CANDIDATES`](../archive/RUST_ADOPTION_CANDIDATES.md).

**Decided by the maintainer: `ArrayList` is not renamed to `Vec`** (a mathematical vector has a fixed size; this type grows).
It is recorded in class D (§4) and applied to the names that follow it (`Deque`, `PriorityQueue`).

**Progress.** S-0 (the compiler's Rust-name hints and the pack and docs class-D list) is the first PR. Its rider for v0.2.84 is built (branch `v0284/s0-as-str`): E0601 at a `&String` argument in a `&str` slot carries the repair `s.as_str()`, which `yo fix` applies (on the function-value and the method paths); the help on E0601 for a `"..."` literal at a `&String` slot (b1, b7) came with #2084 (`Command.new`'s `&String` slot is its cli-case), and a new cli-case pins it at a `HashMap(String, V)` lookup. S-1 is built (branch
`wip/v0281-s1`): §3.1's item modes and consuming receivers, with `Option.as_ref`/`as_mut` (the borrowing form the consuming
receivers need); row 12; `IterPair` deleted for `Tuple`. The callbacks stayed lent (`f : &mut Impl(FnMut(...))`, the iterator
consumers' `f : &mut F`, until PR P-5 and its follow-up): a closure that holds a reference is E0909 at any by-value slot (decision 38 A), so §3.1's by-value
`FnOnce` slot would reject `opt.inspect({ &mut seen }(v) => …)` and every closure reading a borrowed parameter. VERDICTS-93 confirms the lent slot for S-1; the by-value `FnOnce` slot is PR P-5, built 2026-12-22 on the v0.2.91 seed. Q3's rider (`FromIterator.Elem` → `Item`) is not taken: the
assoc-type registry is keyed by (type, label) without the trait, so an `Item` there would alias `IntoIterator.Item` on every
collection whose two element types differ (the reason `Elem` was chosen); it needs trait-keyed associated types first.
S-2 is built (branch `wip/v0281-s2`, on S-1): row 9's additions, each with a test (`Ordering` derives and methods;
`Ord.min`/`max` as provided trait methods; `Option.is_none_or`/`xor`/`insert`/`get_or_insert_with`, `Result.is_ok_and`/`is_err_and`;
`ArrayList.as_slice`/`concat`; the adapters `step_by`, `flatten`, `flat_map`, `find_map`, `reduce`,
`min_by_key`, `max_by_key`, `product` (with a new `One` trait, `sum`'s `Default` counterpart) and `partition`); `get_mut` on `ArrayList`,
`Deque`, `HashMap`, `BTreeMap` and `OrderedMap`, `first_mut`/`last_mut`/`front_mut`/`back_mut`; and
Q6's `Cell(T)` (`std/sync/cell`, Box-backed). `ArrayList.extend` takes any `IntoIterator` of `T` (an `ArrayList` argument is one, so no caller changed; the elements move one by one, where the list-only form was a `memcpy`). `flatten`/`flat_map` take `IntoIterator` items, so an iterator-returning closure (a `Range`) is rejected until
`issues/blanket-into-iter-is-not-an-intoiterator-impl.md` is fixed.
S-3 is built (branch `wip/v0281-s3`, on S-1): §3.5 for the collections (`iter()`/`iter_mut()` lend, `iter_raw()` is the raw
walk, `into_keys`/`into_values` consume, `keys`/`values`/`values_mut` lend; the `XIntoIter`/`XIter`/`XIterMut`/`XRawIter`
names), `keys_cloned`/`values_cloned`/`items_cloned` deleted, `MapEntry` → `Tuple` (`first_entry` → `first_key_value`),
and `Iterator.cloned()`/`copied()` (moved here from S-2). Two defects it worked around are filed:
`issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md` (the prelude spells
`Item := _RefTo(A)`) and `issues/2026-11-28-a-mut-reference-field-of-a-matched-tuple-is-rooted-in-the-arm-binding.md`.
S-4a is built (branch `wip/v0281-s4a`, on S-3): §3.7's collections, strings and sync rows (`find`/`rfind`, `push(r)`,
`items.join(sep)`/`concat` on `[String]` and `ArrayList(String)` (the tree has no auto-deref, so the list carries a forwarding
pair), `sort_by`/`sort_unstable_by` with an `Ordering`, `Condvar`/`notify_one`/`notify_all` (module `std/sync/condvar`),
`Once.call_once`, `OnceLock`, `recv -> Result(T, RecvError)` on `std/sync/channel`'s `Channel` and `Receiver`, the `HashSet`
set operations `-> Self`, `shrink_to_fit -> unit`, `replace_first`/`replace_all` deleted). `std/async/channel` keeps its own
`recv` shapes.
S-4b is built (branch `wip/v0281-s4b`, on S-1): §3.7's env, thread, fs and process rows (`env.var -> Result(String, VarError)` with
`VarError{NotPresent, NotUnicode}`, `set_var`, `remove_var`, `current_dir`, `set_current_dir`; `home_dir`/`config_dir`/`cache_dir -> Option(Path)`,
`temp_dir -> Path`; `available_parallelism`, `thread_id`, `cpu_id`; `Metadata.len()`, the `DirEntry` field `file_name`, `process.id()` and
`Child.id()` beside it). S-5 is built (branch `v0284/s5`; it builds with the v0.2.82 seed): §3.2 stage 1 — the read family's bodies are `str`'s and `String` forwards through `as_str()`; `Pattern` matches a `&str` haystack; `FromString`/`from_string` → `FromStr`/`from_str(s : &str)`; `parse_i64_radix_res`/`parse_u64_radix_res` → `i64.from_str_radix`/`u64.from_str_radix`; `chars`/`bytes`/`char_indices`/`lines` borrow (`StringChars(p)` and its siblings hold `&(str, p)`, `String.into_iter` is gone, and the `s.clone().chars()` sites became `s.chars()`); `str.bytes(i)` → `as_bytes()(i)`, with `as_bytes -> &[u8]` in the prelude and `[u8]`'s `Index(usize)` (a generic `[T]` impl is typed as its `T`: `issues/fixed/2026-12-02-a-generic-index-impl-on-a-slice-types-the-element-as-the-impls-type-parameter.md`). The `Option`-returning `parse_*` were already gone. P-2 has started: its census and the order of its groups are §5.1, and the string group is built (branch `v0285/p2-string`: `push_string` and `StringBuilder.write_string` deleted, `String`'s and `std/fmt`'s text parameters `&str`). P-1 is built in two PRs (v0.2.86): `Option(&T).cloned()`/`copied()` in the prelude (#2334), then the flip: `get`/`first`/`last` (`ArrayList`), `get`/`front`/`back` (`Deque`), the maps' `get` and `PriorityQueue.peek` and `Peekable.peek` return `Option(&T)`, the pair getters (`get_key_value`, `first_key_value`, `last_key_value`, `get_index`) a `Tuple(&K, &V)`, every `_cloned` getter is deleted (Q4), and the verifier models `xs.get(i).copied()`/`.cloned()`. The sweep was generated by a throwaway recorder binary (F1's method: a hook at method dispatch printed each evaluated getter call; `.get(i)` became `.get(i).copied()` and `.get_cloned(i)` `.get(i).cloned()`), 7,273 sites in 374 files; the sites no evaluation reached were rewritten by hand. P-1 end is built (v0.2.88): decision 20's `with(i, body)` is deleted from `ArrayList` and `Deque`; an element is written in place with `xs(i).f = v` or `xs(i).m()`, and held `&mut` with `xs.index_mut(i)` (`&mut xs(i)` is not a place a local borrow binds, E0927), which the 11 `src` sites and the tests now use; the accessor help names `r.index_mut(i)`. Filed with it: `issues/fixed/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md`, `issues/fixed/2026-12-08-a-tuple-of-references-spelled-with-self-is-conflated-with-the-same-tuple-over-an-impl-origin.md` (why the pair getters keep elided origins) and `issues/fixed/2026-12-08-an-impl-level-where-on-option-of-a-reference-is-not-checked-at-the-call.md`. P-4 row 14 is built (v0.2.88): `Error.source : (fn(self : &Self) -> Option(&Dyn(SelfTrait)))`, `AnyError :: Box(Dyn(Error))` (move-only; `Context` lends its cause and has no `derive(Clone)`), `root_cause(err : &Dyn(Error)) -> &Dyn(Error)` and `error_chain(&err.*)`, an `ErrorChain(p)` whose links are `&(Dyn(Error), p)` (a `for` source); the three `src` sites that cloned an `AnyError` (an overload trial's error list, the resolver's and the build scheduler's join results) borrow or move it. Filed with it: `issues/fixed/2026-12-11-a-method-call-through-a-copied-reference-roots-its-result-in-the-local.md` (why `ErrorChain.next` calls `_source_of`; fixed in v0.2.91), `issues/fixed/2026-12-11-a-dyn-reference-rewrapped-in-some-emits-a-dereference-of-the-fat-pointer.md` and `issues/fixed/2026-12-11-e0901-at-a-projection-call-in-a-reference-results-tail-does-not-name-the-lend.md`. P-4 row 13 is built (v0.2.91, branch `v0291/p4r13`; §3.9): `[u8]` implements `IndexMut(usize)`, `std/io`'s `Reader`/`Writer` are Rust's `Read`/`Write` over `&mut [u8]`/`&[u8]` with the provided `read_to_end`, `read_to_string`, `read_exact` and `write_all`, `BufRead` (`read_until`, `read_line`, `lines()`) is implemented by `BufReader`, and the concrete `write_str`/`write_string`/`write_bytes` are deleted for `write_all`; the spare-capacity view is not an API (`read_to_end` zeroes the room it lends, as Rust's does). Filed with it: `issues/fixed/2026-12-16-a-reborrow-bound-in-an-async-trait-default-is-e0911-at-its-own-borrow.md`. P-4 row 8 is built (v0.2.91, branch `v0291/p4r8`): `HashMap.entry(self : &mut Self, key : K) -> HashMapEntry(K, V, self)` is a value holding the map's `&mut` loan, with `key -> &K`, the consuming `or_insert(v)`, `or_insert_with(f)` and `or_default()` returning `&mut(V, p)` with the map's origin, and `and_modify(f)` returning the entry (both callbacks lent as `&mut Impl(FnMut(...))`, VERDICTS-28 Q1, until P-5); the closure form `m.entry(k, e => …)` and the interim `get_or_insert`/`get_or_insert_with`/`update_with` are deleted, along with the closure entry's `is_occupied`/`is_vacant`/`value`/`remove`. Its blocker is fixed with it (`issues/fixed/2026-12-07-a-consumed-holder-cannot-return-a-reference-with-its-origin.md`): a generic constructor's holder (`mk(m : &mut S(V)) -> H(V, m)`) froze nothing, and a destructured holder's reference field (`{ _map, _key } := self`) was a local. P-3's slice half is built (v0.2.91, branch `v0291/slices`; §3.5): `[T]`'s borrowing `Chunks(T, p)` / `Windows(T, p)` iterators (Rust's `slice::Chunks`/`slice::Windows`, `Item : &([T], p)`, nothing copied, the iterator freezes the source), `&s(a .. b)` / `&s(a ..= b)` range views (`Index(Range(usize))` / `Index(RangeInclusive(usize))` with `Output : [T]`, `str`'s clamping policy), and `ArrayList.extend_from_slice(&[T])` for `extend_cloned(&ArrayList)`; the two open `[T]` generic-impl bugs it needed are fixed (`issues/fixed/2026-12-02-a-generic-index-impl-on-a-slice-types-the-element-as-the-impls-type-parameter.md`, `issues/fixed/2026-11-11-a-generic-blanket-impl-does-not-overlap-an-impl-on-an-array-or-slice.md`). `to_owned` on `[T]` and the `slice`/`slice_copy*` deletion park behind the seed (`SEED_VERSION_AUTOMATION.md`, 2026-12-19 row). P-3's views are built too (v0.2.91, branch `v0291/strings`): §3.2 stage 2 — `trim*` and `strip_prefix`/`strip_suffix` return `&str` views of the string, `split_once -> Option(Tuple(&str, &str))`, and `split`/`splitn`/`rsplit`/`split_whitespace` are lazy iterators of views (`StringSplit`/`StringSplitN`/`StringRSplit`/`StringSplitWhitespace` hold `&(str, p)`; each piece is rooted at the string, never at the iterator, through the module-level `_str_view`), `Pattern.split_of` and `String._split_impl` are gone, and the call sites in `src`/`std`/`tests` were swept (commit `98c2754cd9`, 74 files, plus the std module's own and the develop-side sites the merge brought in). `collect(ArrayList(&str))` is built too (v0.2.91, branch `v0291/strings-collect`): N2c's C1 opens `ArrayList` over an origin-carrying element (decision `REFERENCES_AND_ORIGINS.N2c-arraylist`), so `s.split(",").collect(ArrayList(&str))`, `lines()`, `split_whitespace()`, `splitn` and `rsplit` collect into a list of views that borrows the string (`tests/string/collect-views.test.yo`; the E0911/E0912 rows `tests/origins/unsound/strings-collect-*.yo`). Filed with it: `issues/fixed/2026-12-21-an-element-of-non-static-str-references-passed-bare-to-a-generic-ref-slot-emits-invalid-c.md` (`println(parts(i))`; `println(&parts(i))` compiles) and `issues/fixed/2026-12-21-a-holder-spelling-static-in-a-type-argument-under-a-named-reference-is-judged-static.md` (walking an `ArrayList(&(str, static))`). Filed with the views: the study's §5 bugs 2 (`issues/fixed/2026-12-18-a-local-copied-from-a-str-field-roots-its-origin-at-the-local.md`, open), 3 (`issues/2026-12-18-a-closure-returning-a-str-view-into-a-generic-fn-binder-binds-b-to-unsized-str.md`, open; the first patch attempt was reverted — see its status) and 4 (`issues/fixed/2026-12-18-a-generic-iterator-impl-spelling-its-associated-type-with-assign-is-accepted-at-the-impl.md`, open), and the identity-closure E0912 (`issues/2026-12-19-an-identity-closure-over-a-str-view-at-a-bare-type-binder-is-rejected-e0912-while-the-named-function-passes.md`). P-5 is with the closures lane (P4-1), no N2 needed. L-1 is built as [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md) E-1 (v0.2.83): the `try(expr)` builtin, E0934 and E0935.

## 1. Headline

- The 2026-09 audit fixed names (D9–D18) and they have held: `push`/`pop`/`insert`/`remove`/`len`/`is_empty`/`contains_key`/`with_capacity`/`retain`/`dedup`/`swap_remove`/`split_off`/`truncate`, the `checked_`/`wrapping_`/`saturating_`/`overflowing_` integer families, `Rc`/`Arc`/`Weak` (`new`, `clone`, `downgrade`, `upgrade`, `get_mut`, `make_mut`, `try_unwrap`), `mem.replace`/`take`/`swap`, `Hasher`, `Duration`/`Instant`/`SystemTime`, `Command`/`Child`/`ExitStatus`/`Output`, `TcpListener`/`TcpStream`/`UdpSocket`, `OpenOptions` and the `fs` verbs are Rust's names. I found few plain renames left (§2 rows 9–11).
- What a Rust-trained model trips on today is the **shape std took while references could not be returned or stored** (decisions 20 and 39): closures receive `&T`, getters copy, `iter()` yields raw pointers, `keys()`/`chars()` consume, text is `&String`, and `str` has four methods. Decision 43 and N3 already say these become Rust's shapes; std has not followed. Every one of the proposals in rows 1–5 type-checks on today's binary as user code (probes a2, a3, d1, d5; a2, a3, d1 and d5 also compile and run).
- **No std proposal below needs a seed split**: each changes `std/` and its `src/` callers in one PR, and the seed builds that tree with `--std-path ./std`. The compiler item is separate: Q1's `try` builtin (§6) needs a seed split; the hint table (§3.6) is diagnostics only and needs none. `src/` names the std methods this plan touches in three places: the `for` desugar (`into_iter`, unchanged), the template lowering (`push_str`, unchanged) and the verifier's model of `get`/`get_cloned` (`src/verifier/vc.yo:5251`, changed with §3.4); `types/flowability.yo`'s help text also spells `xs.get(i)`.

## 2. Findings, ranked by frequency of use × surprise

Counts are `git grep` call sites on develop (`src` / `std` non-test / `tests`).

| # | Class | API | Yo today (probe) | Rust | Proposal | Cost; seed |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | C | closure parameters of `Option`/`Result`/`Iterator` combinators | every closure gets `&T`: `x.map(a => (a * i32(2)))` is E0926 (a1), and `yo-design`'s own example is that line. `Option.map` borrows `self`, `Result.map` consumes it. Over a borrowed walk the item is `&&T` (`x.*.*`, a5c) | `map`, `and_then`, `map_err`, `unwrap_or_else`, `for_each`, `fold`, `any`, `all`, `position`, `filter_map` take the item by value; `filter`, `find`, `take_while`, `skip_while`, `inspect` take `&Item` | §3.1 | `.map(` 7/8/41, `.fold(` 4/0/13, `.for_each(` 2/4/21, `.and_then(` 1/0/8, the rest ≤ 6 each: about 25 `src`, 40 `std`, 250 test sites. One PR, no split |
| 2 | B then C | `str` has no read API | `"a,b".split(",")`, `.trim()`, `.contains()`, `.starts_with()`, `.chars()`, `.is_empty()`, `.parse(T)`, `.to_owned()` are E0610 on a literal and on a `&str` parameter (b2, c1–c8); beyond `len`, `ptr`, `bytes(i)`, the comparisons and `to_string` it has nothing. `String` has them all | they are `str`'s; `String` reaches them by coercion | §3.2 | stage 1 moves bodies, adds about 35 delegates; no caller changes. Needs `as_str` (S3b-`str` PR E, landed in v0.2.83), so the seed that carries it |
| 3 | C | text parameters | 290 `&String` parameters in std against 84 `&str`. `Path.new("/tmp")`, `Command.new("ls").arg("-l")`, `u.push_str(&t)` are E0601 (c17, b7, c21: `Expected: "String"`, `Given: "comptime_str"`, no help line), and so is `takes(&s)` at a `&str` slot (a6). `m.get("a")` on a `HashMap(String, V)` is E0601 (b1) | `&str`; `Borrow<Q>` on map lookups; `AsRef<Path>` in `fs` | §3.3 | 290 signatures and their callers; a census sweep. Post-VBD. No split |
| 4 | C | element getters | `xs.get(i) -> Option(T)` copies: E0901 on any non-`Copy` element (a4), so `src/` calls `get_cloned` 5,652 times. Same in `first`/`last`, `HashMap.get`, `Deque.front`/`back`/`get`, `BTreeMap.get`, `PriorityQueue.peek`, each with a `_cloned` twin. No `get_mut` (c31) | `get -> Option<&T>`, `get_mut`, `.cloned()`, `.copied()` | §3.4 (decision 43 already says so: VBD line 9068) | `.get_cloned(` 5,652/50/392 (textual rewrite); `.get(` 1,728/127/748 (typed rewrite). Post-VBD. `vc.yo:5251` in the same PR |
| 5 | C | borrowing iteration | `xs.iter()` yields `*T` and is rejected in safe code with an uncoded error (c32); the reference cursor exists only as `(&xs).into_iter()`. `m.keys()`, `m.values()`, `s.chars()`, `s.bytes()`, `s.lines()`, `xs.chunks(n)`, `xs.windows(n)` take `self` by value (a8, a9: E0901); `src/` writes `s.clone().chars()` 30 times | `iter`/`iter_mut`/`keys`/`values`/`values_mut`/`chars` borrow; `into_iter`/`into_keys`/`into_values` consume | §3.5 | `.iter()` 2/13/22, `.keys()`+`.values()` 6/2/15, `.keys_cloned()` 44/3/2, `.chars()` 35/8/62. One PR for collections, strings with row 2 |
| 6 | lang | error propagation | no `?`, no `try`; every propagation is a four-line `match` | `?` | Q1 | a builtin: seed split |
| 7 | B | first-line failures | `Vec` → E0401 "did you mean `Rc`?" (d3). `import("std/collections")` → uncoded "Module not found" (d2). `f64(2.0).sqrt()` → E0610 until `import("std/math")` (c14). `assert`, `String`, `println` each need an import | prelude + `use std::collections::HashMap` | a Rust-name hint table in the compiler (§3.6); barrel `index.yo` modules (Q2, PR S-6); explicit imports stay (Q3) | the table is compiler-only, no split; S-6 is additive std |
| 8 | C | `HashMap.entry` | `m.entry(k, e => { e.and_modify(n => …); e.or_insert(&v); })`; `m.entry(k).or_insert(v)` is E0603 (c30); `or_insert(&V) -> V` returns a clone | `entry(k).or_insert(v) -> &mut V`, `or_insert_with`, `or_default`, `and_modify` | `Entry(K, V, p)` as a value, built as `HashMapEntry(K, V, p)` (v0.2.91); the closure form and `get_or_insert`/`get_or_insert_with`/`update_with` deleted | `.entry(` 1/2/24 |
| 9 | B | small missing pieces | `Ordering` has no `Eq`: `a.cmp(&b) == .Less` fails (c16). No `Ord.max`/`min` (c10; `clamp` exists). No `Option.as_ref`/`as_mut`/`is_none_or`/`xor`/`insert`/`get_or_insert_with`, no `Result.is_ok_and`/`is_err_and`. No `xs.join(sep)`/`concat` (b6), `as_slice` (c25), `extend` over an iterable (c28), `first_mut`/`last_mut`. `RUST_ADOPTION_CANDIDATES` S1's adapter list is still absent (`flat_map`, `min_by_key`, `max_by_key`, `product`, `partition`, `find_map`, `reduce`, `step_by`, `flatten`), with `cloned`/`copied` | present | add them (§4, PR S-2); `derive(Ordering, Eq, Ord, Hash)` plus `is_lt`/`is_le`/`is_gt`/`is_ge`/`is_eq`/`is_ne`/`reverse`/`then`/`then_with`; `min`/`max`/`clamp` as provided methods of `Ord` | additive |
| 10 | A | tuples, not pair structs | `enumerate`/`zip`/`char_indices`/`Option.zip`/`env.vars` yield `IterPair(A, B)` (`_0`, `_1`); owned map iteration, `get_key_value`, `pop_first`, `remove_entry` yield `MapEntry(K, V)`, while `for(&m, (k, v) => …)` yields a `Tuple` | `(A, B)` everywhere | `Tuple(A, B)`; delete `IterPair` and `MapEntry`; `first_entry`/`last_entry` → `first_key_value`/`last_key_value` | `IterPair` 1/37/4, `MapEntry` 27/113/30 |
| 11 | A | plain renames and signature fixes | see §3.7 | | | about 250 `src` sites in 90 files, mechanical |
| 12 | C | conversions | `From.from(value : &Source)`, `Into.into(self : &Self, T)`, `TryFrom`/`TryInto` likewise; `FromIterator.from_iter_add(acc, item : &Elem)` clones every collected item | by value | by value (d5 runs); `from_iter_add(acc : Self, item : Self.Elem)` | no `From` impl outside the prelude's numeric ones; `.into(` 0/1/3. Rides PR S-1 |
| 13 | A/C | `std/io` traits | `Reader`/`Writer` with `read(buf : *u8, size : usize, io)`; `BufReader.read_line -> Option(String)`; no `read_to_end`/`read_exact`/`write_all` as provided methods; `TcpStream.write_str`/`write_string`/`write_bytes` | `Read`/`Write`/`BufRead`/`Seek` over `&mut [u8]`/`&[u8]` | `Read.read(self, buf : &mut [u8], io)`, `Write.write(self, buf : &[u8], io)`, provided `read_to_end`, `read_to_string`, `read_exact`, `write_all`; `BufRead.read_line(self, buf : &mut String, io) -> usize`, `lines()` | `Reader`/`Writer` 3/75/65; with IO-1c, post-VBD |
| 14 | C | `Error.source` | `-> Option(Box(Dyn(Error, Clone)))`, a clone per step; `AnyError` carries an interim `Clone` bound | `Option<&(dyn Error + 'static)>` | `source : (fn(self : &Self) -> Option(&Dyn(Error)))`; drop `Clone` from `AnyError` | post-VBD; needs `Option(&Dyn(...))` results |
| 15 | C | `Stream` combinators | an inherent blanket impl over `S <: Stream` (`std/async/stream.yo`) defines `map`, `filter`, `take`, … beside `Iterator`'s; a type that is both makes `.map` ambiguous at the call (E0616) | `StreamExt` (the `futures` crate) | §3.8 (added 2026-12-10, GCM-3) | `std/async/stream.yo` and its callers; no release |

## 3. The proposals

### 3.1 Closures take what Rust's take (row 1)

```yo ignore
// Option(T). Result(T, E) the same way: map, map_err, and_then, or_else, unwrap_or_else, map_or, map_or_else.
map : (fn(generic(B : Type), self : Self, f : Impl(FnOnce(a : T) -> B)) -> Option(B))
and_then : (fn(generic(B : Type), self : Self, f : Impl(FnOnce(a : T) -> Option(B))) -> Option(B))
is_some_and : (fn(self : Self, f : Impl(FnOnce(a : T) -> bool)) -> bool)
filter : (fn(self : Self, predicate : Impl(FnOnce(a : &T) -> bool)) -> Option(T)) // &T, as Rust
as_ref : (fn(self : &Self) -> Option(&T))
as_mut : (fn(self : &mut Self) -> Option(&mut T))
// on Option(&T): copied (T <: Copy), cloned (T <: Clone)
// Iterator: by value in map, for_each, fold (acc and item), any, all, position, filter_map;
// &A stays in filter, find, take_while, skip_while, inspect, and in retain / sort_by_key.
map : (fn(generic(A : Type, B : Type, F : Type), self : Self, f : F, where(Self <: Iterator(Item := A), F <: (FnMut(item : A) -> B))) -> IterMap(Self, B, F))
```

- Receivers consume (`unwrap` already does); `opt.as_ref().map(…)` is the borrowed form, as in Rust.
- **The callback is taken by value: `f : Impl(FnOnce(...))`** (PR P-5; VERDICTS-93 §4.4). It runs at most once, so a closure may move a capture out, a named closure is passed `g`, and the result of `opt.as_ref().filter(…)` borrows the option alone. A closure that holds a reference fills the slot since P4-1 (v0.2.91, `BORROW_CHECKER_COMPLETENESS.md` §7); from S-1 (v0.2.81) until P-5 the callback was lent, `&mut Impl(FnMut(...))`, because it could not (E0909).
- **A reference to a closure is not a closure:** `&mut g` at a by-value callable slot is E0914. At the last use of `g` it says "pass `g`", which `yo fix` applies; anywhere else (a later use, a loop, a parameter) moving `g` would only become E0901, so it carries no repair and names the closure that calls `g`, `{ &mut g }(v) => g.*(v)`. Rust's `&mut F: FnMut` has no counterpart.
- After this, `xs.iter().map(x => (x.* * i32(2)))` is Rust's `|x| *x * 2`, and `.filter(x => (x.*.* > i32(1)))` is Rust's `|x| **x > 1`. The double star stops being a Yo oddity and becomes the one a model already knows.
- To file (S3, diagnostics): a type error inside an adapter's closure is reported as E0610 `No method "collect" on IterMap(…)` (a5; the real error is `x.* * i32(2)` at `x : &&i32`).

### 3.2 The read API lives on `str` (row 2)

- **Stage 1 (B).** Move the bodies of the read-only family from `String` to `str`, with today's return types, and give `String` a one-line delegate for each (VERDICTS-73 §7 leaves "which methods move" to a per-family decision; this is the decision for the whole family): `len is_empty is_ascii is_char_boundary contains starts_with ends_with find rfind split splitn rsplit split_once split_whitespace lines chars bytes char_indices trim trim_start trim_end trim_matches trim_start_matches trim_end_matches strip_prefix strip_suffix replace replacen to_uppercase to_lowercase to_ascii_uppercase to_ascii_lowercase eq_ignore_ascii_case repeat parse to_owned as_bytes`. `String.as_str()` landed with S3b-`str` PR E (VERDICTS-74; v0.2.83, with `impl(String, Deref(Target : str))` and the `String` range as a `str` place); `as_bytes() -> &[u8]` is added here.
- In the same PR: `FromString`/`from_string(s : &String)` → `FromStr`/`from_str(s : &str)` (the doc comment's reason, "there is no conversion from `String` to `str`", ends with PR E); `str.bytes(i)` → `as_bytes()(i)` (4/16/3 uses), which frees `bytes()` for the iterator; the `Option`-returning `parse_i32`/`parse_i64`/`parse_u32`/`parse_u64`/`parse_f64`/`parse_bool` are deleted for `parse(T)` (78 `src` sites; D12 kept them "one release" in September) and `parse_i64_radix_res` becomes `i64.from_str_radix(s, radix)`; `chars`/`bytes`/`char_indices`/`lines` take `self : &Self` and hold `&(str, p)`.
- **Stage 2 (C), post-VBD.** `trim*`, `strip_prefix`/`strip_suffix` return `&str`; `split_once -> Option(Tuple(&str, &str))`; `split`/`lines`/`split_whitespace` become lazy iterators of `&str`. It waits for N2's collections of references: without `ArrayList(&str)` the most common Rust line, `s.split(',').collect::<Vec<&str>>()`, has no spelling, and an iterator-returning `split` would be worse than today's list. See Q5.

### 3.3 Text parameters are `&str` (row 3)

- A read-only text parameter is `s : &str`. A caller holding a `String` writes `s.as_str()`; a literal fits as it is, and stops allocating (`Path.new("/tmp")` builds a `String` from a template today).
- **No generic `AsRef(str)` bound on ordinary text parameters.** It would recover Rust's coercion, but it turns 290 checked bodies into deferred generic ones, which no std gate evaluates (`issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md`). Instead E0601 at a `&String` argument in a `&str` slot gets a structured repair, "write `s.as_str()`", which `yo fix` applies. This is the Yo-specific shape of Rust's `&String`→`&str` coercion: one diagnostic, one mechanical repair.
- `push_string(&String)` is deleted for `push_str(other.as_str())` (1,274 `src` sites, textual), in the same sweep.
- Generic bounds stay where Rust itself is generic: `Pattern` (as today); the lookup key of `HashMap`/`HashSet`/`BTreeMap` `get`/`get_mut`/`contains_key`/`remove`, built as **`Equivalent(K)`** (`Comparable(K)` for `BTreeMap`) with the identity impl and `impl(str, Equivalent(String))` (`issues/fixed/hashmap-lookup-by-borrowed-key-form.md`, option 3; option 2's `Borrow(Q)`, adopted here first, needs a result-typed dispatch Yo does not have: `issues/2026-12-07-a-comptime-selector-parameter-does-not-pick-a-blanket-impl.md`. `ArrayList(T)`'s `[T]` lookup waits for a `Hash` on `ArrayList`); and **`ToPath`** for path parameters (VERDICTS-102): `generic(P : ?Sized), path : &P, where(P <: ToPath)`, with `ToPath :: trait(to_path : (fn(self : &Self) -> Path))` implemented by `str`, `String` and `Path`. `Path` is a parsed struct (`_prefix`, `_segments`), so no `&Path` can be lent from a `&str` (E0912) and the conversion allocates: the method is `to_path` (Rust's `to_path_buf`) and the trait is named for it, as `ToString` and `ToSocketAddrs` are; this plan's first name, `AsPath`, would promise `AsRef`'s free view. The owned result costs nothing: an fs function owns the path across its future (today's `path.clone()`) and `join`/`push` own its segments. A generic path function is a one-expression facade over a non-generic worker that takes the `Path` (`read_to_string(path, io)` is `_read_to_string(path.to_path(), io)`), so the only body no std gate evaluates before an instantiation is that expression, and `tests/fs/to-path.test.yo` instantiates each. It deletes the 36 `_str`/`_cstr` twins in `std/fs` (`open_str`, `read_to_string_str`, `exists_str`, …) and the `where(P <: Display)` parameters that stand in for it today (`Path.join`, `Path.push`), which accept any printable value. The comparisons (`starts_with`, `ends_with`, `strip_prefix`, `relative_to`) keep `&Path`: they only read, and a conversion would clone a `Path` argument to compare it.

### 3.4 Getters lend (row 4)

```yo ignore
get : (fn(self : &Self, index : usize) -> Option(&T)) // ArrayList, Deque; first, last, front, back, peek likewise
get_mut : (fn(self : &mut Self, index : usize) -> Option(&mut T)) // plus first_mut, last_mut, front_mut, back_mut
get : (fn(generic(Q : ?Sized), self : &Self, key : &Q, where(K <: Borrow(Q), Q <: (Hash, Eq(Q)))) -> Option(&V)) // maps; get_mut likewise
get_key_value : (fn(…) -> Option(Tuple(&K, &V)))
```

- `get_cloned`, `first_cloned`, `last_cloned`, `front_cloned`, `back_cloned`, `peek_cloned`, `get_key_value_cloned`, `get_index_cloned`, `first_entry_cloned`, `last_entry_cloned`, and decision 20's `with(i, body)` are deleted: `xs.get(i).cloned()`, `xs(i).clone()`, `xs.get_mut(i)`. Probe a3 is `get_ref` written in user code today.
- `get_mut`, `first_mut`, `last_mut` are additive and land early (PR S-2); the flip of `get` is the sweep.

### 3.5 `iter()` lends, `into_*` consumes (row 5)

```yo ignore
iter : (fn(self : &Self) -> ArrayListIter(T, self)) // today's ArrayListCursor; d1 is this as a free function
iter_mut : (fn(self : &mut Self) -> ArrayListIterMut(T, self)) // today's ArrayListCursorMut
// maps: iter -> Tuple(&K, &V), iter_mut -> Tuple(&K, &mut V), keys, values, values_mut borrow;
// into_keys(self), into_values(self) are today's keys()/values(). Sets: iter. Deque: iter, iter_mut.
```

- Type names follow Rust's: `XIntoIter` (owning, today's `XIter`), `XIter`, `XIterMut`. The raw walk becomes `iter_raw() -> XRawIter(T)`, for unsafe-capable files only; yo-design's naming table row "pointer iterator: `iter()`" is replaced.
- `keys_cloned`/`values_cloned`/`items_cloned` are deleted for `m.keys().cloned().collect(ArrayList(K))` (49 `src` sites).
- `chunks`/`windows` move to `[T]` as borrowing iterators of `&[T]` once a `[T]` range is a place (S3b-`str` PR B's rider); `slice(start, end) -> Result` and `slice_copy*` are deleted for `xs(a .. b).to_owned()`, and `extend_cloned(&ArrayList)` becomes `extend_from_slice(&[T])`.

  **As built (v0.2.91, branch `v0291/slices`):** `[T]` gained the range views (`Index(Range(usize))` / `Index(RangeInclusive(usize))`, `Output : [T]`, `str`'s clamping policy) and the borrowing `Chunks(T, p)` / `Windows(T, p)` iterators (`Item : &([T], p)`, each piece a `&[T]` view, the iterator freezes the source; the deleted `ArrayListChunks`/`ArrayListWindows` copied because Yo then had no slice views), and `extend_from_slice(&[T])` replaced `extend_cloned(&ArrayList)` at its callers. **As built (v0.2.93, branch `v0293/slices`, seed v0.2.91):** `[T]` has `to_owned` and, for every `T`, the element `Index(usize)` / `IndexMut(usize)` that only `[u8]` had; `ArrayList(T)` and `Array(T, N)` have the two range impls (`Output : [T]`); `slice` and `slice_copy*` are deleted, and with them the evaluator's rewrite of `xs(a .. b)` into a copy.

### 3.6 The Rust-name table (row 7)

One table in the compiler, read by E0401, E0610 and the module-not-found path, and printed in the pack (class D is its source):

| A model writes | Help |
| --- | --- |
| `Vec`, `vec![…]`, `VecDeque`, `BinaryHeap`, `PathBuf`, `char`, `MutexGuard` | `ArrayList` (`std/collections/array-list`), `ArrayList(T).from([…])`, `Deque`, `PriorityQueue`, `Path`, `rune`, `m.with_lock(v => …)` |

`Cell` is a Yo name since S-2 (`std/sync/cell`, `T <: Copy`), so it is not in the table: an unimported `Cell` gets the import line from E0401's generic path.
| `import("std/collections")` and any std directory without an `index.yo` | the directory's modules, listed (the five directories of Q2 gain an `index.yo` in S-6) |
| `x.sqrt()` and the other float methods; `assert`, `panic`, `println`, `String` unbound | the import line (Q3: no extended prelude, the hint names the import) |
| `f(&s)` at a `&str` slot; `s.len()` through a handle | `s.as_str()`; `.*` (E0623, decided) |

### 3.7 Renames and signature fixes (row 11, class A)

| Today | Becomes | Sites (`src`/`std`/`tests`) |
| --- | --- | --- |
| `String.index_of`, `last_index_of` | `find`, `rfind` (c19); `ArrayList.index_of` stays, and gains `iter().position(…)` | ≤ 88/24/101 (shared with lists) |
| `String.push_rune(r)`; `sep.join(&items)` | `push(r)`; `items.join(sep)` on `[String]`, with `concat` | 2/1/3; ≤ 69/0/14 |
| `sort_by(less : (a, b) -> bool)`, `sort_unstable_by` | `sort_by(compare : (a, b) -> Ordering)` (b5 is E0601 today) | 0/2/5 |
| `env.get(k) -> Option(String)`, `env.set`, `env.remove`, `cwd()`, `chdir(p)`; `home_dir`/`config_dir`/`cache_dir -> Option(String)`, `temp_dir -> String` | `env.var(k) -> Result(String, VarError)`, `set_var`, `remove_var`, `current_dir()`, `set_current_dir(p)`; the four return `Path` | 62/16/128 |
| `get_hardware_threads()`, `get_thread_id()`, `get_cpu_id()` (the `get_` prefix D2 bans) | `available_parallelism()`, `thread_id()`, `cpu_id()` | 18/12/11 |
| `Cond`, `signal`, `broadcast`; `Once.call`; `OnceCell` (the atomic one) | `Condvar`, `notify_one`, `notify_all`; `call_once`; `OnceLock` | 10/33/39 |
| `Channel.recv -> Option(T)` but `Receiver.recv -> Result(T, TryRecvError)` (whose `.Empty` a blocking `recv` never returns) | both `recv -> Result(T, RecvError)`; `try_recv` keeps `TryRecvError`; `send -> Result(unit, T)` stays (the value comes back, which is what `SendError<T>` is for) | 0/7/67 |
| `HashSet.union`/`intersection`/`difference`/`symmetric_difference -> Result(Self, HashSetError)`; `ArrayList.shrink_to_fit -> Result` | `-> Self`; `-> unit` (D9: an allocation failure panics) | few |
| `replace_first`, `replace_all` ("deprecated aliases still exported") | deleted (`replacen(p, to, 1)`, `replace`) | few |
| `Metadata.size()`, the `DirEntry` field `name`, `process.pid()` | `len()`, the field `file_name` (a field, as its siblings are), `process.id()` (and `Child.id()` beside it) | few |

### 3.8 `Stream`'s combinators live on `StreamExt` (row 15)

Filed 2026-12-10 by GCM-3 (`plans/reference/GENERIC_CONTRACT_MODEL.md`, "The error"); no release.
`Stream`'s combinators are an inherent blanket impl over `S <: Stream`, and `Iterator`'s are another
that defines the same names. The coherence rule for inherent blanket impls was narrowed for them
(the Fable consult `BLANKET_IMPL_BOUNDS` §3, amended 2026-12-10): two such impls over unrelated bounds may share
a member, and a receiver that meets both is an error at the call. Moving the combinators to a
`StreamExt` trait with one blanket trait impl (`impl(generic(S : Type), where(S <: Stream), S,
StreamExt(...))`), as in Rust, gives the trait member a qualified form, `(S <: StreamExt).map(s, f)`,
and would let rule (a) return to registration-time coherence: no two inherent blanket impls would
define one member.

### 3.9 Row 13 as built: `Read`, `Write`, `BufRead` over slices (P-4, v0.2.91)

The doc named the traits and their methods; the shapes not named are Rust's, and the choices are these:

- `[u8]` implements `IndexMut(usize)` beside its `Index(usize)`, so a safe `read` writes `buf(i) = b`. It is `[u8]`'s
  alone, as `Index` is: a generic `[T]` impl used to type the element as the impl's `T`
  (`issues/fixed/2026-12-02-a-generic-index-impl-on-a-slice-types-the-element-as-the-impls-type-parameter.md`,
  fixed in v0.2.91: a generic impl on `[T]` now specializes to the receiver's element type).
- `Read.read(self : &Self, buf : &mut [u8], io)`, `Write.write(self : &Self, buf : &[u8], io)`; the receivers stay
  `&Self`, as the traits they replace had them (every implementor keeps its state in a `Box`).
- Provided, Rust's shapes: `read_to_end(buf : &mut ArrayList(u8)) -> usize` and `read_to_string(buf : &mut String) ->
  usize` append and resolve to the count appended (malformed UTF-8 is `InvalidData` and leaves `buf` unchanged);
  `read_exact(buf : &mut [u8]) -> unit` (`UnexpectedEof`); `write_all(buf : &[u8]) -> unit` (`WriteZero`).
- `BufRead` (implemented by `BufReader(R)`): `read_until(byte, buf : &mut ArrayList(u8)) -> usize` is the required
  primitive; `read_line(buf : &mut String) -> usize` keeps the line ending, as Rust's does; `lines(self) -> Lines(Self)`
  is a `Stream` of `Result(String, IoError)` without the `\n`/`\r\n` (Rust's `fill_buf`/`consume` are not members:
  a future cannot yet return a borrow of its reader's buffer).
- The spare-capacity prerequisite is met without a new list API: `read_to_end` zeroes the room it lends `read`
  (`resize_with_byte`) and cuts the length back to the bytes read, which is Rust's `default_read_to_end` (it
  initializes the spare capacity before `read` sees it, because a `&mut [u8]` must be initialized). An uninitialized
  `&mut [T]` view (`spare_capacity_mut`) would let safe code read uninitialized memory, and Rust's
  `&mut [MaybeUninit<T>]` would need a cast back to `&mut [u8]` for `read`; neither is added. The token-gated
  `spare_capacity`/`assume_init` pair stays for unsafe code.
- `write_str`/`write_string`/`write_bytes` are deleted on `File`, `TcpStream`, `UnixStream`, `TlsStream`,
  `ChildStdin`, `BufWriter` and the HTTP client's transport (which now implements `Read` and `Write`); a caller
  writes `w.write_all(s.as_bytes(), io)`, with `String.as_bytes -> &[u8]` added (Rust's). `BufReader.read_exact(n)`
  is the provided `read_exact(&mut [u8])`. `BufReader`'s fill moves its buffer into the task for the read and back:
  a `&mut` of the box's field may not cross the read's suspension (E0909).
- It needs a seed that carries 24f339687 (v0.2.90 or later). The v0.2.89 seed stores a borrowed slice that an
  `io.async` body captures as the slice's address instead of the fat pair
  (`issues/fixed/2026-12-07-an-io-async-body-that-captures-a-str-reference-emits-invalid-c.md`; for a `&[u8]` the C
  compiles and the length is garbage), and every implementor's `read`/`write` captures its slice. A stage 1 that
  seed builds from this std therefore cannot read its own test files or write its C. With a stage 1 that has the fix
  (one built from the base tree), the tree builds and passes.

## 4. Class D: divergences to keep, and to print in the pack and `docs/` so models stop expecting the Rust form

| Yo | Rust | Reason |
| --- | --- | --- |
| `ArrayList(T)`, `std/collections/array-list` | `Vec<T>` | Maintainer: in mathematics a vector has a fixed size; this type grows. Decided, not open |
| `Deque`, `ArrayList(T).from([…])`, and `to_owned()` on a slice (§3.5) | `VecDeque`, `vec![…]`, `to_vec()` | They follow `ArrayList`: no std name says `Vec` |
| `PriorityQueue`, `OrderedMap`, `StringBuilder`, `WaitGroup`, `Semaphore` | `BinaryHeap`, (indexmap), `String` + `write!`, none | The same reasoning: the name of the abstract type, not of one implementation; the last four have no Rust std counterpart |
| `rune` | `char` | `char` is C's 8-bit type and FFI needs it |
| `Path` (one owned, parsed type); a path parameter is `&P` with `P <: ToPath` (`to_path() -> Path`) | `Path`/`PathBuf`/`AsRef<Path>` | No unsized path view, so the conversion allocates and is named `to_`; `Path` is what Rust calls `PathBuf` |
| `Eq(T)`, `Ord(T)` | `PartialEq`/`Eq`, `PartialOrd`/`Ord` | D3.3: floats carry a total `cmp`; no split |
| `Negate`, `Mod`, `BitLeftShift`, `BitRightShift`, `LogicalNot`, `BitNot` | `Neg`, `Rem`, `Shl`, `Shr`, `Not` | Yo's own names today. VERDICTS-82's reason here ("the compiler finds them by name, so a rename is a seed split") was false and is retracted: `src/` keys on no operator trait name, and the released v0.2.79 `yo` checks `./std` and `src/main.yo` against a std that binds `Rem`, `Neg`, `Shl`, `Shr` (VERDICTS-87 §2). `Mod`, `Negate`, `BitLeftShift`, `BitRightShift` become `Rem`, `Neg`, `Shl`, `Shr` in v0.2.81 (§9); `LogicalNot` and `BitNot` stay and `Not` stays unbound |
| `it.collect(ArrayList(i32))`, `s.parse(i32)`, `x.into(i64)` | turbofish or inference from the result | The type is an argument: Yo does not infer from the result type |
| `s.as_str()`, `&xs.*`, `h.*.field` | deref coercion, auto-deref | VERDICTS-73/74 |
| `m.with_lock(v => …)`, `rw.with_read`/`with_write`, `cell.with`/`with_mut` | `lock()` guards, `borrow()`/`borrow_mut()` | Decisions 38 A and 41; a guard cannot have `g.*` outside the prelude (E0622). No poisoning, so no `.unwrap()` on a lock |
| `exn : Exception`, `io : Io`, `-> Impl(Future(T, IoExn))` on every `fs`/`net`/`process` call; `Thread(T).spawn((io : Io) => …)`, `join() -> T` | `io::Result<T>`, blocking calls, `thread::spawn`, `JoinHandle<T>` | Effects and the `Io` interface; `JoinHandle` is the async task's handle. The error half becomes an alignment at E-3 of [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md): `io::Result<T>` maps to `Result(T, IoError)` and `-> Impl(Future(Result(T, E), Io))` |
| `new((alloc : Option(Allocator)) ?= .None)`, `clone_in(a)` | `new_in` (unstable) | Explicit allocators |
| `unwrap`/`expect` are E0611 outside tests and unsafe-capable files | everywhere | Safe mode |
| `ArcWeak`, `MemoryOrder` | `sync::Weak`, `atomic::Ordering` | One flat prelude namespace: `Weak` and `Ordering` are taken |
| `Duration` over signed `i64`; `as_millis() -> i64` | `u64` seconds, `u128` millis | No 128-bit integers (S6); a negative span is representable |
| `json`/`toml` `parse`/`stringify` | serde's `from_str`/`to_string` | D2: one verb pair for every text format |
| `BigNat`, `std/big-nat` | `num_bigint::BigUint` (a crate) | The domain's name: a natural has no sign and no width (`Uint` names a storage convention); `BigInt` stays free for a signed type, `Nat` for the proof kernel's declarations (PROOF_KERNEL K1) |
| `BTreeMap` | `BTreeMap` | Same name and order; it is a sorted array today (O(n) insert). Say so in its doc until it is a tree |
| `f : &mut Impl(FnMut(...))` on std's lent callbacks (`retain`, `sort_by`, `RefCell.with`, `Once.call_once`, the `*_lazy` loggers); a named closure is passed `&mut g` | `F` by value; a reused closure is passed `&mut g` | A reference to a closure implements no call trait in Yo, so a by-value slot could not take a closure the caller keeps. Inline call sites read as Rust's. The `Option`/`Result` combinators and the `Iterator` consumers are by value (PR P-5), where a closure used again is passed as `{ &mut g }(v) => g.*(v)` |

## 5. PR plan

Order inside a release is top to bottom. Every PR: `check ./src`, `check ./std`, `yo build --std-path ./std` when `src/` changed, the named tests one file per call, `scripts/cli-diff-test.sh` (std changed), fmt with the tree binary, `check-issue-refs.sh`; the pack, `yo-design`'s naming table and both `docs/` languages in the same PR.

| PR | Release | Content | Depends on | Extra gates |
| --- | --- | --- | --- | --- |
| S-0 | v0.2.80 or v0.2.81 | compiler: the Rust-name table (§3.6); the E0601 `as_str()` repair once PR E is in; file the E0610 misattribution (§3.1) and the uncoded safe-code raw-pointer error (c32); a help line on E0601 for a literal at a `&String` slot (b1, b7) until P-2 removes the slot | nothing | cli-cases `explain`/`fix`; `diagnostics-registry` |
| S-1 | **v0.2.81**, after VERDICTS-78 Q3 PR 1 (both edit the prelude and `std/fmt`) and after F1/F2 | §3.1 (item modes, consuming receivers, `as_ref`/`as_mut`; the callback slot stays `&mut Impl(FnMut(...))`, VERDICTS-93); row 12 (`From`/`Into`/`TryFrom`/`TryInto`, `from_iter_add` by value); `IterPair` → `Tuple` (row 10, first half) | v0.2.80 seed only for ordering | `option-result-combinators`, the iterator and `prelude` tests, `async/stream` (its own `map`/`filter`), `yo compile src/main.yo --skip-c-compiler`; `comptime_expect_error` pins for the E0913 move-out and for `r := opt.as_ref().filter(…)` (E0911), which P-5 flips |
| S-2 | **v0.2.81** | row 9, all additive; `get_mut`/`first_mut`/`last_mut` (`values_mut` and `Iterator.cloned`/`copied` are in S-3) | S-1 (`Option(&T).cloned`) | each addition has a test |
| S-3 | **v0.2.81** | §3.5 for collections, with `values_mut` and `Iterator.cloned`/`copied`; `MapEntry` → `Tuple` (row 10, second half) | S-1 | the collection tests, `tests/origins` corpus and model, `for`-desugar tests, `yo verify ./std/collections` |
| S-4 | **v0.2.81** | §3.7, as two PRs: collections/strings/sync, then env/thread/fs/process | S-3 for `find` vs `position` | the renamed modules' tests; test-name strings rewritten (the D2 rule) |
| S-5 | **v0.2.84** (slipped from v0.2.82: it follows S3b-`str` PR E, a v0.2.83 item, so v0.2.83's seed is the first to carry PR E) | §3.2 stage 1, with `FromStr` and the string iterators | the seed that carries PR E and P12 | `string*`, `fmt`, `encoding/*` tests; callers change only at the `parse_*` (78 `src`), `FromString` (0/24/20) and `str.bytes(i)` (4/16/3) sites |
| S-6 | **v0.2.81** | Q2: re-export-only `index.yo` modules for `std/collections`, `std/fs`, `std/time`, `std/sync` and `std/net`; `std/process/index.yo` already re-exports all of `std/process/command` (`Command` among it), a test pins `{ Command } :: import("std/process")`; `yo-design`'s "no catch-all `index.yo`" rule is amended in this PR to allow a re-export-only `index.yo`; the compiler's directory-import help (S-0) then applies to the directories that still have none | nothing | a test per `index.yo` (each name resolves through the barrel and through its module); `yo check ./std`; cli-diff; the load cost of a barrel measured on `yo check src/main.yo` (a barrel that costs more than noise keeps the rule and stays out) |
| P-1 | v0.2.83+ | §3.4: a recorder binary for the typed `.get(` rewrite (F1's method), a textual one for `_cloned`; the verifier's `get` model | S-2 | the fixpoint; C emit-diff reviewed, not required empty |
| P-2 | v0.2.85–v0.2.87 (census and order: §5.1) | §3.3: `&str` parameters by module group (string, encoding, http/url, regex, cli/log, process/env), `Borrow`, `ToPath`; `push_string` deleted | S-0's repair, S-5 | per group |
| P-3 | v0.2.91, if N2 landed (slipped from v0.2.90, where N2 did not land) | §3.2 stage 2 and the slice views of §3.5 | N2 (collections of references) | origins corpus rows for views |
| P-4 | built: rows 14 (v0.2.88), 13 and 8 (v0.2.91) | row 13 with IO-1c (§3.9); row 14; row 8 when a consumed holder can return its origin | IO-1c; the parity item | — |
| P-5 | built (branch `v0293/p5`; it builds with the v0.2.91 seed, the first with P4-1) | the 25 `Option`/`Result` callback slots are `f : Impl(FnOnce(...))` by value (§3.1; VERDICTS-93 §4.4); the class-D row of §4 now names the other lent callbacks only; `&mut g` at a by-value callable slot is E0914, with a `yo fix` repair where it is the last use of `g`. The follow-up (branch `v0293/p5-iter`, stacked) takes the 13 `Iterator` consumers' `f : F` by value, and E0901 on a moved closure names the closure that calls it | `BORROW_CHECKER_COMPLETENESS.md` §7 P4-1 in the seed | the S-1 pins flip; `closure-fnonce-by-value` and its negative rows; `option-result-combinators`, `iterator-combinators`, `prelude`; cli-cases `fix-passes-a-lent-closure-by-value`, `fix-keeps-a-reused-lent-closure` |
| L-1 | first post-VBD language item (v0.2.83); the keystone of [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md) (its E-1) | Q1: the `try(expr)` builtin (`.Err(e)` returns `.Err(From.from(e))` from the enclosing `fn`, `.None` returns `.None`); not a macro, not `?`. Scope added by ERRORS_AS_VALUES (VERDICTS-94 §6): inside a closure or an `io.async` body `try` returns from that body; `try` on `Option`; the error conversion through `From` by value | S-1 (`From` by value) | seed split: the builtin lands first, the std and `src/` uses after the seed carries it; `option-result-combinators`, an error-propagation test file, `yo explain` |

Why S-1 to S-4 go into v0.2.81 and not later: they are small (under 100 `src` sites each except the renames), they are what the pack and the docs teach, and v0.2.81 already rewrites the same pages for `Display`/`Debug`. Why P-1 and P-2 wait: each is a tree-wide call-site sweep, and v0.2.81–82 need quiet call sites while implicit dup and drop are deleted.

### 5.1 P-2 census (2026-12-05, develop `d4141d336`)

§2 row 3's "290 `&String` parameters" predates S-4/S-5 and counted `&String` only. On `d4141d336` std has **191 `&String` parameters
outside `std/libc` and `std/sys`** (140 on public functions, 51 on private helpers; 3 more are doc-comment examples in the prelude), plus
the `&Self` text parameters of `String`'s own methods, which the text count never saw (`concat`, `insert_str`, `eq_ignore_ascii_case`,
`replace`/`replacen`'s new value). Counts below are `git grep` on that commit: definitions exactly; call sites as text matches in the files
that import the group's modules, qualified by type where a method name is shared (`new`, `get`, `parse` match every type; those columns say
"name match"). A typed census (each group's parameters retyped in a copy of std, then `check` over `src/`, std and the importing tests) was
tried and does not measure call sites: `check` stops at the first error of a file, so the group's own bodies fail first and the failure
cascades to every importer (`check ./src` failed 267 of 272 files for the two groups run). The typed number exists only once a group's
bodies are retyped, so each group's PR records its own (the string group's is below).

What breaks at a call site when `&String` becomes `&str`, and the repair:

| The argument today | After | Repair |
| --- | --- | --- |
| `&s`, a field place `&p.name`, a `&String` value `r` | E0601 | `s.as_str()`: S-0's structured repair, which `yo fix` applies (one per file per pass, at most 10 passes) |
| a `String` temporary: a template, a call's result, `x.clone()` | E0601, no repair | `` `lit` `` without `${` becomes `"lit"`; `String.from(e)` becomes `e`; otherwise `e.as_str()` (a temporary lent for the call; its drop is unchanged, checked under ASan) |
| a literal `"..."` | was E0601 at `&String`; now fits | — |

For the tree the sweep is textual first (the forms that are a `&str` for every receiver: literal-ish arguments, and every argument of a
name only one type defines, such as `push_string`), then `check` rounds for what is left. `yo fix` is the migration for code outside the
tree; the example repositories hold almost none of it (`markdown-yo`: 2 `push_string`, no other site).

| Group | Modules | `&String` params (public / private) | Other changes | Call sites (`src` / std / `tests/internal` / `tests`) | Release |
| --- | --- | --- | --- | --- | --- |
| string | `std/string`, `std/fmt` | 13 / 6, and the five `&Self` text parameters | `push_string` deleted (1,191 / 34 / 39 in `tests` with `tests/internal` / 64 in docs and records); `StringBuilder.write_string` deleted for `write_str` (the same twin, 200 sites) | everything importing `std/string`: 110 / 70 / 39 / 1,122 files. Typed, as built: 122 `src`, 15 std and 44 test files change; 1,272 `push_string` and 200 `write_string` sites, 113 `concat`, about 100 `join`/`replace` separators and new values, 6 `insert_str` | **v0.2.85** (built: branch `v0285/p2-string`) |
| cli/log | `std/cli/arg-parser`, `std/log` | 17 / 6 | `log.Sink.write_line` is a trait method: its implementors change too | none in `src`; tests: `ArgParser.new` 26, `add_*` 14, `get_*` 13 | **v0.2.85** (built: branch `v0285/p2-clilog`; `get_flag` scans the flag list by `&str` until `Borrow`) |
| encoding | `std/encoding/*` | 20 / 22 | none | importing files 22 / 34 / 2 / 13; the decoders (`base64`, `hex`, `percent`, `html`) 2 / 32 / 0 / 119; `parse_string` 3 / 5 / 2 / 11; `toml.parse` 1 / 2 / 0 / 5; `JsonValue`/`TomlValue` `get`/`has_key`/`remove`/`pointer` by name match up to 200 / 42 / 0 / 416. Typed, as built: 57 `src` lines in 8 files (lock-file, manifest, toml-edit, the LSP, the verifier driver, comptime data), 10 test files | **v0.2.85** (built: branch `v0285/p2-encoding`; `json.parse_string` folds into `json.parse(&str)`; `html`'s entity-map helpers keep `&String` until `Borrow`) |
| regex | `std/regex/*` | 19 / 6 | `Regex.replace`/`replace_all` take the replacement as `&str` | `Regex.new` 1 / 7 / 0 / 148, `new_with_flags` 0 / 3 / 0 / 40; the match methods in one `src` file and one test file (about 350 name matches). Typed, as built: 2 `src` lines (`src/main.yo`'s `--test-name-pattern`), 0 std outside `std/regex`, 1 test file (438 template arguments become literals, 12 `String`s pass `as_str()`) | v0.2.86 (built: branch `v0286/p2-regex`; the `Pattern` impl no longer copies its haystack into a `String`; the getters `source`, `value`, `input` still return `&String`, §3.4) |
| `Borrow` | `std/collections` map and set types | — | `Borrow(Q)` with the identity impl and `impl(String, Borrow(str))`, `impl(ArrayList(T), Borrow([T]))`; `get`/`get_mut`/`contains_key`/`remove` generic in `Q` on `HashMap`, `HashSet`, `BTreeMap` | the identity impl keeps every existing call; the gain is the `String.from(key)` lookups (§2 row 3, b1) | v0.2.86 (built as `Equivalent(K)`/`Comparable(K)`, §3.3: branch `v0286/p2-borrow`; `HashMap`'s `get_key_value`/`remove_entry` too; no call site changes) |
| http/url | `std/http/*`, `std/url` | 38 / 17 | — | importing files 2 / 2 / 0 / 3; `Url.parse` 0 / 4 / 0 / 44; `HttpRequest`/`HttpResponse.new` 0 / 6 / 0 / 6; headers and builders by name match up to 94 / 11 / 0 / 268. Typed, as built: 2 `src` files (the verifier's and the version cache's fetches), 5 test files, 3 issue repros | v0.2.86 (built: branch `v0286/p2-http-url`; every `&String` parameter but `write_string(data, io)` (P-4); the getters `Url.scheme`/`path` still return `&String`, §3.4) |
| process/env | `std/process/command`, `std/env` | 6 / 0 | `env.var`/`remove_var` lose `where(K <: Display)` for `name : &str` | `Command.new` 30 / 5 / 2 / 32; `.arg(` 278 / 5 / 15 / 56 (nearly all `Command.arg`). Typed, as built: `src` 23 files, std 4 (with `std/allocator.test.yo`), `tests/internal` 28 (20 of them the verifier files' Z3 probe), `tests` 9, two cli-case fixtures, `scripts` 5 | v0.2.86 (built: branch `v0286/p2-process-env`; `Command.new`/`arg`/`env`/`current_dir`, `env.set_var`/`remove_var` take `&str`. `env.var` keeps `where(K <: Display)` until `SEED_VERSION` writes `env.var("YO_TEST_INDEX")` into its test batches: `SEED_VERSION_AUTOMATION.md`, 2026-12-07) |
| net, tls, error, time, bench | `std/net/*`, `std/crypto/tls`, `std/error`, `std/time/datetime`, `std/testing/bench` | 15 / 1 | — | `IpAddr`/`SocketAddr.parse` 0 / 1 / 0 / 10; `lookup_host`, `resolve`, `connect`, `ContextError.new`, `DateTime.parse`, `bench` under 30 together. Typed, as built: no `src` file, 2 callers outside the group (`std/http/client.yo`, `std/fs/file.yo`), 8 test files, one cli-case fixture, 4 issue repros | v0.2.86 (built: branch `v0286/p2-net`; the error type is `Context` (`Context.new(message, cause)`); `write_string(data, io)` on `TcpStream`, `UnixStream` and `TlsStream` stays for P-4) |
| fs/path (`ToPath`) | `std/path`, `std/fs/*`, `std/glob` | 12 / 5 | the 36 `_str`/`_cstr` twins deleted (25 + 11); `Path.join`/`push` take `where(P <: ToPath)` | **`Path.new` 445 / 84 / 263 / 352 (1,144)**, the largest single item; `glob`/`glob_match`/`Glob.new` 1 / 2 / 0 / 42; `with_extension`/`with_file_name` 0 / 0 / 0 / 11 | v0.2.87; decided (VERDICTS-102): the trait is `ToPath`, `to_path : (fn(self : &Self) -> Path)`, on `str`, `String` and `Path`; each of the 34 public `&Path` functions of `std/fs` is a one-expression generic facade over a non-generic worker that takes the owned `Path`; `Path.new(s : &str)`; existing `&path` and `Path.new(...)` arguments compile unchanged; no seed split and no new `yo fix` repair |

Left out of P-2: `write_string(data : &String, io)` on `File`, `TcpStream`, `UnixStream`, `TlsStream`, `ChildStdin`, `BufWriter` and the
HTTP client's connection. Row 13 (P-4) deletes them for `Write.write_all(&[u8])`, so retyping them now would be churn on sites P-4
rewrites again. (Deleted in v0.2.91, §3.9.)

## 6. Questions

| # | Question | Recommendation | Confidence | Resolution (2026-11-25) |
| --- | --- | --- | --- | --- |
| Q1 | `?`. It is the most frequent Rust idiom with no Yo spelling, and row 12 is its prerequisite (`From` by value for the error conversion) | A builtin `try(expr)`: on `.Err(e)` return `.Err(From.from(e))` from the enclosing `fn`, on `.None` return `.None`. Not a macro (macros are being removed) and not `?` (`?T` is `Option(T)`). First post-VBD language item; seed split | 0.7 | Maintainer: adopted. `try(expr)` is a builtin, not a macro; the first post-VBD language item (PR L-1, seed split) |
| Q2 | Barrel modules: `std/collections`, `std/fs`, `std/time`, `std/sync`, `std/net`, and `Command` from `std/process`. yo-design forbids a catch-all `index.yo` | Add the six, re-export only. A model's first line is `{ HashMap } :: import("std/collections")`. The load cost of a barrel is not measured; if it is material, keep the rule and rely on §3.6's listing | 0.65 | Maintainer: adopted for `std/collections`, `std/fs`, `std/time`, `std/sync`, `std/net`, re-export only; `std/process/index.yo` already re-exports `Command`. `yo-design`'s "no catch-all `index.yo`" rule is amended to allow a re-export-only `index.yo` (PR S-6, v0.2.81) |
| Q3 | An extended prelude: `String`, `print`/`println`/`eprintln`, `assert`/`panic` bound without an import (the prelude module itself imports nothing) | Yes, as compiler auto-imports of those names, post-VBD; `ArrayList` and the float methods of `std/math` with them. Until then §3.6 names the import | 0.6 | Maintainer: rejected. Imports stay explicit and there is no extended prelude (explicit over implicit). A template string already yields a `String` whose methods need no import; naming `String` (`String.from`) needs one (E0401), and the Rust-name hints name the import |
| Q4 | After §3.4, keep `get_cloned` as a convenience (decision 43's text) or delete it | Delete: the rewrite is textual, Rust has no such name, and D2 allows one name per operation | 0.7 | Coordinator: adopted (delete `get_cloned` after P-1) |
| Q5 | §3.2 stage 2: views and a lazy `split`, or keep owned results for good | Views, with N2. The semantically exact types, no allocation, and the `.to_string()` a model appends keeps working. Owned results are more forgiving of Python-shaped code (`parts.len()`), which is the argument against | 0.65 | Coordinator: adopted (views, with N2) |
| Q6 | `Cell(T)` (`issues/fixed/2026-10-23-should-yo-add-a-flagless-cell.md`) | Add it for `T <: Copy`: `new`, `get`, `set`, `replace`, `take`. A counter in an `Rc` is the common case and `c.with(v => v.*)` is the surprise | 0.65 | Coordinator: adopted (`Cell(T)` for `T <: Copy`, v0.2.81 with S-2) |

## 7. Not verified

- Counts are text matches; `.get(`, `.index_of(` and `.join(&` include receivers that are not the type named. P-1 needs a census before sizing; P-2's is §5.1.
- That the reference cursor works as a method returning `ArrayListIter(T, self)` is inferred from d1 (a free function) and from `get_or_insert -> &mut(V, self)`; not probed as a method.
- PR E's surface (`as_str`, `String` ranges) is read from VERDICTS-74; it is not on the probe binary (`s.*` on a `String` is E0621 there, a7; `as_str` is E0610, c22). It landed in v0.2.83 (S3b-`str` PR E): `as_str`, `&s.*` and `&s(a .. b)` are `&str`s that borrow the string, and the owned copy of a range is `substring(a, b)` (`String.slice_copy` is deleted).
- `http`, `url`, `regex`, `crypto`, `encoding`, `cli`, `log`, `rand`, `term` were read for names only. Their text parameters fall under §3.3; I found no other Rust-facing shape issue there, and did not compare `rand` to the `rand` crate.
- The load cost of a barrel `index.yo` (Q2) is not measured; PR S-6 measures it before merging.

## 8. Adoption (2026-11-25)

- Coordinator: adopted the findings (§2), class D (§4; `ArrayList` kept by the maintainer's decision, `Deque` and
  `PriorityQueue` likewise), the PR plan S-0..S-5 and P-1..P-4 (§5), and Q4-Q6 (S-6 and L-1 follow from the maintainer's answers below). S-0 is a v0.2.80 rider if it is ready
  before the cut, else v0.2.81. `Cell(T)` (Q6) is part of S-2.
- Maintainer, on the three questions that touch standing policy:
  - Q1: add `try(expr)` as a builtin (PR L-1), the first language item after VBD;
  - Q2: add re-export-only `index.yo` modules for `std/collections`, `std/fs`, `std/time`, `std/sync` and `std/net`
    (PR S-6, v0.2.81); `std/process/index.yo` already re-exports `Command`; `yo-design`'s "no catch-all `index.yo`" rule is
    amended in that PR;
  - Q3: keep explicit imports, no extended prelude. The Rust-name hints (§3.6) name the import.

## 9. Operator-trait names and `Ord.cmp` in std (VERDICTS-87, adopted 2026-11-26)

**Status: adopted by the coordinator; the maintainer approved Fable's recommendation in advance (2026-11-26).** Source: VERDICTS-87 (Fable 5.2), measured against origin/develop `1f8482b1f`. It retracts the reason §4 gave for the operator-trait row ("the compiler finds them by name, so a rename is a seed split"): `src/` keys on no operator trait name, and the released v0.2.79 `yo` checks `./std` and `src/main.yo` against a std that binds `Rem`, `Neg`, `Shl`, `Shr`.

Decisions:

- **Q1.** `Mod` → `Rem`, `Negate` → `Neg`, `BitLeftShift` → `Shl`, `BitRightShift` → `Shr`, and the four `Comptime*` twins; members unchanged (`(%)`, `neg`, `(<<)`, `(>>)`, `Output`). `LogicalNot` and `BitNot` keep their names; `Not` stays unbound and its hint row is reworded.
- **Q2.** `Eq(Rhs)` and `Ord(Rhs)` stay: no rename, no `PartialEq`/`PartialOrd` split. std's `Ord`-bounded algorithms must call `cmp` (today none does).
- **Q3.** No other prelude trait is renamed. Optional rider on S-1: `FromIterator.Elem` → `Item`.
- **Q4.** No seed split, no `yo fix`, no hint rows for the old names (a stale name gets E0401 and a did-you-mean).

| PR | Release | Content | Extra gates |
| --- | --- | --- | --- |
| V87-A | **v0.2.81, first PR after the v0.2.80 cut** | The scripted rename (`rename.sh` in VERDICTS-87's probes, regenerated on the tip; read each `Mod` hit outside `std/`) over `std/`, `tests/`, `docs/`, `pack/`, `.github/instructions/`, `plans/reference/` and §4 of this plan. `src/diagnostics.yo`: delete the `Neg`, `Rem`, `Shl`, `Shr` hint rows and reword `Not` to "`!` is `LogicalNot` and yields `bool`; Rust's `!` on an integer is `~`, `BitNot`". `Rem`'s doc comment says "remainder, sign of the dividend; `rem_euclid` for the non-negative one". Comments in three `src/` files; AGENTS.md's historical-names table gains the row | `yo build` (`src/` changed); the `prelude`, `parameter-modes` and operator tests; `scripts/cli-diff-test.sh` with `a-rust-operator-trait-name-...` moved to `Not` and `lsp-analysis-resilience` re-recorded |
| V87-B | v0.2.81 | std only: every `Ord`-bounded algorithm calls `cmp` (`sort`, `sort_unstable`, `sort_by_key`, `binary_search`, `BTreeMap`, `PriorityQueue`, `Iterator.min`/`max`); NaN rows in their tests; the `Ord` doc comment states the rule "code that needs a total order calls `cmp`; the operators are the type's own and are partial on floats". Fixes `issues/fixed/2026-11-26-std-ord-bounded-algorithms-never-call-cmp.md` | the collection tests; `yo verify ./std/collections` |
| V87-C | v0.2.81, with S-0's follow-ups | Diagnostics: `derive` consults the Rust-name table; a bare `Eq`/`Ord` in a derive or a bound says "write `Eq(P)`"; `!` at an integer slot names `~`; a moved operand of a unary operator is E0901. Fixes `issues/fixed/2026-11-26-rust-shaped-trait-spellings-get-no-useful-help.md` | cli-cases; `diagnostics-registry` |
| V87-D | v0.2.81 | Prelude: the `(-)` and `(~)` dispatchers return `_Self.Output`, comptime twins included; `BitNot` leaves `longdouble`; and, if the maintainer keeps the recommendation in `issues/fixed/2026-11-26-should-bang-on-a-number-be-deleted.md`, the 22 numeric `LogicalNot` impls are deleted. Fixes the `Negate.Output`/`BitNot.Output` and `~longdouble` issues of 2026-11-26 | `prelude`; a test with `Output` different from `Self`; a `~longdouble` rejection test |

Order against the rest of v0.2.81: A is a script, so it goes first and S-1 and VERDICTS-78's PR 1 (all three edit the prelude) rebase over it. The example repositories get a grep and, if anything matches, a companion commit.

Filed with it: `issues/fixed/2026-11-26-std-ord-bounded-algorithms-never-call-cmp.md`, `issues/fixed/2026-11-26-bitnot-on-a-longdouble-passes-check-and-emits-invalid-c.md`, `issues/fixed/2026-11-26-negate-and-bitnot-output-are-ignored-by-the-unary-dispatchers.md`, `issues/fixed/2026-11-26-a-supertrait-clause-applying-a-parametric-trait-to-self-is-unsatisfiable.md`, `issues/fixed/2026-11-26-rust-shaped-trait-spellings-get-no-useful-help.md`, and the question `issues/fixed/2026-11-26-should-bang-on-a-number-be-deleted.md`. If the maintainer later prefers Rust's four comparison traits (VERDICTS-87 §4, option S), the supertrait issue is generation A of that route.
