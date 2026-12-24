# VERDICTS-134 — a value read through a parameter is never "nothing" unless its type says so: it keeps the origins the parameter's type names, or an entry that says it has no name (design adviser Fable, 2026-12-23)

Status: **Adopted 2026-12-23 by the coordinator, under the maintainer's standing delegation to Fable. Implemented on `v0292/deref-store-root`** for v0.2.93. The registry rows are `REFERENCES_AND_ORIGINS.param-held-origin` and `VERDICTS-134.unnamed-held-origin` in `plans/DECISIONS.tsv`.

What the implementation found beside the text below:

- The unnamed entry `#held:?` is made where a part is read (`_param_held_into`), beside the named ones, so a part that writes both an origin and a type variable carries both. The wall under `origin_of` then adds it only for a read an arm of the walk lost. The text's "an entry read through `x`" accounts for a part with a name; a part with none needs the unnamed entry itself.
- **Two type parameters are open (S1).** `put(dst : &mut Option(T), v : U)` storing `v` is accepted when a call binds `T` and `U` to one type, and the call does not relate them: `issues/2026-12-23-a-value-of-one-type-parameter-stored-as-another-is-no-flow-at-the-call.md`. Section 4 gives it to the caller's join, which is the next piece.
- One kind of right program is refused, with an issue and rows that say what turns it green: an element of an array or a slice at its spelled origin (`issues/2026-12-22-the-origins-of-an-arrays-element-type-are-named-nowhere.md`). A second kind, a call's result typed by a type parameter and stored at one (`dst.* = v.pop()`), was refused until the same PR built O3-tv (`plans/backlog/REFERENCES_AND_ORIGINS.md`): the body refuses a parameter's own place in such a result, so the call holds nothing of its arguments' places (`issues/fixed/2026-12-23-a-trait-result-stored-at-a-type-parameter-is-refused.md`).
- The crossed constructor of section 0 does escape: `issues/2026-12-23-a-constructor-that-crosses-the-two-origins-of-a-holder-is-accepted.md` (S1, a sanitizer report), open.
- Step 6 (the by-value subset check) is done: over the 291 rows and 170 probes that expect E0923, no program was refused by it alone, so it is gone.

**H.1 holds as delivered (2026-12-23).** The coordinator had amended it for one evening: a `static` that arrives through a type variable counted as unnamed, because instances that differ only in origins shared one body, so the answer read off one caller's `static` was given to the other. #2706 made the amendment unnecessary: an instance over `static` is its own instance and is checked on its own. The rows `static-part-of-a-type-variable-*` pin the second caller, in either order.

The ruling follows as delivered. The lane log and the scratch paths it names are outside the tree.

**Status: RULED, 2026-12-23, design adviser. Binding for lane `deref-store-root` and for what stacks on it.
Decision: keep the held-origin entries of the branch, delete their rule "a type parameter names no origin", and put
one wall under all of it: a value read through a parameter is never the empty set unless its TYPE says it holds
nothing. No per-variable origin names in this PR. Option (c) is not built now.**

