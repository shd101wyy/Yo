# VERDICTS-51 — the 5.32B residual is still R-PROBE: index (i) is keyed by head, and the noted heads are std's collections; merge B now without a re-baseline, then key index (i) by (head, method)

**Binding, 2026-11-10.** Follow-up to VERDICTS-50. Read: `git diff 30e1411cd c897396ce -- src`, `function.yo` :1225-1610 at
`c897396ce`, every `impl(` header in std. Measured here (light, no build): a 3000-call micro-probe under `/tmp/fable51/`,
`perf stat -e instructions:u` of `yo check`, on `yo-dev-a25a7` (pre-#1876, `g2-base` std), `yo-rp-a`, `yo-rp-b`. They link
mimalloc, so these are **instruction counts, not allocation calls**; `a25a7` is a few PRs before `fe58873dd`.

## 1. Attribution: neither of the two candidates. It is a third, and it is VERDICTS-50's own gate

**The head index is too coarse.** `reference_impl_head_noted(head)` is true for every receiver whose head has *any*
reference impl. std's reference impls are exactly `&`/`&mut` `IntoIterator` on `ArrayList`, `HashMap`, `BTreeMap`, `Deque`,
`HashSet`, `OrderedMap`, `PriorityQueue`. So every `xs.len()`, `xs.get(i)`, `xs.push(v)`, `m.insert(k, v)` still runs the
full probe, although those impls provide only `into_iter`. These are the commonest receivers in a compiler.

**Micro-probe** (3000 × `n = (n + R.len())` in one fn; instructions over the same file with `usize(1)` in place of the call):

| Receiver | pre-#1876 `a25a7` | A `yo-rp-a` | B `yo-rp-b` |
| --- | --- | --- | --- |
| user struct `P` (head not noted) | 6.84e9 | 13.15e9 | 7.10e9 |
| `ArrayList(i32)` (head noted) | 17.78e9 | 24.00e9 | 24.20e9 |
| no call (prelude + `array_list` evaluation, absolute) | 36.59e9 | 43.33e9 | 40.60e9 |

- On a user type B is back at the pre-#1876 cost (+4%): the gate works, and the "one path" of VERDICTS-50 §2.4 (the list
  copies every call now makes) is not the residual.
- On `ArrayList` B recovers **nothing** (B ≥ A). The whole #1876 step is still paid there.
- On std's own evaluation B recovers 2.73e9 of 6.74e9, 41%: the same fraction as the ratchet (3.82e9 of 9.13e9, 42%).

**`reference_blanket_method_noted(m)`: refuted, from the code.** std's bare-binder impls are ten: seven `Integer` blankets
(prelude :4842-:5638), `Iterator` (:12983), `DoubleEndedIterator` (:13485), `Stream` (`stream.yo` :331). Their names are the
integer arithmetic family and the iterator adaptors (`map filter take skip fold count any all find last min max collect
rev` …). None is `clone`, `eq`, `to_string`, `len`, `get` or `push`: those come from concrete or nominal-pattern impls,
which index (ii) does not note. Static call sites of the noted names in `src` + `std`: about 210 of 81,454 (0.26%).

**The `for` lowering: not at this scale.** 5.32e9 over 217 sites is 24M allocations per site. It is a real, small part:
what remains after §3, and the only part VERDICTS-50 allows a re-baseline for.

**Likelihood.** Head-keyed gate: near certain as the main term. Blanket names: no. `for` lowering: minor, unquantified.

## 2. The decisive measurement

It rides the next PR (§3), so it costs no extra build: a debug knob `YO_DEBUG_RPROBE_STATS=1` printing at exit the instance
calls and the `probe_refs`-true calls split by cause (explicit `(&x)`, head, blanket method). One
`check src/main.yo --std-path ./std` with the knob, then the ratchet (CI's method, REPEAT=2).
- Expected on B's logic: the head cause is most probing calls. After §3: only `into_iter` sites and the blanket names.
- The count after §3 minus `fe58873dd`'s 7,064,194,617 is #1876's true cost; no revert experiment on `ad6f8cf5c` is needed.
  Without a build, rerun the table above: `/tmp/fable51/{none,user,list}.yo`, three binaries, 20 s each.

## 3. Decision: (c). Merge B now as it is, **no** baseline change; the narrowing is the next PR, same lane, same cut gate

**B merges on its Tier 1 once the cli-diff finishes clean** (a GOLDEN-DIFF is a bug in B, VERDICTS-50). It is a strict
improvement, audit-clean, and carries the audit knob, the type-derived heads and index (ii), which the narrowing builds on.

**B does not re-baseline.** VERDICTS-50 allowed that only for "what the program now does"; the residual is the defect.
`check_src_main_alloc_calls` stays `6992690036`, the ratchet stays known-red. B's PR adds one tsv comment line, no value:
`2026-11-10 (#<B>, VERDICTS-50/51): fe58873dd 7064194617 -> 30e1411cd 16198306101 (#1876: R-PROBE's reference lookups on every instance call) -> c897396ce 12381196693 (gated by head / blanket method). Baseline NOT moved: the residual +5.32e9 is the same defect on receivers whose head has a reference impl (std's collections); the (head, method) index follows.`

**The issue.** `issues/fixed/2026-11-10-r-probe-runs-its-reference-lookups-on-every-instance-call.md` stays **open, S2**; B does
not move it to `fixed/`. Add the A and B counts, the table above (as instruction counts) and the narrowed scope "…of a
receiver whose head has a reference impl". No second issue: one defect, one doc.

**The narrowing (B2; g2, directly after B; `src/` only, about 30 lines).**
1. Index (i) becomes `(head, method)`: `g_reference_impl_heads` keeps its role for forcing; a second map
   `g_reference_impl_methods` holds `head + "|" + method` for every method name a reference impl **registers** (trait
   defaults included, taken from what is registered, as index (ii) does), under both the syntactic and the type-derived
   head, at the two registration sites (`impl.yo` :5345, :5808) and in `register_generic_impl` for a `Reference` pattern.
2. Order in `_find_receiver_method_of`: force first (still by `head_noted`, unchanged), **then**
   `probe_refs := probe_explicit || reference_impl_method_noted(head, m) || reference_blanket_method_noted(m)`. A pending
   reference impl is forced by its head before the gate reads the map, so its methods are noted in time.
3. `probe_base_hits` repeats the lookup only for a borrow receiver or a `.Forced` outcome; otherwise `hits.clone()`.
4. Invariant (I)(i) gains "**and that provides `m`**"; sound as (ii) is: the lookup is by method name.
5. Proof: `YO_DEBUG_RPROBE_AUDIT=1` over B's six targets. New in `tests/impl_ref.test.yo`: `impl(&C, Tr)` providing `m1`
   where `c.m2()` (on `C` only) and `(&c).m1()` both resolve; a reference impl reached only through a trait default.
6. The tsv: B2 sets the baseline to its own CI-method count, with a dated entry giving `fe58873dd`, A, B, B2 and the knob's
   split; a residual over +5% above 7,064,194,617 is then #1876's lowering (the #1742 precedent). B2 closes the issue.

**Fallback, date unchanged.** No B2 on develop by **Nov 14**: a `fix(develop)` PR re-baselines to the count the develop
battery reports at the tip (expect 12,381,196,693 within CI's 0.02% offset; write CI's number), with the note `interim,
VERDICTS-51: R-PROBE still probes every call on a receiver whose head has a reference impl; issue open, S2; B2 is the
first merge of v0.2.78 and lowers this baseline in the same PR`. v0.2.77 cuts on schedule either way.
