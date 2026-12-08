# The generic-bounds census reports bounded sites as `missing`

**Severity:** S3 — `YO_DEBUG_GENERIC_BOUNDS=census` (a developer instrument, GCM-1c) prints `verdict=missing` for eight shapes of correctly bounded code, so std's census cannot reach zero by adding bounds; GCM-2's on-by-default warning would print the same false diagnostics.

**Found:** 2026-12-07, lane v86-gcm2 (GCM-2's std sweep), with the stage 1 of develop `d52db8f1b`. **Status:** FIXED (GCM-2, `v0286/gcm2-compiler`): warning E0634 fires for none of the eight shapes; the census still lists six of them, split off as `issues/2026-12-08-the-generic-bounds-census-lists-copies-and-type-variables-of-built-receivers-in-bounded-code-as-missing.md`.

## Reproducer

`issues/repros/2026-12-07-gcm2-census-false-positives.yo` checks clean (rc 0):

```bash
YO_DEBUG_GENERIC_BOUNDS=census yo check issues/repros/2026-12-07-gcm2-census-false-positives.yo --std-path ./std 2>&1 \
  | grep -a 'site=issues/' | grep missing
```

Each line below is a site whose bound is declared (positions are the file's):

```text
[gb] class=copy verdict=missing member=param recv=A bounds=- ... site=…:21:11
[gb] class=copy verdict=missing member=argument recv=A bounds=- ... site=…:21:11
[gb] class=smember verdict=missing member=cmp recv=K bounds=- ... site=…:37:5
[gb] class=copy verdict=missing member=argument recv=K bounds=Hash ... site=…:55:22
[gb] class=copy verdict=missing member=argument recv=T bounds={==,!=} ... site=…:71:47
[gb] class=callee verdict=missing member=K<:{==,!=} recv=K bounds={==,!=},Hash ... site=…:84:46
[gb] class=method verdict=missing member=clone recv=V bounds=- ... site=…:89:121
[gb] class=copy verdict=missing member=dup recv=Impl bounds=Future(T) ... site=…:93:39
[gb] class=copy verdict=missing member=argument recv=Impl bounds=Future(T) ... site=…:93:39
```

## The eight shapes

| | shape | the line | why it is bounded |
| --- | --- | --- | --- |
| (a) | `self._hash(&key)` in a method, `key : K` | `copy … argument recv=K` | `&key` lends `key`; nothing is copied. |
| (b) | `a.* == b.*` on two `&T` match bindings | `copy … argument recv=T` | `==` takes `&Self`: the operands are borrowed in place. A `.*` parses as a field read, which the copy hook counts as a copy at once. |
| (c) | `acc = f(acc)` then `acc` read; `value` moved in one `cond` arm and read in another | `copy … param`/`argument recv=A` | `acc` is moved into the call and reassigned from its result, so the later read is of the new value; two disjoint arms each move the value once. The pending copy is judged by byte offset ("read again later in the module") and sees neither the reassignment nor the disjoint paths (std: `std/async/channel.yo` `send`, `Iterator.fold`, `FromIterator` sinks). |
| (d) | `HashMap(K, i32).new()` under `where(K <: (Eq(K), Hash))` | `callee … K<:{==,!=} bounds={==,!=},Hash` | The declared `Eq(K)` IS the required trait. `gbc_bounds_entail` compares `_gbc_trait_id`s, and an applied trait constructor (`Eq(K)`, `Ord(K)`) has none, so no applied trait is ever entailed. |
| (e) | `self.xs(i).1.clone()` under `where(V <: Clone)` | `method clone recv=V bounds=-` | The `V` reached through the receiver's own field type is the struct constructor's binder, whose bounds are empty; the impl's `V`, which declares `Clone`, is not looked up. |
| (h) | `io.async({ fut }(e : Io) => e.await(fut))`, `fut : Impl(Future(T))` | `copy … dup`/`argument recv=Impl bounds=Future(T)` | The capture moves `fut` into the closure and the body awaits it once. The body's `fut` is read after the capture by byte offset, so the capture is judged a copy (an `Impl(...)` parameter is a type variable to the census). 17 sites in the language tests. |
| (i) | `e.0` on `e : Tuple(K, V)` in `extend`, whose `where(I <: IntoIterator(Item := Tuple(K, V)))` binds `Item` | `field 0 recv=Item bounds=-` | `Item` is bound to `Tuple(K, V)` by the clause; the census reads the associated-type binder as a type variable with no bounds (`std/collections/hash-map.yo:890`). |
| (f) | `K.cmp(&a, &b)` with `K` mentioned only in `key : Impl(Fn() -> K)` and `where(K <: Ord(K))` | `smember cmp recv=K bounds=-` | The trial drops the where-bounds of a binder that only an `Impl(Fn ...)` parameter mentions (the plan's fidelity table notes the same for a binder no parameter mentions). |

The repro's (g) (a method of a blanket impl the declared bound entails, `x.twice()` under `where(T <: _Tr)`) also prints `missing`; whether that is a bound use is a design question, filed as
`issues/fixed/2026-12-07-does-a-blanket-impl-entailed-by-a-bound-provide-its-members-to-a-generic-body.md`.

## Weight in std

At GCM-2's first std pieces (`v0286/gcm2-std`, `v0286/gcm2-numeric`) std's census counts these shapes among its remaining `missing` sites; the lane's PR text lists the per-class numbers. Every `copy` site in std that the lane inspected is (a), (b) or (c); every `callee` site with a non-empty `bounds=` is (d); the `clone` sites on `btree-map.yo`, `ordered-map.yo` and `array-list.yo` `get_cloned` are (e); `sort_by_key`'s `cmp` and `spawn_blocking`'s `Channel(T)` are (f).

## Where the fix goes

`src/evaluator/utils.yo`, "The generic-bounds census": (a)–(c) and (h) in `audit_record_copy_trait`'s census arm (`gbc_source_is_a_copy`: a lent operand, a borrowing parameter, a reassigned local and a closure body's read of its own capture are not copies); (d) in `gbc_bounds_entail` (compare an applied trait by its constructor and arguments, not by `_gbc_trait_id`); (e) in `gbc_declared_bounds` (map a struct constructor's binder to the trial's binder of the same position); (f) in the trial frame's binder collection (`_trial_eval_fn_body`). A test asserting each line's absence goes in `tests/internal/generic-bounds-census.test.yo`, whose fixture holds the census probes.

## Resolution (2026-12-08, GCM-2)

- **(d)** `gbc_bounds_entail` accepts an anonymous (applied) trait whose labels equal a declared
  bound's: the declared `Eq(K)` entails the callee's `Eq(K)`.
- **(f)** The cause was the per-function where table: `evaluate_function_type` collected a forall
  binder's entries from its annotation (`Type`), not from its SomeT, so no `generic(T : Type)`
  binder's bounds were ever in it, and the deferred trial minted the unmentioned `K` with no bounds.
  The table now reads the frame's binding of the label (`src/evaluator/types/function.yo`); the
  trial's `K` carries `Ord(K)` and `K.cmp` prints `bound`.
- **(g)** Adopted as a bound use (`issues/fixed/2026-12-07-does-a-blanket-impl-entailed-by-a-bound-provide-its-members-to-a-generic-body.md`):
  `verdict=bound via=impl@<site>`.
- **(a), (b), (c), (h)** are the `copy` class, which the census counts and the warning does not
  (the plan's "The warning", "The `copy` class waits"); **(e)** and **(i)** are receivers the census
  marks `direct=0`, which GCM-2 does not judge. All six stay listed by the census: the open
  `issues/2026-12-08-the-generic-bounds-census-lists-copies-and-type-variables-of-built-receivers-in-bounded-code-as-missing.md`.

The regression test is `tests/internal/generic-bounds-census.test.yo` (the callee, blanket and
warning assertions; its fixture's `blanket_*` definitions are (g)'s cases).