Read on `origin/v0292/deref-store-root` at `2ad6193398` (all of `src/`'s diff against the fork point) and at
`aa0d7991f3` (the head: the revert of `55e42661b6` plus rows), on develop `15bbad2141` for `_call_value_loans` and
`_operand_value_hands_origin`, and the lane's "For the ruling" (`lanes/v93-deref-store-root.md`). Line numbers
below are `src/evaluator/utils.yo` at `2ad6193398` unless they say `aa0d` (then they are the lane's). Nothing was
built, compiled, run under a sanitizer, filed or edited. Probes: `~/Workspace/Yo-wt/coord-logs/v93/dsr-ruling/`
(`p/`, `p2/`, `lane/`; verdicts in `res-p.txt`, `res-p2.txt`, `res-lane.txt`; logs in `out/`).

Binaries, all `yo check` only. **None is `aa0d7991f3`: no binary of the head exists.**

| Name | What it is |
| --- | --- |
| seed | the released v0.2.91, `v92-seed091/bin/yo` |
| dev | `v93-constant-lend-static-logs/bin-4`: the lane's stand-in for develop (develop of 2026-12-23 03:03 plus one lend-of-a-constant change) |
| m12 | the branch at `f3e8ff537f` (before `55e42661b6`) |
| a9 | lane array-origins' `bin-a9`: the branch through `651103e128` plus that lane's work; `55e42661b6` not in |
| a10 | lane array-origins' `bin-a10`: as a9 with `55e42661b6` in |

## 0. Unsound acceptances and regressions met (first, as always)

| Program (`_f`'s body) | seed / dev | branch | Probe |
| --- | --- | --- | --- |
| `a.* = s.v`, `a : &mut &(i32, p)`, `s : &Bx(A)`, at `A := &i32` | E0923 (seed) | **accepted** (a9, a10) | `p/g01-field.rej.yo` |
| the same through `.Some(…)`, a local, `_id(…)`, `s : &A` read by `s.*`, a borrowed `match` payload, a result `Option(&(i32, p))` | E0923 (seed) | **accepted** (a9, a10) | `p/g02`, `g03`, `g04`, `g07`, `g08`, `g12` |
| `a.* = .Some(s.v)` into `a : &mut Option(&(T, p))` | E0923 (dev) | **accepted** (m12) | `p2/x3-var-into-mixed.rej.yo` |
| by value: `a.* = v` (`v : A`), `a.* = s.v` (`s : Bx(A)`) | **accepted** (seed) | **accepted** (a9, a10) | `p/g05`, `p/g06` |
| two variables: `a.v = s.v`, `a : &mut Bx(A)`, `s : &Bx(B)` | **accepted** (seed) | **accepted** (a9, a10) | `p/g13-two-vars.rej.yo` |
| `a.* = Box.new(b.*)` and `Box.new(b.*)` returned, `b` over `q`, the box over `p` | **accepted** (seed) | **accepted** (a9, a10) | `p/k2a-box-store.rej.yo`, `p/k2b-box-result.rej.yo` |
| `a.* = _g(s.*)`, `s : &(&(&(i32, q), r))` into `&mut &(&(i32, q), p)` | **accepted** (seed) | refused (a9), **accepted** (a10) | `p/k3a-third-level-call.rej.yo` |
| **new, not in any list:** `a.* = S2(p, q)(r : s.t, t : s.r, …)`: the two origins of one holder crossed through a constructor | **accepted** (dev) | **accepted** (m12) | `p2/x1-crossed-ctor.rej.yo` (twin `x1b` accepted) |
| `a.r = s.t`, the same crossing by a field store | **accepted** (dev) | refused (m12) | `p2/x4-crossed-field-store.rej.yo` |

Seven rows of the first two lines are the branch's own regression (the lane's "hole 2", confirmed here on other
binaries). The crossed constructor is new. I could not make it escape: two callers I wrote are refused, one by the
caller's flat write-back (`p2/x1d`, E0923 in `outer`), one by E0911 (`p2/x1c`). It is a body accepted against a
signature it breaks, so treat it as an S1 candidate: file it, probe it with a sanitizer, and do not count it
proven. It is the positional class of §9, not this PR's.

What the branch closes, measured: the seed accepts and a9 and a10 refuse (E0923) the filed shapes `a.* = &b.*.*`,
`.Some(b.*)`, `s.r`, a by-value holder returned under another origin or under `static` (`p/o1`–`o5`), a store into
one field of a two-origin holder (`p/d1`–`d3`), a named value into a type-variable place (`p/g24`), `Box.new(&b.*.*)`
(`p/k2c`) and `s.*.*` under the wrong origin (`p/k3c`). That work is kept.

Right programs refused, measured: `xs.push(b.*)` with `b : &(&(i32, p), q)` (seed, a9, a10: `p/f4`), `&s.r.*`
returned as `&(i32, p)` (dev, m12: `p2/f2b`, `p2/f5b`; the filed S2). Both are older than the branch.

## 1. Why 25 rounds did not converge (read from the code)

Three causes, and only the first is a design error.

1. **One answer for two facts.** `_param_part_origin_names` returns an empty list both for a part that holds no
   reference and for a part the definition writes as a type variable; `_param_part_names_no_origin` (17661) and
   its two callers (13189, 13289) turn that into "read, holds nothing"; every sink returns on zero roots
   (`place_write_join`, 17620). The lane says the same. So each new precision rule that produced "no name" for a
   new reason became a silent accept. `REFERENCES_AND_ORIGINS.md` O2 already says the opposite of the branch's
   rule: "a type parameter's instantiation carries one origin into all its occurrences".
2. **Entries replace what develop computed.** At a type-variable field develop falls through to the receiver's
   own place (develop's `_origin_field_into`, the last `match`); the branch returns before that. The by-value
   subset check (`_byvalue_param_subset_check`) was deleted in favour of the entries. Nothing in the design said
   an entry may only be added, so a rule could take a refusal away.
3. **Depth is counted, and one of two nodes that print the same is unmarked** (the lane's N and M). The call
   filter then compensates by pairing pointee with pointee (`_result_reached_names`, `arg_ty`, 15306 on): it
   skips the reference's own origin, which is how `_id(b.*)` lost `q` under `55e42661b6`.

Can option (a) converge as the lane states it (an entry named after each variable)? Not in this PR. A named
variable makes every generic body compare variable against variable, and the values in such bodies flow through
calls whose results are typed by another variable (`.Some(f(v))` with `f : Impl(Fn(T) -> U)` returned as
`Option(U)`). To keep that accepted the checker needs the definition-level type of every expression, which Yo
does not have: a generic body is typed at the instantiation only. That is option (c) entering by the back door.

## 2. The rule

**H. What is read through a parameter keeps the origins the parameter's declared type writes there, and has
three possible answers, never two.**

1. **Nothing**, decided by type only: the value's type at this instantiation hands no origin
   (`_type_hands_origin`, develop `calls/function.yo:6657`) or writes only `static`. An empty list of names is
   never read as nothing.
2. **Named**: one `#held:<origin>` entry per origin the declared type writes at the part read, spelled or
   rigid (the branch's entries, unchanged). An entry is pushed beside what develop computes at that read; it
   never replaces a root.
3. **Unnamed**: everything else, one entry `#held:?` that remembers the parameter it came through. A part the
   definition writes as a type variable is unnamed. So is a read the checker could not follow.

**Sinks** (a store through a parameter or a capture of one, a result, a write-back by a call, a `static` slot):

- a part that writes origin names and no type variable accepts the named entries in its list, nothing unnamed;
- a part that writes `static` accepts no entry;
- a part written with type variables only accepts unnamed entries and no named one (today's
  `_type_variable_store_check`, 17689);
- a part that writes both (`Option(&(T, p))`) accepts named entries in its list, and an unnamed one only beside
  a named one of its list;
- an elided result accepts every entry (O2: it is the union of the parameters); a local accepts every entry.

Refusals are E0923. No new code: the message says which of three cases it is (another origin; a type variable's
value under a spelled origin; "the checker cannot name what this holds").

**W, the wall.** Every sink asks `origin_of`. After its walk, for each parameter `x` (or capture of one) that the
expression mentions in a value position, the result must contain `x` itself, or an entry read through `x`, or
the call that filtered it by its signature. If it does not, `#held:?` for `x` is added. A value position is: the
base of a field, `.*` or index step; a lent place; an operand of a constructor or of a tuple, array or record
literal (the elements #2649's walk visits); an argument the callee's definition lets its result reach (every
argument when the definition is unknown); the value of a `cond` or `match` arm; a block's tail. The walk stops at
a node whose type hands no origin, and does not enter conditions, scrutinees or index operands. A local is not
a mention: its own binding went through the same wall.

**Depth.** The part a read reaches is exact or shallower, never deeper: a shorter path names a superset. When a
`.*` step cannot be attributed (the unmarked node), the read takes the shallower part and the call filter keeps
everything.

**The written side fails the other way.** A written path the walk cannot follow is E0923. Today
`place_write_join` then falls back to every origin of the holder (17639), which over-approximates the
destination.

## 3. Where an origin is read, and which sites compare it

Read (entries are made): `_param_held_into` (15185) through `_param_place_held_into`, called from the field read
(`_origin_field_into`, 13156), `r.*` (`_deref_read_held_into`, 13267), a holder or by-value parameter
(`_origin_held_into` 13066, `origin_held_by` 13037, the atom arm at 12686), a `match` payload
(`origin_held_by_payload_into`, 15478), a lent argument (`lent_value_held_into`), a call's receiver and arguments
(14016, 14078, 12780). These stay. The names come from `_pos_type_path_walk` (15987) over the DEFINITION's slot
(`body_definition_type`, 15633).

W runs in one function, called from `origin_of`'s wrapper (12236) and from the three sink entry points that do
not go through it: `place_write_join` with `held` (17617), `_lend_through_solve`'s held arguments
(`calls/function.yo` 12305), `_binding_held_origins` (`exprs/match.yo` 283).

Compare: `_bind_join_subset_check` (16623) through `_subset_root_names_into` (16676), from `bind_join` (17317),
`place_write_join` (17611) and `_lend_write_back_into` (`calls/function.yo` 12528); `return_check` (19355) with
`_return_check_held_origin` (19547); `ptr-fns.yo` `_held_origin_error` (301) for a projection's result; the
`static` checks (`_static_value_offense`, 17197); `value_origin_names` (16419) for `lend_through`'s step 2; the
capture stores. The lane's list at `aa0d` (its point 4) is the checklist: each must know `#held:?`.

The five sites that drop entries on purpose (`origins_without_held`: 4284, `calls/function.yo` 5089 and 5615,
`initialization-assignment.yo` 1356 and 1436) each need one must-reject row or a sentence in the PR saying why
a `&mut` result, a future or a second-class binding cannot carry what was dropped. I did not check them.

## 4. Generic bodies

- Names are always the definition's: its origin parameters, its rigid elided positions. Never the caller's.
- "Nothing" is decided by the instantiated type. So one body may be accepted at `A := i32` and refused at
  `A := &i32`, with the instantiation trace, as the seed prints for `p/g01` today. That is Yo's model for every
  other error in a generic body (O10, "No implicit bound").
- A type variable's value is unnamed. It may go where the definition writes type variables only, and nowhere a
  spelled origin or `static` is written. Which variable is not compared.
- So two variables instantiated alike exchange values in the body (`p/g13`). That is open on develop too. Its
  owner is the caller, because only the caller sees that `A` and `B` are one type: `lend_through` must relate two
  parameters whose variables' instantiations share an origin-handing part (`_type_shares_origin_part`, already
  written for callees known by type alone). A follow-up with its own S1 doc, not this PR.
- `check ./src` and `check ./std` see none of this: a generic body is evaluated at its callers' types only. The
  gate for std is the lane's 92 controls at `&i32` and `&String`, to be grown (§8).

## 5. Why the alternatives lose

- **(a) as proposed, an entry per variable.** Right in the end, wrong now: §1's last paragraph. It also changes
  what every generic container body means at a reference instantiation, and no binary can measure that today.
- **(b) as a bare wall with no entries** (refuse every store or return read through a parameter that is not a
  bare parameter). Sound, and it refuses std: every borrowing iterator returns `.Some(…)` of a field of `self`
  under a spelled `p`. develop accepts those only through the hole. The entries are the precision that keeps
  them, and g13's gate showed they do (the lane's log: 1011 of 1016 rows, both checks, 198 test files).
- **(c) origins from the value's type.** The right end state and the audit's facts pass. Not buildable on
  today's types: the environment's slot of a parameter has its origins elided, instances that differ only in
  origins share the first one's field types (the reason `_PosScope` exists, 15702), and a generic body has no
  definition-level type per expression. The declared slot plus a path is the part of (c) that exists, and the
  entries are that.

So: (b)'s wall under (a)'s representation, with (a)'s core rule removed.

## 6. What is refused, and the workaround

| A user writes | Verdict | Workaround |
| --- | --- | --- |
| `a.* = s.v` in a generic body, `a : &mut &(i32, p)`, `s : &Bx(A)`; the same by value, by payload, by element, in a capture, as a result under a spelled origin | E0923 | write the destination at the variable (`a : &mut A`, `-> Option(A)`), or spell the element in the source (`s : &Bx(&(i32, p))`) |
| a store into a part the checker cannot follow (inside a type variable, through an unmarked `.*`) | E0923 | take that part as its own `&mut` parameter |
| a value whose origin one arm of the walk lost (`#held:?` at a spelled destination) | E0923, "checker gap" wording | store the read directly instead of through that form, and report the shape; binding it to a local does not help |
| `.Right(s.v)` into `Either(&(T, p), T)`: an unnamed value alone into a part that mixes | E0923 | rare; build the value in the caller |
| still refused as on develop: `xs.push(b.*)` and `_store(a, b.*)` with `b : &mut &(T, p)`, `o.*` of `o : &Option(&(T, p))` as the result, `a.* = xs.index(0).*`, `&s.r.*` as `&(i32, p)`, `&b.*.*` of `b : &(&(T, q), p)` into `p` | E0923 | through a local (`t := b.*; xs.push(t)` is accepted: `lane/fr_vialocal`), or spell one origin for both |
| generic `self.v = s.pull()` and its family; `pullf-pos`, which develop accepts | refused until the loosening | lands right after lane assoc-origin, as `RULING-impl-result-origins-2026-12-22.md` orders |

Honest estimate of new false rejections, none of it measured because no binary has the wall:

- At spelled destinations the wall refuses hole 2 and whatever an arm loses. On g14 the lane counts 89 of 95
  `param-origin-*` rows right, so arms that lose a named entry are few. I expect under ten sites in tests and
  the controls.
- At type-variable destinations nothing new is refused: unnamed is accepted there, as develop accepts it.
- The unmeasured risk is `#held:?` entries appearing in locals of generic bodies at reference instantiations,
  where there were none: a local with entries is treated differently (`_is_bound_reference_value`, the E0912
  quirk of `p2/g05b`). Only the controls can show it.
- `Option(&A).copied()` and `.cloned()` at a reference `A` must stay accepted. They need the exact depth of
  `r.*` on a payload; at `aa0d` that is one narrow case the lane calls unproven.

**The count that changes the plan.** W first runs as a census (a knob prints each `#held:?` it makes). If more
than about 15 distinct sites in std, `src/`, the test suite and markdown-yo are right programs whose arm cannot
be fixed in a day, stop and tell the coordinator; the fallback is the lane's alternative 3 for the seven
regressions (put the receiver's place back for a type-variable part) with W limited to non-generic bodies. Do
not weaken the sink rules to make the count fit.

## 7. What survives, what goes

Survives: the entry and its consumers (`_held_origin_entry` and the `#held:` branches of the sinks); the path walk
and `_PosScope`; `body_definition_type`, `param_held_slot`, `written_holder_slot`, `param_capture_slot`;
`_written_part_origin_names` and `651103e128`; the payload path (`_binding_path_into`); the caller join
(`5bd7a6f949`, `f3e8ff537f`, `LentValue`); `_type_variable_store_check` as the type-variable clause of the sink
rule; `5be630bf3a`; `2dcbf38343`; every row.

Goes: `55e42661b6` (done in `aa0d`); `_param_part_names_no_origin`, `_param_read_names_no_origin` and their
uses, with the sentence "a type parameter names no origin" in the plan and in
`REFERENCES_AND_ORIGINS.param-held-origin` (halves of `d69e73c8c2` and `2bdc74b47b`); the pointee-with-pointee
start in `_result_reached_names`; the fallback to the whole holder's names on the written side. Comes back:
develop's by-value subset check, beside the entries, until the differential gate of §8 shows it redundant.

Beside the other lanes:

- **assoc-origin lands first**, then this, then the loosening. Unchanged.
- **Rule O** (`v0292/ref-place-origins`) asks what a parameter's slot holds (`_slot_held_into`). After the
  rebase it calls the one generator (`_param_place_held_into`) and passes through W; it gets no second one.
- **`v0293/array-origins`** uses `_names_at_kept_positions`, `callee_written_type`, `body_definition_type` and
  `lent_value_held_into`: all stay. It touches nothing that goes. It needs two things said: `origin_parts` gives
  no part for a type variable, so "unnamed" comes from the walk's own `SomeT` arm; and W's list of value
  positions must use `origin_parts` once that lane lands, so an array element is a value position.
- **develop's #2649** calls `origin_of` on operands (`_value_loan_entries_into`). A `#held:` root has no
  variable, so by reading it overlaps no place there. One must-accept row pins it (§8).

## 8. The plan

Order matters: rows and the census before any sink changes.

| Step | What | Size |
| --- | --- | --- |
| 0 | Rows only. Move the lane's `T/` set and my `p/`, `p2/` rows in; write `mono.sh`: every row, probe and test file under a develop binary and the branch binary, listing each program develop refuses with an origins code and the branch accepts | no `src/`; about 40 rows; half a day |
| 1 | Delete "names no origin"; restore the by-value check; the written side refuses an unfollowable path | about +60 / -120 lines |
| 2 | Depth: the lane's proposal 2 (mark the node `helper.yo` 856 builds, no star counting); the call filter pairs slot with part from the top and keeps everything on a shape mismatch or an unattributed `.*` | about +80 / -40 |
| 3 | W as a census: the value-position walk, the accounting, the knob, a line in `check-origin-sinks.sh` | about +220 |
| 4 | Read the census on the test suite, the controls, `src/`, std, markdown-yo; classify each site as hole, arm bug or right program; fix arms | one build; size by the count |
| 5 | Sinks know `#held:?` (the five clauses of §2); the three messages; W becomes an error | about +120 / -60 |
| 6 | Gates, docs (en-US and zh-CN), the `DECISIONS.tsv` row reworded and a new row for the wall, issue docs: hole 2's older half, two variables (open), the crossed constructor (candidate), hole 3 if step 2 did not close it | no `src/` |

About +480 / -220 lines of `src/`, two builds at least. Follow-ups, each its own PR: the loosening
(`v0293/dsr-loosen`, after assoc-origin); the caller's join across two variables (about +40 in
`calls/function.yo`); per-variable names, only with the facts pass.

**Done when:**

Must reject (E0923 unless said): the 95 `param-origin-*` rows; `R/param-origin-type-var-{field,call,result,
by-value,payload,element,array,field-array,capture}`; `p/g01`–`g08`, `g12`, `p2/x3`; `R/param-origin-call-result`,
`-call-returned`, `-inner-call-{param,local,payload}`; `p/k2a`, `k2b` (`Box.new(b.*)`), `p/k3a`, `k3b`, `k3c`;
`p/d1`–`d3`, `p2/x4`; `p/g24`; `p/g21` and `p2/h2` stay E0911 at the caller; a level matrix for the call filter:
the reference's own origin, the pointee's, one nested, a type-variable position, each for a lent place, a
reference passed bare and a by-value holder.

Must accept: every `-pos` twin; `R/param-origin-type-var-same` and `p/g20`, `g22`, `g23`; the swap through two
`&mut`; `Option(&A).copied()` and `.cloned()` at a reference `A` and the 92 `std_*` controls; `p/f1`, `f3`,
`f6`, `p/d1-field-dest.ok`, `p/k2a-box-store.ok`, `p/k3a-third-level-call.ok`, `p2/m1`; a borrowing iterator's
`next` and a map's `entry` at a reference element; `(s.r, clear(&mut local))` beside #2649's own row.

Gates: `mono.sh` empty, or each line a listed right program with a sanitizer run; the census with no
unclassified line; `check ./src`, `check ./std`; both corpora; `check-origin-sinks.sh` plain and `--totality`;
the controls grown to each exported generic std function that stores or returns, at `&i32` and `&String`;
markdown-yo's check.

`R/param-origin-type-var-two` and `p/g13` are not in this PR's gate: they wait for the caller's join.

## 9. The lane's four questions

- **(a) 1 or 3?** Neither as written. W gives back develop's seven verdicts and closes the older half by
  refusing at spelled destinations; no entry is named after a variable. Proposal 2 is adopted (step 2).
- **(b) The older halves?** In this PR: one wall closes by value, payload, element and capture, and the rows
  exist. Two variables is a follow-up with its own S1 doc.
- **(c) Does hole 3 block?** It must be refused, not made precise: "exact or shallower" does that. If step 2
  cannot close it, the PR still lands, because develop has it too, with its S1 doc open. It blocks only if the
  branch accepts a form develop refuses, which `mono.sh` shows.
- **(d) Is "cannot name it" its own state?** Yes. That is the ruling.

## 10. What stays open

- Two type variables instantiated alike (`p/g13`): the caller's join.
- Position inside one value: a root set is flat, so a constructor that crosses two origins of one holder is
  accepted (`p2/x1`), and an unnamed value beside a named one passes a part that mixes. Only relating two types
  position by position closes it, which is the audit's facts pass.
- A type-variable destination accepts `#held:?`, so a named entry an arm loses on its way there is as on
  develop.
- The right programs of §6 that stay refused.
- Whether a body can reach inside a type variable's instantiation (`s.v.0` at a tuple); the wall refuses the
  write either way.

## 11. Not verified

- No binary has `aa0d7991f3`. "The head equals m12 for calls" is the lane's reading.
- The crossed constructor's escape. `Box.new(b.*)`'s cause. Whether `#held:` roots are inert in #2649's walk.
- The five `origins_without_held` sites.
- Every count in §6 is a judgment. The sizes in §8 are judgments.
- `p/g09`, `g10`, `g11`, `p/k2d`, `p/f2`, `p/f5`, `p2/x2`, `p2/g11b`, `p2/h1` and the lane's `rd2` set failed
  for reasons of their own (a probe error, or an unrelated rule) and show nothing.
- dev is not today's develop tip.
