# The loan-facts pass: its facts, the lowering, the solver and the two ledgers

**Status: the pass and the tree checker must both accept a program (§8.5, item 2a), as since v0.2.95. A body without a
verdict of the pass is an internal compiler error.** The tree checker was deleted on 2026-12-31 (`18ec5230b2`) and put back
on 2027-01-02, before any release without it: two independent readers found wrong programs that the pass accepted and v0.2.99
refuses. The text below is the design of 2026-12-23, step B0 of
[`VERDICTS-130`](../verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) §5 (v0.2.94). B1 (the fact
builder, behind a knob) and B2 (the solver) build it in v0.2.95, B3 runs it beside the checker on every develop
battery, and it decides nothing before B4, which is v0.2.96 (the second amendment below; until 2026-12-23 these were
v0.3.1, nightly, and the first theme after v0.3.3). B0's gate, the adviser's verdict, was passed on 2026-12-23:
accept with twelve corrections, all applied in this text (§10 says where). Registry rows: `LOAN_FACTS_PASS.B0`,
`LOAN_FACTS_PASS.B4`, and `LOWERED_IR.L-D8` for the schedule.

> **Amended 2026-12-23 ([`LOWERED_IR`](LOWERED_IR.md) L-D3, §4.3):** B1's builder writes the body tables of the
> lowered form YIR, and the pass derives its facts from them. Seven things change here, and no rule of §5 or §6:
> the tables `local`, `place` and `step` are YIR's, in `src/yir/` (§2 "Files", §3); `relate` is called by a
> function over a finished body, so a `call` step carries the definition's id and its type arguments (§3, §4.6);
> the builder lowers any body, and "a body that holds no loan" is skipped by the knob's default, not by the
> builder (§2); a sub-expression that owns a value with drop glue, calls or can trap gets a temporary too (§2);
> the place-type check and the `move`/`copy` check are rules V3 and V7 of YIR's validator, which B1 runs with V1
> to V7 and V9 to V11 (§8.3); the limit of 8,000 lines no longer sends the facts to codegen's emission points,
> and the checkpoint reports the drop comparison with the line count, for which `YO_DROP_TRACE` lands before it
> (§8.4); the routed rejections may land first, as their own PR. The step kinds of §3 are a subset of YIR's
> statements; `check` and the rvalues `prim`, `cast` and `opaque` are YIR's own and the solver reads none of them.

> **Amended 2026-12-23, second time ([`LOWERED_IR`](LOWERED_IR.md) §14, L-D8): the pass comes before v0.3.0.** The
> maintainer asked for the whole lowered form before v0.3.x. For this file that means, and no rule of §5 or §6
> changes: B1 and B2 are v0.2.95; B3 is a job of every develop battery, not a nightly one; **B4 is v0.2.96**, with
> the gate of §8.3's new row; the builder is the directory `src/evaluator/yir-build/` with one file a family of
> forms, and it lowers each form complete (YIR's `opaque` is not used for a body that does not suspend), so "`build.yo`"
> below reads as that directory; `scripts/check-loan-facts-kinds.sh` (§4) is `scripts/check-yir-kinds.sh` over
> `yir-build/kinds.yo`; the routed rejections (§2) and `YO_DROP_TRACE` (§8.2) land first, in v0.2.94, before the
> builder exists; `src/evaluator/loans/` may import every file of `src/types/` but `env-lookup.yo` and
> `flowability.yo`, which reach the evaluator. A body's key is its root node with the instance beside it, not a
> function id (§2, corrected). The row `p = e` of §4.1 no longer takes the emitter's order, which was an S1: the
> right side is evaluated, then the old value is saved, then the store, for every kind of place (§4.1, §5.1,
> §5.3, corrected). §4 was checked against the census of the 266 heads that the `yir-kinds` lane made
> (2026-12-23): 22 findings, all taken, each marked "(kinds *n*)" in §4.1 to §4.3 where it changed a row or added
> one. §12 is new: what happens to an open S1 until B4, and the open S1
> docs classed.

Touches: VALUES_AND_OWNERSHIP.50, VALUES_AND_OWNERSHIP.25

Both rows change when the pass decides (B4), and not before: decision 50's five functions then run on the facts, and
decision 25's join over reaching definitions gains the kill.

The rules it enforces are the design's: [`REFERENCES_AND_ORIGINS`](REFERENCES_AND_ORIGINS.md) O1 to O10 and
[`BORROW_CHECKER_COMPLETENESS`](BORROW_CHECKER_COMPLETENESS.md) §2 to §4. This file changes where they run: on facts
built from a finished body, not inside AST evaluation. Read on `origin/develop` `839773d6e6`, and again for the
review on `8d0c1cf222`, whose counts these are; every file and function named below is of those commits. §9 lists
what was read and not run.

## 1. The choices, and where they go beyond the ruling's sketch

1. **The facts are built in the evaluator, at the end of each body**, from what codegen reads (`ExprInfo`, the recorded
   lowerings, the drop lists). Not from codegen's walk: `yo check` must report the verdict, and codegen sees only
   reachable instances (§2).
2. **An origin variable belongs to a position of a local's type**, not to an expression. A value's origin is never
   computed from the roots of an expression, so "the walk returned an empty set" cannot be written (class O).
3. **A loan's mode is the mode of the `ref` step that made it**, never the mode of the reference that holds it
   (VERDICTS-18 §B). The cell-lent `shared_loan` flag needs no fact of its own (§6.2).
4. **A covariant relation between two types is a flow at its step. An invariant one is an equality for the whole
   body.** The ruling wrote "exact under a `&mut` pointee or a cell" as flows. That is not enough: a store through
   `t := &mut holder` three statements later must reach `holder`'s set, and a flow made at `t`'s binding has passed
   by then. An equality costs one condition on the kill of a holder's contents (rule H3). *New in this document.*
5. **A closure, `io.async`, `gen` or `coro` literal is related to the slot it fills, at the literal, and the slot
   is opaque**: one origin position, which holds what every capture holds. What the literal's body puts from one
   capture into another is a flow at the literal, so the body is solved first and hands over those pairs; that is
   the one fact that crosses two bodies, and it is VERDICTS-37's capture-store join (§5.6). *New in this document;
   until 2026-12-26 the literal made every pair the types allow, and nothing crossed.*
6. **Two access depths** (storage and deep), after rustc's three. They are what tells `r` from `r.*` (class P) and
   what a kill rests on (§5.3).
7. **An assignment's old value is a local**, saved after the right side is evaluated, and it is the assignment
   expression's value (§4.1). *New in this document, from the review. It read "saved where the C saves it" until
   the correction of 2026-12-23 in §4.1.*
8. **The pass keeps Yo's present place precision** (a path is cut at an index and at an owning handle's `.*`), so
   that B2's gate compares rules, not precision. Kills and liveness along the paths are the two places where it is
   more precise on purpose (`a2`, `a3`, `a7`, `e1` of the ruling).

None of the three rules the ruling named as reasons to stop fails to fit: the `Rc` handle entries of O9 are a path
step, the cell-lent shared loan is choice 3, and the capture rules are choice 5 (§6). What threatens the plan is
size, not expressiveness: §8.4. What does not fit, and stays in the evaluator, is listed in §6.6.

## 2. Where the pass runs

- **Hook.** `evaluate_begin_expression` (`src/evaluator/exprs/begin.yo`) with
  `is_evaluating_function_body_begin_block`, after `_evaluate_begin_expression_impl` returned without an error and
  **before** `scope_release_body`, which releases the recorded envs of what the body evaluated. Every body comes
  through it: a function's definition (`calls/function-type.yo`), a closure or `io.async` literal
  (`values/anonymous-function.yo`), a specialization (`calls/comptime-fn.yo`).
- **A literal's body is lowered when the enclosing body's builder reaches the literal**, not at its own end: its
  capture record, each capture's mode and whether the literal borrows are decided after its body's evaluation
  returned (`values/anonymous-function.yo`: `transfer_captured_variables`, `closure_literal_is_borrowed`,
  `create_capture_type_and_value`), so its `captures` local has no type at the hook. The recorded envs of nested
  literals are kept until the outermost body ends. A closure body evaluated again at a call
  (`calls/closure-type.yo`) is lowered again under its key; B1 reports a body whose two evaluations give different
  facts.
- **The checker's rejections are recorded, not raised, under the knob.** Every rejection is an `.Err` that ends the
  body's evaluation (`raise_flow_violation`, `src/types/flowability.yo`; `_raise`, `builtins/gen.yo`), so without
  this the hook never sees a body the checker rejects, and no line can say `checker=E0911 pass=…`. Under
  `YO_BORROW_FACTS` a rejection whose code the pass owns (E0910, E0911, E0912, E0923, E0942) goes through one
  function that records it for the body (code and token) and lets evaluation go on. A `grep` of those five
  constants finds about 90 sites in nine files of `src/evaluator`; the routing is B1's work (§8.4). Whether evaluation
  always completes after a muted rejection was not known; it is measured in §8.1. A body that then fails is a
  counted skip. A rejection raised where no body is open (a signature against its trait) is not recorded.
- **A body's key** is `(function id, specialization id, the impl's generic bindings)`: one fact set per type
  instantiation, as the checker checks today. The instantiations of a generic impl's method share one function id
  (`SpecializingFunctionInfo.impl_bindings_sig`, `context.yo`). Origins are not part of a specialization's
  identity. A body evaluated twice replaces its facts.
  **Corrected 2026-12-23 (found by the drop-trace lane, by reading; the coordinator's decision):** a function id
  cannot join the evaluator's hook with codegen. A concrete body is evaluated under a throwaway function value
  with a fresh id (`flow_fv` in `calls/function-type.yo`; `dg_fv` and `dgc_fv` in the trials), and a
  specialization's context holds the original's id. So **the key is the body's root node**, printed
  `<module>:<row>:<col>#<node>`, **with the instance as a separate field** (the specialization and the impl's
  generic bindings). `#<node>` is a number of one process, so a row of a ledger names the position and the
  instance and not the node. `body_key` is a function of `src/yir/body.yo`, and the knob's lines, the drop trace
  and both ledgers print what it returns. The join over a corpus has not been run yet.
- **Skipped, and counted in the report:** the body of a function that a compile-time call executes
  (`FuncOrAsyncBlockCtx.executed`; not the method that a type constructor's call defines, nor an instance that such a
  call was the first to ask for: each is a body of the program); a definition-time trial
  of a generic body whose type variables are abstract (its specializations are lowered; checking it uninstantiated
  is the v0.3.1 item `issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md`, a
  later step on the pass); under the knob's default (`YO_YIR=loans`), a body with no write to a read-only place, no `ref` step and no parameter or
  local whose type has an origin position ("no facts for a body that holds no loan"; `YO_YIR=all` lowers it, for
  the drop comparison and YIR's coverage); a body whose evaluation failed with an error the pass does not own
  (a test that expects a type error, or a body that fails after a muted rejection), and a body inside the argument
  of a `comptime_expect_error` (`skipped: expected error`; 3 in the std survey of 2026-12-25); a body with a local
  whose type is an `Impl(...)` that is not known yet, because the body binds the result of its own recursive call
  (`skipped: unresolved Impl`; 31 there). The last is a real body and not a trial: the loan pass judges it (since
  2026-12-26; no rule of it reads a hidden type), and before the C is printed from YIR, each such body is lowered
  once its hidden type is known.
- **A drop is a call that nothing in the program writes**, so nothing asks for the instance of a generic `Drop`. The
  lowering notes the types of each judged body's locals (`owe_drop_of`, `loans/owed-drops.yo`), and the end of the program's
  evaluation evaluates the destructor of each (`judge_owed_drops`, `values/drop-glue.yo`), whose bodies hold values again. Codegen asks the same
  question of the types it meets (`type_has_own_drop_glue`). A process that evaluates a module a second time (`yo fix`, `--watch`, the
  editor) judges no such destructor from then on (`owed_drops_stop`): a part of the first evaluation's instances is gone.
- **Test bodies are evaluated by `yo test` only**, so B1's coverage gate and B3's job run the language tests with
  `yo test`, not `yo check`.
- **Knobs.** `YO_BORROW_FACTS=1`: build, solve, and print one line per body,
  `[loan-facts] <key> instance=<i|-> checker=<ACCEPT|code@token> then=<code@token> … pass=<ACCEPT|code@token:rule>
  pass-then=<code@token:rule> … [skip=<reason>]`, and no line when both sides accept (§8.1). `YO_BORROW_FACTS=dump`: the facts too,
  as YIR's dump ([`LOWERED_IR`](LOWERED_IR.md) §6) followed by the pass's tables. `YO_DROP_TRACE=1` (codegen): one
  line per emitted drop and per temporary's end (§8.2). With no knob the pass does not run and costs nothing.
- **Files.** `src/yir/`: `body.yo` (the tables `local`, `place`, `step` and the regions), `dump.yo`, `validate.yo`.
  `src/evaluator/yir-build.yo`: the lowering, which imports the evaluator (`build.yo` below is this file).
  `src/evaluator/loans/`: `facts.yo` (the pass's own tables, keyed by YIR's ids), `relate.yo` (types to origin
  positions, the one type walk), `derive.yo` (from a finished body to the facts), `solve.yo`, `report.yo`. The
  loans directory imports `src/yir/` and `src/types/` and nothing of the evaluator, and the solver imports `facts.yo`
  only (no script checks either).
- **Nothing recurses over an expression in the solver.** The builder is one recursive walk of the body; every
  sub-expression whose type has an origin position, that is lent, that owns a value with drop glue, or whose
  evaluation calls or can trap, becomes a temporary local. A walk of types
  carries a visited set keyed by type id, and has no depth bound: a bound that is hit aborts (class W).

## 3. The facts

Per body. All ids are dense indices of the body, so no table is shared by two bodies (class I). The first three
rows are YIR's body tables ([`LOWERED_IR`](LOWERED_IR.md) §5), which the builder writes; the rest are the pass's,
derived from a finished body.

| Fact | Fields | Notes |
| --- | --- | --- |
| **local** | id, kind, type, declaration token, the step range of its storage | kinds: `param`, `named`, `temp` (a sub-expression's value), `hidden` (a `for` cursor or source, a step pin, a `match`'s scrutinee, `keeps` and `unbound` parts, a `try` payload), `old` (the value an assignment replaced), `captures` (the capture record of a literal's body), `result`, `global` and `global-mut` (a module-level binding the body names) |
| **place** | local, path | steps: `field(i)`, `payload(variant, i)`, `index`, `deref-ref(&)`, `deref-ref(&mut)`, `deref-own(Box\|Rc\|Arc)`, `deref-raw`. A user `Deref` impl is a call of its projection, not a step |
| **step** | id, kind, operands, successors, token | kinds below; ids are in emission order, and only a loop's `jump` goes backwards |
| **loan** | id, the `ref` step, mode, place, activation step | the activation step is set for a two-phase `&mut` (a call's argument or receiver) |
| **origin variable** | id, owner | owner: a position of a local's type, or a **named** origin of the body: a declared `generic(p : Origin)`, a parameter's elided position (O2: rigid), a result position, a capture's position, a closure parameter's per-call origin, a coroutine's per-resume origin, `static` |
| **flow** | from, to, step | `from ⊆ to` holds from that step on (covariant positions) |
| **equality** | a, b | the two variables are one for the whole body (invariant positions) |
| **lent** | step, variable | the variable, which that step made, holds a place lent for that call alone: the own reference of a parameter of a function slot (`x` of `Fn(x : &T) -> T`), which whatever fills the slot may use during the call and no longer (N5; added 2026-12-25) |
| **known** | named N ⊆ named M | what the signature grants: the same name, O2's result union, a spelled union `(p, q)` |
| **bound** | variable, places | a local's spelled origin (`(ra : &(i32, x))`) or a container's declared union (O6): only loans of those places may flow in |
| **recorded rejection** | code, token | what the checker rejected in this body (§2); not read by the solver |

Step kinds:

```text
assign(place, use(operand))                  operand: copy(place) | move(place) | const
assign(place, ref(mode, place))              makes one loan
assign(place, aggregate(type, operands))     a struct, variant, tuple, array, capture record
assign(place, call(signature, operands))     the signature is the DEFINITION's, with its origin parameters
read(place)                                  a discriminant or a condition
drop(place, why, uses-origins)               why: scope | exit | old-value | arm | statement | consume
storage_dead(local)
branch(targets) | jump(target) | return | diverge
suspend(await | yield, what ends here)
```

**As built, 2026-12-23** (`src/yir/body.yo`, the interface lane's draft; the adviser read it and these stand):

- **An `assign` may have no destination**: a call, or another rvalue, evaluated for its effect, whose type is
  `unit` or `never`. No type is related for it.
- **A discriminant is an rvalue**, the index of the variant in declaration order, a `usize`. `branch` is two-way
  on a `bool` or n-way on that index. `read(place)` is left for an access whose value no statement uses.
- **`suspend` carries its value and its destination**: `suspend(kind, state, value, dest)` (§4.1, the rows of
  `io.await` and `yield`). Its accesses are, in order: the value's (a move of the future, a move or copy of the
  item), the suspension, then the store to `dest`. The rules of §5.5 judge the loans that are live after the
  value's access and before that store, and the store is an `assign` to a whole local like any other (H3, H4).
- **`suspend` has no "what ends here" field.** It meant the per-resume origins that end at the suspension (C16).
  It is derived: at a `suspend(yield)` of a `coro` every named origin of kind per-resume ends, since the one for
  this `yield`'s value begins only when the resume argument is assigned after it. For an `await` and in a `gen`
  nothing ends. §5.1 and §5.5 say what the solver does with it.
- **A parameter, the result, the capture record and a global have no `storage_dead`.** Their storage is the
  caller's, the frame's or the program's. A by-value parameter with drop glue still has its `drop` statement,
  last among the exit's drops (§4.4), and that drop is what a live loan of the parameter conflicts with; a loan
  of a parameter that outlives the body has reached a named origin, which is N2.
- **A `panic` is a call of the run time and then `diverge`**: `call runtime(Panic)(message, location)`.
- **A function a body calls carries two signatures**: the definition's, with its origin parameters, which §4.6
  reads, and the one instantiated at this use, which YIR's rule V4 checks.

`move` or `copy` is decided by the position and the type, as
[`VALUES_AND_OWNERSHIP`](../reference/VALUES_AND_OWNERSHIP.md) §2 states it: at a move point a value that is not
`Copy` moves. The move checker (E0901, E0907) stays where it is. `uses-origins` is `type_reaches_user_drop` of the
dropped type (O3, "Drops that use no root"): only then does the drop read what the value's references point at.

**From a type to its origin positions** (`relate.yo`). `positions(T)` lists the origin positions of `T` in one fixed
order, by one `match` over the type constructors with no `_` arm: a reference has its own position and then its
pointee's; a struct, enum, tuple, array, `Box`, cell and container have their arguments' and fields' (corrected
2026-12-24: a struct's or an enum's are its arguments', then one for each thing it holds and names nowhere, an
elided `&` of a field or what a closure in a field holds, since O2 gives each its own origin; a field's
positions *are* some of these, so the type of a place is read with `part`, which says which. An elided `&` whose type
is an argument's too is the field's own when the constructor marked every origin of that argument, since a mark is
then in each field that names the parameter; without the marks it stays the argument's; `_mark_told`, added
2026-12-27); a type
variable and `Self` have the positions of what they are bound to, and in a signature they are opaque (one set of
positions for all occurrences of the variable); a literal's capture record has its captures' positions; a value
seen through an opaque type (`Impl(...)`, `Dyn(...)`, a `Future`, a generator's type) has one position, "what it
holds"; a module-level binding's positions are `static` (E0909 forbids any other). `relate(A, B, variance, step)`
walks two types of one shape and emits a flow per covariant pair and an equality per invariant pair; relating a
capture record to the opaque slot it fills sends every capture position into the one position, by a flow or, for
an invariant capture position, an equality (§5.6). Invariant (O3 step 3): under a `&mut` pointee, under an
`UnsafeCell` payload (so every std cell), in a function type's parameter position, and a constructor's origin
parameter whose fields place it so. A type's reference to itself carries no arguments, and it is the type over its
own origins, each at its place: `recur` with any other is E0958 (2026-12-26). Two types of
different shapes that no named rule relates **abort the builder**: the evaluator typed a node
wrongly, and an empty relation would hide it.

## 4. The lowering

The AST has two node types, `Atom` and `FnCall` (`src/expr.yo`); a "node kind" is the head of a `FnCall`. The
builder classifies a node with one function whose arms are the heads `_evaluate_expression` routes
(`src/evaluator/exprs/dispatch.yo`) and whose last arm is "an ordinary call". A head that is in neither §4.1 nor
§4.3 aborts with the head's name, and `scripts/check-loan-facts-kinds.sh` fails when a `BK_*` or `BF_*` constant
of `src/expr.yo` is in none of the builder's lists. `if` and `for` are gone before the evaluator runs
(`desugar_if_calls`, `_desugar_for_call`), and macros no longer exist.

**Corrected 2026-12-23 (kinds 22).** The script is `scripts/check-yir-kinds.sh` over
`src/evaluator/yir-build/kinds.yo`. `src/expr.yo` has 266 head constants on `177afb9393` (61 `BK_*`, 205 `BF_*`),
and the dispatch names three more heads by a literal with no constant: `->`, `=>` and `assert`. The script
covers the constants and those three, or a closure literal would be in no list. A head that is not a builtin's
is an ordinary call only when its callee evaluated to a function that is not a builtin; any other unknown head
aborts. Five builtins have a constant and no caller (`__yo_noop`, `__yo_drop_array_element`,
`__yo_drop_tuple_element`, `__yo_dyn_drop`, `__yo_sometype_drop`: the first is declared in the prelude,
the last four are named only by rejection tests): `kinds.yo` classes them "not written", which aborts if one
is met, and they get no lowering.

### 4.1 Run-time forms

| Node | Evaluated by | Steps |
| --- | --- | --- |
| a literal; a node whose `ExprInfo.value` is a compile-time value | `dispatch.yo` | a `const` operand, no step |
| a constant only the C compiler knows (kinds 2, 3, 4): `size_of(T)` and `align_of(T)` when `T` holds an `extern` type; `type_id(T)`, always; a `::` in a body whose value is one of these (`n :: size_of(opaque_t);`) | `builtins/sizeof.yo`; `codegen/exprs/sizeof.yo`, `typeid.yo` | a `const` operand that names what it is (the size of `T`, its alignment, its type id) and has no value in the evaluator; no step, and no origin position. The C is `sizeof(T)`, `_Alignof(T)` and the address of a static per type. A read of such an `n` is the constant itself. §4.3 listed these as forms with no code |
| `(x : T);` (kinds 5) | `exprs/binding.yo` | a `named` local with no value: its storage begins and nothing is assigned. YIR's rule V7 refuses a read before the first whole assignment |
| an identifier | `exprs/identifer-and-operator.yo` | the place of its local. In a value position `copy` or `move`. A module-level binding is a `global` local (unmarked: a `ref` of it makes no loan, and the reference's position gets nothing, which is R-GLOBAL's ∅) or a `global-mut` one (decision 18 rule 3, §5.5) |
| an identifier that names a reference binding | the same; `Variable.ty` is the **pointee**, the binding's own type is `variable_slot_type` (`src/env.yo`) | one atom `r` has three readings, told apart by records keyed by the node's id: the binding's own slot, the place `r` (`is_reference_self_place`: the operand of `&r`, a `&&T`); the reference value, `copy(r)` or `move(r)` (`is_reference_read`); and otherwise the referent, the place `r.deref-ref`. The local's type in the facts is the slot type |
| `e.f`, `e.*` | `exprs/property-access.yo` | a path step. `.` through a reference adds `deref-ref` first. `.*` is `deref-ref` on a reference value, `deref-own` on `Box`, `Rc`, `Arc` (`deref_is_owning_handle_step`), `deref-raw` on a pointer, and a call of `deref`/`deref_mut` for a user impl. On a reference **binding** a written `r.*` has been rewritten to the atom `r` (`note_reference_deref_site`), so it is the row above. A receiver that is not a place is assigned to a temp first |
| `&p`, `&mut p` | `dispatch.yo` (`BK_REF`, `BK_BORROW_MUT`) | `t = ref(mode, place)`. A non-place operand is a temp first (R-TEMP). On a place of reference type the loan is of that place itself (VERDICTS-127): `&r` is `ref(&, r)` and `&r.*` is `ref(&, r.deref-ref)` |
| `xs(i)` | `calls/index-trait.yo` | a builtin array or slice: an `index` step. Otherwise `t = call(index \| index_mut, ref(mode, xs), i)` (`index_method_value`) and the place `t.deref-ref` |
| `__yo_array_index(p, i)`, `__yo_str_byte(s, i)` (kinds 9) | `codegen/exprs/inline-fns.yo` | a `check(bounds)` of the index against the length, then an `index` step: the element's place, or for a `str` a `u8` read |
| a fat reference taken apart or built (kinds 8): `__yo_slice_len`, `__yo_str_len`, `size_of_val`, `align_of_val`; `__yo_slice_ptr`, `__yo_str_ptr`; `__yo_slice_from_raw_parts`, `__yo_str_from_raw_parts` | `builtins/sizeof.yo`, `inline-fns.yo` | the first four read the reference's metadata: `len(place)` or a `prim` of the operand, no origin. The two `_ptr` forms give a raw pointer: no loan, no origin. The two `from_raw_parts` forms build a reference out of a raw pointer and a length: a `prim` whose result has the origin positions its result type spells, and no loan flows into them (unsafe code is outside the model). That `__yo_str_from_raw_parts` returns `&(str, static)` is the kinds lane's reading and was not re-read |
| `x := e`, `mut(x) := e`, `(x : T) = e` | `exprs/initialization-assignment.yo`, `evaluate_annotated_reference_binding` | `x = use(e)`. A spelled origin in `T` is a `bound` |
| `y := &p`, `y := &mut p` | `_evaluate_inout_local_binding` | `y = ref(mode, p)`. A re-point's step pin is a `hidden` owning local declared beside `y` (`record_local_borrow_step_pin`); the pinned handle is the `lowered_to` of the binder node |
| `{ a, b } := e`, `(a, b) := e` | `runtime_destructurings`; `_evaluate_lending_destructuring` | one `assign` per name from the source temp's `field` or `payload` path: a move or copy, or a `ref` in the lending form |
| `p = e` | `exprs/assignment.yo` | `t = e`; `old = use(move p)`; `p = use(move t)`; then `drop(old, old-value, uses-origins)`. **One order for every kind of place: the right side, then the save, then the store.** `old` is a local: the temp the `=` node names (`ExprInfo.variable_name`), and it is the assignment expression's value. It is dropped right after the store when the statement's value is unused (`_drop_unused_old_value_now`, `lookup_immediate_old_value_drop`), else with its block. The depth of the save is in §5.3. `old` is left out only when the type has no drop glue and the value is unused. **Corrected 2026-12-23 (the coordinator's ruling).** This row read `old = use(move p)` first, "where the C makes it: before the right side for a plain place, after it in a state machine and for a place whose evaluation runs a call". That order of the emitter is an S1: in `s = { s = String.from("b"); String.from("c") }` the value saved first is freed by the inner assignment and again by the outer one. The emitter is being fixed to this row's order, in a lane. The row no longer describes the C as it was, so until that fix lands a difference here is a `codegen-bug` row of `DROPS.tsv`, not a `facts-wrong` one. The place's own operands (an index, a call that yields the place) are evaluated where the evaluator's recorded order has them; the row fixes the three steps |
| `cur = &p`, `cur = &mut p` | `evaluate_local_borrow_repoint` | with a step pin, in codegen's order (`generate_local_borrow_repoint`): `t = call(clone, ref(&, handle))`, `drop(pin)`, `pin = use(move t)`; then `cur = ref(mode, p)` |
| `a = m`, `r = e` on a reference binding | `evaluate_reference_repoint_by_move`, `evaluate_reference_assign` | `a = use(move m)`. R-ASSIGN's `r = e` is recorded as the block `{ t := e; r = t; }` (`lowered_to`) |
| `{ … }` | `exprs/begin.yo` | the statements in order; the tail is assigned to the block's result temp; then the block's drops and `storage_dead`s (§4.4). A one-expression block shares its node id with its tail, so the two drop lists are concatenated |
| `cond` | `exprs/cond.yo` | per arm: the condition as a one-expression block, `read`, `branch`; the arm assigns the result temp. An arm the evaluator decided at compile time (`case_executed`) is the only one lowered |
| `match` | `exprs/match.yo`, `pattern-compile.yo` | §4.5 |
| `while` | `exprs/while.yo` | `while_code_args`: the condition (a one-expression block), `branch` out, the body, the step, `jump` to the head. The clauses emit nothing. `break` and `continue` run their exit drops, then `jump` (a `continue` to the step). A loop unrolled at compile time is its `comptime_unrolled_bodies` in sequence, with no back edge |
| `a && b`, `a \|\| b` | `builtins/and-or.yo` | `read(a)`, `branch`; `b` in its branch, with the drops of the temporaries it made (`lookup_skipped_operand_drops`) inside that branch |
| `return(e)`, a body's tail | `exprs/begin.yo` | `result = use(e)`, the exit drops (every open scope, innermost first, then the by-value parameters), `return` |
| `panic`, a value of type `never` | `builtins/panic.yo` | `diverge`: no drops, the process ends. A `panic` is `call runtime(Panic)(message, location)` and then `diverge`: the message, which may be a run-time `&str`, and the location are the call's operands (kinds 19; the form as built) |
| a call, a method call, an operator | `calls/function.yo` | the operands in the order of `runtime_arg_exprs_in_order`; a method's receiver is lent as its `self` slot says (`lookup_method_callee_value` gives the callee); a `&mut` operand is a two-phase `ref`; then one `call` step. An operator is its trait method's call (comparisons borrow both operands, the others take them by value, decision 34) or, on primitives, a `use` of both. A default is evaluated in the caller. **Every call is one statement, made once.** A receiver or an argument that is itself a call is that call's statement with its own temporary, and the outer call reads the temporary: no operand is evaluated twice, whatever the callee returns. The tree emitter ran a call that returns `&Dyn(...)` twice when a method was called on its result (the S1 `a-call-that-returns-a-dyn-reference-runs-twice-as-a-method-receiver`); in YIR that program cannot be written. `recur(…)` is a call of the body's own instance (kinds 6). A callee that is itself a call, `__yo_cell(V)(v, alloc)`, is a call of the runtime that allocates through `alloc`: its payload is moved in and the allocator is lent, and it is not the constructor row's `aggregate` (kinds 20). The builtins that are calls of the runtime or of the C library are `call` steps with their operands read: the counted-handle functions (`__yo_incr_rc`, `__yo_decr_rc`, their atomic twins, `__yo_rc_forget_payload`), `__yo_gen_drop(self)` beside `__yo_gen_next` and `__yo_coro_resume`, and `__yo_ms_sleep`, `__yo_errno`, the random sources and `va_start` (kinds 13, 14, 16) |
| a constructor, tuple, array, `Array.fill` | `calls/type.yo`, `values/tuple.yo`, `values/array.yo` | the operands in order, then `aggregate`: its fields' types are related to the operands' once. `Array.fill` is an aggregate of N elements with one operand, related to the element type once (kinds 18) |
| a closure call, `Dyn` dispatch, a function value | `calls/function.yo`, `calls/closure-type.yo` | a `call` whose signature is the `Fn` trait's `call` member as the slot's type instantiates it, the trait member's (`dyn_call_trait_values`) or the function type's; the receiver is lent `&` for `Fn`, `&mut` for `FnMut`, and moved for `FnOnce` (decision 37; §6.3 for the result) |
| a closure literal | `values/anonymous-function.yo`, `utils/closure.yo` | `c = aggregate(captures)` into the slot the literal fills: a capture-list entry is a `copy`/`move` of its `init` or a `ref(mode, place)` (`capture_field_inits`); without a list, a literal lent to a `&Impl(...)` slot takes a `ref` of each captured local in the mode its body uses, and a by-value one moves or copies each (decision 22). The record is related to the slot's opaque type at this step (§5.6). The body is its own fact set, with the capture record as a `captures` local. **The entries are the aggregate's operands in written order, and each entry's value is fixed when its `init` is evaluated**: an entry that calls, owns or lends is a statement with its temporary, made before the next entry's `init` runs, so a later entry that writes a place cannot change what an earlier entry captured. The tree emitter read an entry after a later entry had written its place (the S1 `a-capture-list-entry-is-read-after-a-later-entry-wrote-its-place`); in YIR that cannot be written. In the literal's body `__yo_capture_field(c, i)` is the place `captures.field(i)` (kinds 14) |
| `io.async(…)` | `calls/function.yo` (`note_future_roots`) | as a closure literal: the future is an aggregate of its captures (R-ASYNC). Over a function or closure value `f` it is `aggregate(future-of)` of `f` alone, and the future holds at each of its positions what `f` holds |
| `io.await(f)` in an `io.async` body | `calls/function.yo` | one statement, `suspend(await(io), value : move f, dest : t)`: `io` is read first (the receiver runs before the future, as in every call), the future is moved, the body may give control back any number of times, and the result is stored in `t` when it is ready (no `dest` for `unit`). *Corrected 2026-12-23 with the form: this read "`t = call(await, move f)`, then `suspend(await)`", two statements that an emitter had to recognise as a pair to know which future is polled and where its result goes* |
| `io.await(f)` in any other body; a join handle's await in every body | `calls/function.yo` | a call of the run time's function (`__yo_io_await`, `__yo_join_handle_await`, `__yo_scoped_join_handle_await`), which runs the event loop until the future is ready and comes back to the same activation: the body never gives control back, so there is no `suspend` (rule V10). Other tasks run during it all the same, and rule 4 is asked there too (§5.5). *Corrected 2026-12-25: the row above said that every await suspends* |
| `gen`, `coro` | `builtins/gen.yo` | as a closure literal; the captures' origins follow a borrowing future's rules (G7, `capture_borrow_origin`) |
| `yield(e)` | `builtins/gen.yo` | `item = e`, then `suspend(yield, value : item, dest)`. `item` is a `hidden` local of the item's type whose origin rows are read as a result's are: `'yield.item` (kind `Item`) holds what the captures hold and nothing that a resume lends, one set of origins for every `yield` of the body, so a loan that may not leave the body is refused where it is stored in the item, at the `yield` (E0923). The `suspend` takes the item out, so the item itself is not live across it. The item is handed out, and in a `coro` the argument of the next resume is stored in `dest`, a `hidden` local `a` whose type's positions are that resume's per-resume origin; the value of the `yield` expression is then `copy(a)` or `move(a)`, or, where the argument is a reference, the place it refers to. In a `gen` there is no `dest`. A `coro`'s parameter is a parameter local under the first per-resume origin. `__yo_gen_next` and `__yo_coro_resume` are calls with a `&mut` receiver. *Corrected 2026-12-23 with the form: this read "`item = use(e)`, `suspend(yield)`; in a `coro` the resume argument is assigned after it"* |
| `drop(x)`, `consume(x)` | `builtins/drop.yo`, `consume.yo` | `drop(x, consume)`; nothing at scope end (`is_consume_release`). `consume(p.* = v)` is a store with no old value: `p.* = use(move v)` and no `old`. `consume(e)` of a value that is not an unshared owner is `e` (kinds 11). `__yo_drop_in_place(p)` is `drop(p.deref-raw, statement)` (kinds 12) |
| `unsafe(e)`, `runtime(e)`, `old(e)`, `the(T, e)` | `builtins/the.yo` for the last | the operand's steps. `the` was in §4.3 as a form with no step; over a run-time value it is a wrapper (kinds 1). The tree emitter has no code for that case today (an open S2 of the kinds lane) |
| `addr_of(p)`, a raw pointer operation, `asm` | `builtins/ptr-fns.yo` | `read(p)` for each operand; the result has no origin position. A place through `deref-raw` takes no loan and gives no origin: unsafe code is outside the model, as today. **Two raw operations are not reads (kinds 10):** `__yo_ptr_read(p)` is `t = use(move p.deref-raw)`, a move out of the pointee, and `__yo_ptr_write(p, v)` is `p.deref-raw = use(move v)`, a store with no old value. As "a read of each operand" `v` was not moved, and its owner would drop it again. YIR's rule V7 follows a move only along a path with no `deref-raw`: what a raw pointer names may be named by another |
| `__yo_coro_arg()` (kinds 14) | `builtins/gen.yo` | `ref(&, a)`, with `a` the `hidden` local that holds the argument of the resume in progress: the `dest` of the last `yield`'s `suspend`, or the parameter before the first. It is a loan of a local of the body, so G6 judges it with no rule of its own, and the form has no run-time function for it |
| `__yo_maybe_uninit_new`, `_as_ptr`, `_assume_init` (kinds 15) | | zeroed bytes of the destination's type (a `prim` with no operand); a raw pointer to the storage, as `addr_of`; a `use(move)` under another type |
| `unsize(p)` (kinds 7) | `builtins/sizeof.yo` (`evaluate_unsize`) | a cast from `&Array(T, N)` to `&[T]`, `&mut` likewise, or from a struct whose tail is an array to its tail-unsized twin. The result carries the operand's origin. The two types have different shapes on purpose, so `relate` has one rule for this pair and does not abort: the reference's own position to the reference's own, and the element type's positions pairwise. It is the only cast with a rule of its own |
| `dyn(p)`, `upcast`, a cast | | a `use`; the positions are related as for an `assign`. Corrected 2026-12-24: a cast of a number, or to or from a raw pointer, relates nothing, since its two types have two shapes and one side has no position; a cast between a newtype and what it wraps relates the wrapped field |
| `downcast(d, T)` (kinds 17) | `codegen/exprs/downcast.yo` | not a `use`. The type id in `d`'s table (a `prim`), its comparison, a `branch`, and in the arm that holds the payload a `cast` of the kind "`Dyn` to its payload", which is legal only after that test; then an `aggregate` in each arm (`Option` or `Result`). In the owning form the box is moved into either side. A value target that owns anything is copied by the `clone` of the `Dyn`'s `Clone` evidence, which is a `call`. The payload's positions are related to the target type's in the arm that holds it |

### 4.2 The recorded lowerings

A node with a recorded lowering is lowered **as that node** and never as written. The builder reads
`expr_info_lowered_to` first and `lookup_lowering` when a later pass overwrote the `ExprInfo`, as codegen does
(`src/codegen/exprs/generation.yo`); `drop` is routed before the lookup, as there.

| Recorded at | What the node becomes |
| --- | --- |
| `builtins/try.yo` | `try(e)`: `{ s := e; __yo_try_match(s) }`, whose second statement is recorded in turn as the `match` on `Result`/`Option` whose failure arm is a `return` |
| `builtins/panic.yo` (`evaluate_source_location`) | `source_location()`: the `SourceLocation` constructor with the site's numbers |
| `builtins/derive.yo` (`evaluate_shape_form`) | `Type.fold_fields(…)` and the other shape forms: the code for the type's shape |
| `utils/closure.yo` (`_expand_clone_to`), `calls/function.yo` | `recv.clone()`: the structural clone's expansion, or the receiver itself for a `Copy` value and a `&str` view |
| `calls/numeric-type.yo`, `calls/pointer-type.yo` | a cast: its `__yo_as` node |
| `exprs/assignment.yo` (the rewritten assignment), `evaluate_reference_assign` | the assignment the evaluator evaluated in its place; R-ASSIGN's two-statement block |
| `exprs/assignment.yo` (`lower_unreached_contract_exit`) | an exit binding whose value never arrives: its right side alone |
| `builtins/contracts.yo` (`evaluate_clause_scope`) | `__yo_clause_scope(id, e)`, a part of an inherited clause: `e` as a block of its own |
| `exprs/initialization-assignment.yo` (the binder node) | the step pin's handle |
| `exprs/match.yo` (the arm's info) | the arm's test |
| `builtins/ptr-fns.yo` | a reference result written as a call that turned out to call no projection: that call, the evaluated argument of the marked `addr_of` |
| `builtins/panic.yo` (`g_source_location_expansions`, a table of its own) | `source_location()`: the constructor call of the prelude's `SourceLocation` (kinds 21) |
| `builtins/derive.yo` | a shape form: the code the form lowers to over the type's shape (kinds 21) |
| `exprs/initialization-assignment.yo` (the re-point by move; the annotated reference binding) | the node evaluated in the statement's place. These two set `lowered_to` and make no `record_lowering`, as R-ASSIGN's does, so a later evaluation that overwrites the node's `ExprInfo` leaves no durable record: the builder aborts when a node of these kinds has neither (kinds 21) |

`scripts/check-yir-records.sh` fails when a function records a lowering that the head of
`src/evaluator/yir-build/lowered.yo` does not name. A closure's `clone()` has no such record: its own node
carries the new capture record (`capture_field_inits`), so it is lowered as an aggregate.

**A clause that runs is no recorded lowering.** A run-time `requires` or `ensures` is spliced into the body as
`cond({ P } => (), true => panic)`, and `note_clause_check` records its clause by the token of the guard's head,
whose handle every fresh-id copy of the body keeps. The builder lowers it as `check(kind, P, clause)`. The exit
binding of a function that returns a reference (`_bind_contract_exit_reference`) is an ordinary local that the
clauses read.

Four more records decide how codegen spells a reference at an R-TAIL or R-ASSIGN leaf (`src/expr-info.yo`):
`is_chain_ref_binding` and `is_chain_ref_binding_leaf`, keyed by **token**; `is_repoint_value_source` and
`is_reference_read_init`, keyed by node id. The builder reads none of them. They say whether the C of a leaf is
the pointer `p` or the place `(*p)`, and in the lowered form that is a type: `is_reference_read` says which
reading the evaluator gave the node, and a slot with one `&` more than the node takes the reference the place is
seen through. The check below refuses a wrong reading.

**The place-type check.** For every lowered place the builder computes its type from the local's slot type and the
path, and aborts when it differs from the node's `ExprInfo.ty`. `r` and `r.deref-ref` are the same atom in the
evaluated tree (§4.1), so nothing makes them different "by construction": this check is what makes a wrong reading
fail closed (class P).

### 4.3 Forms with no step

Type constructors and type expressions, `::` definitions, `impl`, `trait`, `import`, `extern` and `c_include`
declarations, `test` declarations, `pragma`, `derive` (the impls it makes are bodies like any other), the `comptime_*`
family, `typeof`, `size_of` and `align_of` where the evaluator knows the value, and the specification forms that
emit no code (`ghost`, `logic`, `lemma`, `law`, `invariant`, `decreases`, the quantifiers, the sequence and set
vocabulary).

**Corrected 2026-12-23 (kinds 1 to 4).** This list held `sizeof`/`alignof`/`typeof`/`typeid` and `the` without
condition. `the(T, e)` over a run-time value is a wrapper (§4.1). `size_of(T)` and `align_of(T)` of a type that
holds an `extern` type, and `type_id(T)` always, have no value in the evaluator and do have C: they are constant
operands (§4.1), and so is a `::` in a body that names one. A `::` definition is a form with no step only when
its value is known at compile time.

### 4.4 Where a temporary and a local die

The evaluator places each drop and codegen emits it there (`c-codegen.instructions.md`, "Drop glue"). The builder
reads the same lists, and §8.2 compares the result with what codegen really emitted.

- **A block's end**: the block's locals and temporaries end one by one in reverse declaration order. Each has
  its `drop(…, scope)` when the block node's `deferred_drop_expressions` (reverse declaration,
  `_schedule_scope_end_drops`) lists one, and directly after it its own `storage_dead`; one with no drop has the
  `storage_dead` alone, at its place in that order. So a local is dead before a local declared earlier is
  dropped, as in Rust, and a holder whose `Drop` reads a root declared after it meets C1 whether or not the root
  has drop glue (H6; row `drop-holder-before-root`). A function body's by-value parameters are dropped last.
  *Ruled 2026-12-24: this read "each a `drop(…, scope)`; then a `storage_dead` for every local and temporary of
  the block", which kept every plain-data local alive through all the drops of its scope.* *Corrected 2026-12-23: this read "a
  `storage_dead` for … a function body's by-value parameters last". A parameter has a `drop` and no
  `storage_dead` (§3, "As built").*
- **A temporary** belongs to the nearest block and dies at its end, **except one the statement lends**: a call
  argument at a reference slot, a receiver, a borrowed `match`'s scrutinee (`note_lent_temporary`,
  `is_lent_temp_token`). That one is dropped and dead right after its statement (`_flush_stmt_lent_temp_drops`), a
  scrutinee's right after its `match`. So a temporary in an extending position of a `:=` initializer (P2) lives to
  the block's end with no rule of its own: nothing marks it lent. Probe `temps.yo` (§9) shows both in the C.
- **A one-expression block** (a `cond` condition, a `match` guard, a `while` condition or step, a non-place
  scrutinee) drops its temporaries right after its value is read.
- **An exit**: the `early_return_only_deferred_drop_expressions` of the exit and the lists of every scope it leaves;
  a local the path has moved, or has not declared yet, is not in them.
- **An arm's end**: the owned bindings of a consuming arm (`drop_owned_match_binding_at_arm_end`,
  `attach_consumed_binding_exit_drops`).
- **In a state machine** a local's storage is its frame slot. The builder emits the same steps; the solver's
  liveness says which locals are live across a `suspend`, and §8.2 compares that list with codegen's slots.

The checker's pseudo-roots disappear: `#temporary` and `#scrutinee` are temp locals with these `storage_dead`
steps, `#scoped` is a block's local seen from the block's result temp, and `#lost` has no counterpart, since a
local is an index and cannot fail to resolve.

### 4.5 `match`

- **The scrutinee** (decision 26). Consuming: `scrut = use(move e)` into a `hidden` local. `match(&e, …)` and
  `match(&mut e, …)`: `scrut = ref(mode, e)`, and a temporary `e` is lent. A scrutinee that is a reference binding
  is matched through it (`deref-ref`). A `Copy` one is copied.
- **Per arm tried, in this order: the test, the bindings, the guard, `branch`.** The test is made from the arm's
  compiled pattern (`lookup_match_arms`): a `discriminant` and a `branch` per variant pattern, and for a constant or
  a range the comparison the evaluator typed over a hidden subject (no arm has a `lowered_to`). When each variant of
  one enum place has an arm that needs no second look, the match is one `branch` on the variant. The bindings are made
  before the guard runs, and an arm whose guard fails hands the scrutinee to the next arm, which binds again
  (`match.yo`, `_commit_guard_copies`); a guard may copy a binding and may not move one (`reject_guard_moves`).
  The guard is a one-expression block.
- **What a guard may not write** (2027-01-02). The `match` lends the scrutinee's place, shared, before the first
  test, and reads that `&` at the end of each guard; the part a binding took and the place a `&mut` binding refers
  to are lent the same way. A `&mut` binding of a guarded arm is a two-phase `ref`, activated by a `read` of the
  binding where the arm begins, so that it stands beside the lend while the guard runs. Each arm looks the place up
  again, so each reference on the way to it (`r` of `r.*`), each raw pointer and each index local is lent too, for
  itself alone (`guard-path`, a shallow loan, §5.3): `r = &other` in a guard is E0911, and a write beside `r` in the
  same capture record or struct is not.
- **The bindings**, each an `assign` to a local:
  a consuming arm `b = use(move scrut.path)`; a binding below a `Box`, `Rc` or `Arc` pattern
  (`_ArmOwnership.borrowed`) `b = ref(&, scrut.path)`; a borrowed scrutinee `b = ref(mode, e.path)`, and a
  payload that is itself a reference `b = use(copy e.path)`; `(x := p)` a copy where the type is `Copy`, and where the
  arm owns the value a move, after which `p` looks into `x`. The parts a consuming pattern does
  not bind are `hidden` locals dropped when the arm is entered (`unbound`), and a handle the pattern looks through
  is one kept to the arm's end (`keeps`).
- **A scrutinee known at compile time** selects one arm (`lookup_match_pick`) and only that arm is lowered; its payload names are
  run-time locals (`MATCH_PATTERN_MATCHING.known-scrutinee`). The facts are built after evaluation, so a folded
  `match` is straight-line steps (class E).

A binding is an `assign` like any other, so what its type holds is related to what the scrutinee's type holds
once, by `relate`. There is no table of "what a payload holds".

### 4.6 A body's signature and a call's

- **In the body.** Every origin position of a parameter's type and of the result type is a named origin: a declared
  name is itself; an elided position of a parameter is a fresh rigid one (O2); an elided position written in the
  result is one named origin `R` with `known(N ⊆ R)` for every position `N` of the reference-holding parameters
  (O2's union). A position inside a type variable or `Self` is that variable's own, the same in every occurrence.
  Corrected 2026-12-24: it is in the union too (the first text said it "gets no union"). In
  `f :: (fn(generic(T : Type), t : &T, where(T <: Tr)) -> &i32)(t.get())` at a `T` that holds a `&x`, the result can
  be that `&x`; without `known(T's position ⊆ R)` the body is E0923, and without the flow at the call `x` could be
  written while the result lives, which the checker refuses today (E0911) and Rust does too (a well-formed `&'a T`
  gives `T: 'a`). Both halves are rows: `tests/origins/unsound/elided-result-of-a-type-variable.yo` and `-pos.yo`.
  Where the names are read (measured 2026-12-24 on the first lowered `./std`): a parameter's **variable** carries the
  type with its origin elided, and the declared origin (`x : &(T, a)`) stands only in the parameter's slot of the
  function type. The builder reads a parameter's origin rows from that slot; reading the variable gives every
  declared name as an elided one, and a body that returns its parameter is then a false E0923 (N1).
- **A result under a reference (added 2026-12-24).** An elided position of the result that is invariant and stands
  below a reference is not `R`. In `slot :: (fn(p : &mut Option(&i32)) -> &mut Option(&i32))(p)` it types a place of
  the caller's, and `put(slot(&mut s), &y)` stores into `s`. It is one origin of its own, with `known` both ways
  between it and each invariant position of the parameters, so what is stored through the result reaches the
  argument. When the parameters have no such position it is `R`.
- **A type variable that only the result has (added 2026-12-24)**: `C` of `collect`, `R` of a `Fn() -> R`. Each of its
  positions holds what every parameter's do: `known(N ⊆ C's position)` in the body, a flow at the call. As first
  written it got a fresh variable and nothing else, and `s.split_whitespace().collect(ArrayList(&str))` held no loan
  of `s`. `result_unions` (`relate.yo`) is the one answer to both rows, for the body and for the call. A closure's
  capture record counts as one parameter.
- **A type variable that a bound says is an associated type (added 2026-12-26)**: `A` in `where(I <: Iterator(Item :=
  A))`. A function has an `A` only out of the `I` it was given, and the impl of `I` writes what that is: `Item : &(T, p)`
  for `ArrayListIter(T, p)`. So a position of `A` holds what `I` holds at the positions the impl names there, and not
  everything `I` holds: the item's own reference holds the loan of the list, and the `text : &(str, q)` of a token in
  it holds `q` alone. As first written the loan of the list was in both, and `for(ts.iter().enumerate(), e =>
  out.push(e.1.text))` was a false E0923. `associated_origins` (`relate.yo`) follows the positions, through the bounds of
  the impl itself for an adapter of an adapter; the evaluator's registry gives the impl as it is written
  (`associated_type_written`), never a specialization's. `result_unions` and `bound_stores` take the answer, so the body's
  rows and the call's flows stay one. Where the impl is not known, or writes an elided origin, the position holds
  everything as before. Rows: `element-origin-behind-a-pointer-enumerate-pos`, `review/adapters-of-adapters-item{,-pos}`,
  `review/enumerate-item-reference-outlives-the-list`.
- **A type variable that stands in the bounds alone (added 2026-12-29)**: the `A` of `fold(self : I, init : Acc, f : F,
  where(I <: Iterator(Item :: A), F <: (FnMut(acc : Acc, item : A) -> Acc)))`. It is a variable of the signature as the
  others are (`_variables_of_signature`, `relate.yo`), with the type that the call binds it to. No parameter has a
  position of it, so what flows into it flows on to what it flows into (`_flow_through`), and the item that the callee
  gives to `f` holds what the bounds say an `A` holds (`_hold_by_bounds`, `derive.yo`). A result of a function bound also
  takes what the function was given. As first written such a variable had no type, and a body that gave a NAMED function
  to `fold` had no verdict. Rows: `no-verdict-named-function-*`, `item-given-to-a-function-*`,
  `item-stored-through-two-bounds*`.
- **What the impl of a bound ties (added 2026-12-29)**: with `impl(generic(S : Type, R : Type), where(S <: Sink(R)),
  Pump(S, R), Run(...))` a member may put what `R` holds into `S`. The body of the member knows it, and so does the body of
  a function with `where(P <: Run)`; every call whose signature says `P <: Run`, or is the trait's own, makes it true for
  the type that `P` is there. The ties are read off the `where` of the impls that may give the trait, through the impls
  that these need (`ties_of`, `loans/ties.yo`), and body and call read the one answer. As first written a call by the
  trait's signature saw one `&mut Self` and made nothing true: a use after free that both checkers accepted. Rows:
  `store-between-parts-of-self-*`, `result-of-a-function-an-impl-*`, `store-an-item-by-two-bounds*`.
- **What a bound says is `static`, or of any origin (added 2026-12-29)**: `where(S <: Give(&(str, static)))` is met by a type
  whose impl is `Give(&(str, a))` over its own `a`, since the impl's trait and the bound's are one type but for the origins. So
  the call has to say that `a` is `static`: the slots of the bound's members are related to those of the impl's, and what
  stands where the bound says `static` may hold nothing that ends (a `Tie` with no `into`). The other way about, a bound whose
  member takes a reference of **any** origin (`Sink(&str)`, `put(self, x : &str)`) is met by a type that keeps one of its own;
  what the member may store in it has to be `static` then, since each call of the member gives another origin (a `Tie` with
  no `from`). The same is asked of a coercion to `Dyn(Tr(...))`, of an `Impl(Tr(...))` parameter, of an associated type that a
  bound writes, and of the `where` of an impl. In a `Dyn` it goes for a named origin of the trait's arguments also, since a
  `Dyn` does not say what its arguments hold: that is coarse, and refuses right programs until positions of `Dyn(Tr(A))` are
  carried. Rows: `static-of-a-bound-*`, `any-of-a-bound-*`, `static-trait-argument-*`.
- **An associated type that a bound says, both ways (added 2026-12-29)**: with `where(S <: Bag(Item :: T))` a `T` holds what `S` does. Where a
  member of `Bag` takes a `Self.Item`, `S` holds what `T` does as well (`taken_associated`, `loans/relate.yo`). Rows:
  `associated-type-of-a-bound-*`.
- **An origin of the signature that a bound names (added 2026-12-30)**: with `where(S <: Sink(Option(&(str, q))))` a member takes what has the origin `q`, and may keep it
  in the `S` that the callee is lent. So `q` goes into each position of `S` that can be written through, and of a parameter `Impl(Sink(...))` (`named_stores`, `loans/ties.yo`).
  The other way too: with `S <: Give(Option(&(str, q)))` a member gives what the `S` holds as a `q`, so all that `S` holds goes into `q` (`_names_given`), as it does into a
  type variable that the bound writes there. At the call of the member itself its `Self` goes into the origins that the trait's arguments name (`_named_gives`, `derive.yo`).
  Body and call read the one answer, and in the `where` of an impl it ties the origin parameter with the parts of the type. Rows: `origin-of-a-bound-*`.
- **Two opaque types (added 2026-12-29)**: an `Impl(...)`, a future, a generator's frame or a `Dyn` that is moved shares its cells with
  what it was moved from, so the pair of the two is an equality. Not where the hidden type is known and has no cell (`may_hide_a_cell`), and not where the source is an
  origin of the body's signature or `static`, or one with it by the equalities of the types, as behind a `&mut` (`_settle_shared`, `loans/derive.yo`): that origin stays what
  it is, so out of it goes a flow. What a call writes into the other side afterwards is in the shared cell too, so it flows back to that origin, through every value on
  the way (`_written_back`), and the signature has to allow it. All equalities of a body are known before a pair is decided, so the order of its statements does not matter.
  What a literal's slot takes follows the same rule, but for a capture that only it can reach.
  A call makes its opaque result one with each opaque argument that the result holds (`_same_cells`), since the body told it by a flow alone. Not where the argument's hidden
  type is known at the call and has no cell: then only the result reaches what the argument holds, and the flow is enough. So `&mut k` of a closure `k` can be handed on twice, which an
  equality refused, as it put the first loan of `k` into `k`. What a call writes into a value that was made from another by such a flow goes back too. Rows: `opaque-moved-then-its-cell-filled*`,
  `opaque-given-back-by-a-call`, `opaque-kept-by-a-closure-of-a-call`, `opaque-one-of-two-of-a-call`, `opaque-through-two-calls`, `opaque-given-on-*`,
  `opaque-behind-a-mut-given-on-pos`, `opaque-of-a-function-lent-to-a-closure-pos`; the flow back is a test of `loans-derive.test.yo`.
- **At a call.** The signature read is the **definition's** (`original_func_value`), never a specialization's
  slots (class S). Each declared origin parameter, each elided position and each position of a type argument gets
  one fresh variable for the call; every operand's type is related to its instantiated parameter type and the
  instantiated result type to the destination's, all at the `call` step. A callee's body is never consulted
  (O3: "a `&mut` argument is an exclusive access whatever the callee does with it"), but for the row after next.
- An opaque result (`Impl(...)`, a future, a generator) of a function with reference parameters holds every one of
  them (G7, Q4): its one position takes a flow from each.
- **An opaque result of a function the call names holds what the function's body gave it** (the exception to both
  rows above, ruled 2026-12-25; every `Impl(...)`: a future, a closure, a generator). `result_origins`
  (`loans/result.yo`) follows the callee's own facts back from the one position of `_0`, every flow taken to hold
  everywhere, to the origins of its signature. The hook notes the answer for each body that returns an `Impl(...)`,
  whether or not the body holds a loan, and a call that names the function enters it in the body's table beside the
  callee's signature (`FnRef.result_holds`, `yir-build/results.yo`): origin parameters by name, any other origin by
  the parameters that hold it, nothing for a result that borrows nothing. A body
  judged with a `static` origin answers only for a call that has `static` there too, since its note does not name it. `derive` reads that field alone, never the
  callee. The callee is judged before its caller is lowered, because the caller needs the type the result hides. The
  first row stands where there is no body to read: a function value, a trait's member through a bound, a cycle, a
  callee the pass has no verdict on (a `Dyn`'s method and a function pointer cannot return an `Impl(...)`, E0632).
  The tree checker has the same rule for futures and closures and not for generators, so there the pass accepts
  more. Rows: `result-holds-*` in `tests/origins/facts/review/`.

## 5. The solver

It reads the tables of §3 and nothing else.

### 5.1 Classes and liveness

- **Classes.** The equalities are closed by union-find; a class is the unit below. Two different named origins in
  one class, without `known` both ways, is E0923 at the step that made the equality.
- **V1, a local is live** at a step when some path from it uses the local before assigning it whole (backward
  dataflow). A use is a `copy`, `move`, `read` or `ref` of a place rooted at it; a `drop` with `uses-origins`
  (O-4: a holder that reaches a user `Drop` is live to its drop); and an `assign` or a `drop` of any kind at a
  place whose path crosses a `deref-ref`, since the reference is read to reach the place (`r.* = v` uses `r`, as
  `WriteThrough` does in `tests/origins/model.yo`). Only a store to a path of `field` and `payload` steps is not a
  use. **The save of an assignment's old value (`old = use(move p)`) is a use of `p`'s local only when the save
  is deep** (§5.3). The save now stands after the right side (§4.1, corrected 2026-12-23), so a save that always
  counted would keep `p` live across every right side, and `a2`, `a3`, `a7` and `e1` would stay rejected.
- **V2, a class is live** at a step when a member's local is live there. A class with a named member is live at
  every step: the caller may use it after the body returns. **A per-resume origin of a `coro` is the exception
  (corrected 2026-12-23)**: the caller's value behind it is good only until the next suspension, so it does not
  make its class live. Such a class is live where a member's local is live, like a class with no named member.
  As first written, every class holding the resume argument's positions was live at every step, and the rule of
  §5.5 for a `yield` would have refused every `coro` that takes an argument.

### 5.2 What a class holds

`H(C, s)`, the loans and placeholders class `C` may hold on entry to step `s`, by forward dataflow, joined by
union where paths meet and iterated to a fixpoint over a loop's back edge.

- **H0.** On entry a class with the named member `N` holds the placeholder `⌈N⌉`.
- **H1.** A `ref` step adds its loan to the class of the new reference's own position.
- **H2.** A flow `a → b` at `s` adds `H(a, s)` to `b` after `s`. The flows of one step are applied to a fixpoint,
  so a chain through a call's fresh variables is one step.
- **H3, kill of contents.** An `assign` to a whole local `l` first empties each class of `l`'s positions **when no
  member's local is live on entry to that step, the assigned local among them (it is live there only when the
  step reads it), and no member is named** (ruling of 2026-12-24; it read "no other member's local": a step that
  reads the local it assigns, `cur = ref(&mut, cur.*.next)`, gives the new value what the old one held, and
  `derive` has no row for a flow from a variable to itself. Tests: "H3 with an equality empties a class only when
  no member is live", "a list walk through one mutable reference keeps what the cursor held"). Otherwise the class keeps what it has (a
  weak update). The condition is what makes an equality sound: `t := &mut h` puts `h`'s position and `t`'s
  pointee position in one class, and `h = …` while `t` is live is a conflict anyway; once `t` is dead its view
  cannot be read. This is `a7` and the positive row `closure-push-capture-then-clear`.
- **H4, kill of a loan.** An `assign` to a whole local `l` removes, from every class, each loan whose place is
  rooted at `l` and crosses a `deref-ref`: the reference it went through is gone. This is `a3` and `e1`.

Within one step: the flows read what the classes hold on entry; H3 empties; H1 and H2 add; H4 is last, so a loan
the step makes through the local it assigns is gone too (`cur = ref(&mut, cur.*.next)`), as in rustc (ruling of
2026-12-24; tests: "H4 ends a loan through a reference that is assigned whole", "a list walk through one mutable
reference keeps what the cursor held").

**A loan is live** at `s` when it is in `H(C, s)` for a class `C` that is live at `s`.

**The lazy form** (from Rattle, as the ruling adopts it): first solve with every flow holding at every step and no
kill. A body with no error there, of C1, N1 to N4 or §5.5, is accepted. Only a body that fails is solved as
above. The first pass may only accept.

### 5.3 Places, depths and conflicts

- **Normal form of a path**: cut after the first `index` step and before the first `deref-own` step. Elements of
  one container overlap, and below an owning handle the handle is the unit (decision 18 rule 2, O9). The cut is of
  the storage: a `deref-ref` of the loan's path past the cut still counts in `rest` below, since what a reference in
  a `Box` or a list points at is not in the `Box` or the list. When the access goes through a reference past its own
  cut too, the two may meet there and only the cut paths are compared (row `field-origin-at-instance-deep-pos`,
  `by_box`; added 2026-12-26).
- **Overlap** of an access at place `p` with a loan of place `q`, both in normal form. If `q` is a prefix of `p`:
  always. If `p` is a proper prefix of `q`, with `rest` the steps of `q` after `p`:

  | Depth | Accesses | Overlaps unless `rest` has |
  | --- | --- | --- |
  | storage | `assign`; `storage_dead`; a `drop` without `uses-origins` | any `deref-ref` |
  | deep | `copy`, `move`, `read`, `ref`, a two-phase activation; a `drop` with `uses-origins` | a `deref-ref(&)` |

  A **shallow loan** (`Loan.shallow`, a `guard-path` lend; 2027-01-02) is of its place alone: an access at a longer path
  does not overlap it. An access at the place or at a prefix of it does, by the table. The two paths are compared
  whole and not in normal form, so that a write beside the lent place in one `Box` is free (`_overlaps_shallow`).

  A `drop` with `uses-origins` is deep only for a loan its destructors can reach: some type from the dropped place to
  the first `deref-ref` of `rest` has a `Drop` that may read what the type's origins name. A field beside that way
  that has one does not count (`Facts.spared`; row `outer-borrow-drop-sibling-pos`; added 2026-12-26).

  The save of an assignment's old value (`old = use(move p)`, §4.1) is deep when `old` is used afterwards or its
  drop has `uses-origins`, and a storage access otherwise: a value nobody reads and no destructor reads is only
  overwritten. **The save stands after the right side** (§4.1, corrected 2026-12-23), which is rustc's one order,
  `drop(p); p = t` after the right side. Two things follow, both by hand:

  - A deep save is a use of `p`'s local (V1), so `p` is live across the right side, and what `p` holds stays
    live there. A right side that frees what the old value's `Drop` reads (`w = { a = String.from("q"); … }`
    with `w` holding `a.as_str()`) meets a live loan at `a = …`: C1.
  - A loan the right side takes through `p` (`w = { q = w.t.get(0); … }`) exists when the save runs, and a deep
    save of `p` overlaps it: C1 at the save, which comes before the store and its H4.

  The clause this paragraph had until then, "when the save is deep, the store `p = use(move t)` is a deep access
  of `p` too, checked before H4", made up for a save that stood before the right side. With the save after it the
  clause has nothing left to find and is removed; the ablation run of §8.3 switches off "the old value's save" and
  no longer "its deep store". The rows that must still come out as before are the review's `a1` to `a4`, `b4` to
  `b7` and this lane's `rhs_reborrow`: B2's gate shows it.

  A reference does not own its referent: ending `r`'s storage does not touch a loan of `r.*`, and it does touch a
  loan of `r` itself, which `&r` makes (class P). A user `Drop` may write through a `&mut` it holds, so its drop is
  deep (rustc's E0713). rustc's third depth, for a `Box`, is not needed: the normal form has already folded
  `deref-own` into the handle.

  **A union** (ruling of 2026-12-24). `derive` marks a field step of a union in the facts (`place_type` gives the
  type; the solver reads none). Two paths that part at marked steps of one place overlap, whatever follows: the
  access is judged as an access of the union itself, with `rest` the loan's steps after the union. The same field
  of a union goes on to the next step, as a struct's does (rustc's rule). Test: "two fields of one union overlap".

  **A raw pointer** (ruling of 2026-12-24). An access whose path crosses a `deref-raw` is a deep read of the path
  before that step, and never a write. Test: "an access through a raw pointer reads the pointer".
- **C1, conflict.** At every step, for every access and every live loan that overlaps it: a `&mut` loan conflicts
  with every access; a `&` loan with an `assign`, `move`, `drop`, `storage_dead`, `ref(&mut)` and an activation. The
  flow-sensitive pass judges a loan at its own `ref` step like any other: one that is held there was made by an
  earlier turn of a loop (`while(c, { v.push(&mut x) })` is E0911). The lazy pass, where every loan is held at
  every step, does not judge a loan at its own `ref` step unless the step is in a loop region. A loan never
  conflicts with its own activation. (Ruling of 2026-12-24; it read "a loan does not conflict with its own `ref`
  step or its own activation". Test: "a loan is judged at its own ref inside a loop, where an earlier turn made
  it".) E0911, or **E0910** when every class that
  holds the loan live belongs to an operand temp of the `call` or `aggregate` being evaluated (decision 28). A
  temporary that only a `ref` filling an operand temporary of that call reads counts as one of its operands: a
  literal lent by `&` to the call is the same shape whether or not it has drop glue, and both report E0910; when
  the `ref` is kept after the call it is E0911. The call may still be ahead: in `free(first(x), inner(x))` the conflict
  is at the call of `inner`, whose result is lent again to `free`, and the loan is held by the operand that `first`
  gave, so it is E0910 (24 programs of the corpora said E0911 before 2026-12-25). An operand that carries the loan of
  a binding (`q := first(&x); free(q, inner(&mut x))`) is not the call's alone: E0911, and the message names `q`. The clause changes which code is reported and never whether a
  body is accepted. (Ruling of 2026-12-24. Test: "E0910 when only operand temporaries of the call or aggregate
  hold the loan" and "E0910 when the loan's holder is an operand of a call still to be made".)
- **C2, two-phase** (decision 28, P9). A `&mut` operand's `ref` step is checked as a `ref(&)`, and its loan counts
  as a `&` loan until its `call` step, where its activation is a deep write of its place. The operands of that call are
  live there, so a loan an operand's value carries is live at the activation, and one whose last use was an
  earlier operand that carries no origin (`xs.push(xs.len())`) is not. A moved operand is accessed at the `call`
  step too. No rule names "carriers". The solver judges an activation against the locals live after the call that
  were live before it, and against what the operands' values hold: the variables at the positions of each operand's
  own type, and not those of the reference it is read through. So `grow(&mut x, h.*)`, with `h` a loan of `x` used
  last there, is accepted when `h.*` is a number, and so are `self.call(self.rows(i).id)` with `id` a `Copy` struct and
  `xs.push(xs(0))` with `xs` an `ArrayList(&T)`: the `&T` that is pushed points where the element does, not into `xs`.
  `grow(&mut x, h)` is refused. A store through a path still needs its local, since it is made when the call has
  returned.
- **An `ensures` clause that runs reads only.** Its reads and `&` lends of a place are not judged against the loans of
  it: the clause runs where the body exits, before the caller has the result, so `ensures(buf.* == i32(5))` may read
  what the result holds with `&mut` (`tests/contracts-every-return.test.yo`, "a result holding a `&mut` parameter's
  origin passes through the checked exit"; the tree checker accepts it too). A write there is judged, and so is every
  read of a `requires` or an `invariant` (added 2026-12-26; test: "an `ensures` may read what the result borrows").
- **The reborrow rule, R1.** `ref(mode, q)` where `q` crosses `deref-ref` steps: walking those steps from the last
  one applied towards the root, the origin of each dereferenced reference flows into the new reference's, and the
  walk stops after the first `deref-ref(&)`. So `&c.*.elem.*` over `c : &Holder` and `elem : &mut(T, xs)` holds
  `xs` and what `c` holds (O3, "Reborrows"), and `&b.*.*` over `b : &mut &(T, q)` holds `q` alone. The loan itself
  is of `q`: the handle is used only through the reborrow while it is live, with no pin (class R).

### 5.4 The named origins

Checked wherever a flow or `H2` puts something into a class with a named member `M`:

- **N1.** A placeholder `⌈N⌉` without `known(N ⊆ M)`: E0923. This is the return rule's "a parameter the result
  does not name", O3-3 at a store through a parameter, and a closure parameter stored into a capture.
- **N2.** A loan whose place is rooted at a local of this body and crosses no `deref-ref`: E0912 (the storage
  dies with the frame). A loan that crosses one stays, and since `M` is live at every later step the place it was
  reborrowed through is exclusive or frozen to the body's end (`REFERENCES_AND_ORIGINS.param-store-reborrow`).
  **What a `yield` hands out has its own kind of origin, `OriginKind.Item`** (ruling of 2026-12-25). It is live at
  every step as a result is, for the consumer may keep an item past the next resume; so one `&mut` place handed out
  twice is C1 in the body. Three things differ from a result: the code is E0923 (G2, C2); in a `coro` a loan whose
  first `deref-ref` is a `&mut` is refused as well (C2: the reborrow names the capture); and a loan refused on its
  way into the item is not reported again by G6 at the `suspend`. A `coro`'s final value is a result.
- **N3.** `static` is a named origin nothing is `known` to be inside: any placeholder is E0923, and a loan of the
  frame's own storage (N2's test) is E0912. A loan that crosses a `deref-ref` stays, as under N2: the reference it
  was reborrowed through gives its own origin beside it, and that is what is judged (`ref(&, x.*)` of
  `x : &(T, static)` is accepted, of `x : &(T, a)` is E0923 for `⌈a⌉`). A loan of a module-level binding's
  storage is of static storage (row `fn-value-static-at-slot-pos`; corrected 2026-12-24, it read "any loan").
- **N4.** A `bound` variable takes only loans of its places: otherwise E0923. A loan that crosses a `deref-ref`
  stays, as under N2 and N3: the reference it was reborrowed through gives its own origin beside it, and that
  origin's loans and placeholders are what is judged (`put(&mut c, &xs(usize(0)))` into `c : Keep(origin(xs))`
  puts a reborrow of what `xs.index(…)` returned, whose origin holds the loan of `xs`; rows
  `spelled-holder-free-fn-store-pos`, `spelled-holder-method-store-pos`; added 2026-12-25). A reborrow through two
  references, `&mut x.*.*` with `x = &mut r` and `r = &mut xs`, holds the loan of `r` too (R1), for as long as it
  lives. It points at `xs` and not at `r`, so a loan of a place that holds a reference is not judged at a bound
  position that points at a value (`OriginVar.to_value`; for the origin of a holder, `W(xs)`, every reference in its
  fields that has it: `points_at_values`; rows `outer-borrow-local-pos` and, with another list behind
  `r`, `review/bound-reborrow-of-another-place`; added 2026-12-26).

- **N5** (added 2026-12-25, for the slot half of the S1
  `a-generic-body-may-return-its-parameters-place-as-a-type-variable-whose-argument-elides-its-origin`). A `lent`
  variable holds a place that ends with its call. It is E0923 at the call when that variable reaches, through the
  flows of the call's own step and through the classes, a variable the step did not make: a position of a local, a
  named origin, `static`. So `apply(&h, lend)` is refused where `apply`'s slot is `Fn(x : &T) -> T` and `lend`'s
  result may hold its parameter: the place lent to `x` flows into `lend`'s result, that into the slot's `T`, and
  `T` into the call's result. A function is read by its signature, so one that only copies is refused with it when
  both are written `fn(x : &H) -> H`; a result written over a named origin (`-> H(p)`) takes nothing of `x`. A
  variable of the call that is handed nowhere may hold the place: nothing can carry it out. It is reachability
  between variables, not a loan: the place has no `PlaceId`, and C1 has nothing to ask of it. It is judged with
  the classes, before the lazy pass, and is no rule of the second solve.
  Changed 2026-12-31: which type the function is read by. A literal written as the argument, also behind the `&mut` of
  a `&mut Impl(FnMut(…))`, is judged by the slot it fills, so its own body answers. Any other closure is read by the
  type it has in the caller (`_own_function`): the slot's type, `Impl(FnMut(v : &T) -> R)`, says nothing of what an
  `R` that holds `v` came from, and a closure bound to a name first gave its parameter back
  (`issues/fixed/2026-12-31-a-closure-bound-to-a-name-gives-its-lent-parameter-back.md`; rows
  `unsound/one-call-lend-*`; the `given` family of `scripts/origins-gen.py`).

A local whose storage ends while a loan of it is live is C1 (E0911, Rust's E0597). The conflict is found at the
`storage_dead`, and its entry stands at the statement that made the loan: the program wrote nothing where a scope
ends, and the reader has to change the loan or what holds it. The same holds for a conflict with a `drop` that a
scope's end makes (`why` is the block's end, an exit or a `match` arm's end). The entry keeps the statement at
which the storage ends (`Entry.ends`), and the message names that place on its second line (ruling of 2026-12-24,
third part; the tree checker reports such a conflict at the store, and in most programs the loan is made on that
line). A conflict with a `drop` the program caused where it stands (an old value, a statement's temporary,
`drop(x)`, `consume(x)`) stays at that statement. No entry is made when
every class that holds the loan live there is one N2 or N3 judges: the loan was refused where it entered that
class, and the storage's end is the same violation (`return(&local)` is one E0912). With N2 switched off the
exception is off too. The exception also covers the `drop` of the whole local that stands directly before its
`storage_dead` (between them only other drops and storage ends, which is how §4.4 orders a scope's end; for a
by-value parameter, which has no `storage_dead`, up to the `return`): the drop and the end of the storage are one
event for the reader, and `return(&s)` of a `String` local is one E0912. Two conditions hold it in: the drop is
of the whole local, so a drop of a field is judged; and every class that holds the loan live there is one N2 or
N3 judged, so a loan that any other class holds is still C1. (Rulings of 2026-12-24. Tests: "N2, a
loan of the frame's storage may not reach a named origin", "the end of a local's storage is not a second entry
for a loan N2 refused".)

**A refused put and what follows from it (ruling of 2026-12-24, second part).** A put that N1 to N4 refuse still
enters its class: the solver reports and goes on, so a later flow out of that class is refused again, and that
entry is no violation of its own. The solver tells the two apart by cause. A body with two or more entries of N1
to N4 is solved a second time, where a refused put does not enter its class (it is still judged and reported at
that put, and gives nothing onward in its statement or after it). An N entry that the first solve has and the
second lacks exists only because of an earlier refusal: it is `Entry.follow_on`, written `:N1+` (`:N2+`, …) in
the pass's half of the line. A second, independent violation is in both solves and carries no mark. The second
solve marks and does nothing else: the entries, their order and every other rule's verdict are the first
solve's. (Test: "an entry of N1 that exists only because a refused put entered its class is marked, and a direct
flow of the same placeholder is not".)

### 5.5 Calls and suspensions

- **Rule 3** (decision 18): no loan of a place rooted at a `global-mut` local may be live after a `call` step,
  whatever its callee, or after a `drop` step, whose glue may run a user `Drop` that names the global. E0911.
  Nor may such a step be handed one: by an operand of the `call` (its callee's captures are one), or by the value
  that a `drop` with a user `Drop` ends, also where nothing reads the loan after the step. The code that gets the
  reference can write the global by its name while it holds it. The one exception is the lend that the call makes for
  its own operand (`f(&G)`, `G.clone()`, a closure door): the evaluator decides that one (E0916). (Added 2027-01-02,
  `issues/fixed/2027-01-02-a-reference-into-a-mut-global-is-handed-to-a-call-that-writes-the-global.md`.)
  (Ruling of 2026-12-24; it read "live across a `call` step (live after it)". Today's checker accepts the `drop`
  form, an expected `hole` row. Test: "rule 3, no loan of a mutable global is live after a call or a drop".)
- **Rule 4**: at a `suspend(await)` no live loan may be rooted at a `global-mut` local, and the awaited task may hold
  none. E0911. An await that blocks
  (`io.await` outside an `io.async` body, a join handle's `await`) is a call of the run time, so rule 3 judges it. What
  only the `suspend`'s destination holds is not live while it waits. A call of a function that awaits inside is not
  judged. A loan through an `Rc` or an `Arc` may wait (ruling of 2026-12-26; decision 18 banned it for a payload that
  a handle could write). The loan freezes its handle, so the count stays above zero, and no other handle finds itself
  alone: `get_mut`, `try_unwrap` and `make_mut` need a count of one, after a `Weak.upgrade` too. A handle that another
  task can replace is one in a mutable global, which this rule refuses, or in a cell, whose closure ends the process on
  a second access while the loan lives. Rows: `review/rc-across-await-*`, `review/arc-across-await-thread-pos`.
- **G6** ([`GENERATORS`](../reference/GENERATORS.md); [`COROUTINES`](../reference/COROUTINES.md) C6): at a
  `suspend(yield)` no live loan may be rooted at a `global-mut` local, or be of the frame's storage: a place
  rooted at a local of the body, a by-value capture included, whose path crosses no `deref-ref`. In a `coro`
  body (`Body.kind`) a loan whose first `deref-ref` is a `&mut` is refused as well (C6); in a `gen` body it may
  be held (G6). E0942, the code `builtins/gen.yo` raises. (Ruling of 2026-12-24; it read "rooted at a local of
  the generator's body, at a by-value capture, or at a `global-mut` local, or cross the deref of a `&mut`
  capture", which was wrong for a `gen`: `_is_frame_place` takes a `&mut` binding for a frame place only in a
  `coro`, and `gen-walk-mut-capture-twice` is accepted. Tests: "G6, no loan of the frame's storage is live across
  a yield", "a reborrow through a mutable capture is held across a gen's yield (G6) and not across a coro's
  (C6)".) A
  two-phase receiver reserved before a `yield` in its arguments is such a live loan, so "no two-phase receiver in
  a `coro`" needs no rule. In a `coro`, no class that is live across the `yield` may hold the placeholder of a
  per-resume origin (C16: one rigid origin for the parameter and one for the value of each `yield` expression).
  A placeholder that N1 or N3 refused where it entered the class (a store into a capture, a global or an item) is
  the same violation and is not reported again at the `yield` (added 2026-12-26; test: "a resume argument that a store
  may not keep is one violation").
  Every per-resume origin ends at every `yield`, so the statement needs no list of them (§3, "As built"), and
  "live" is V2's with its exception: a local that is used after the `yield` and whose type holds such a
  placeholder.
  An `await` in an `io.async` body has no such rule: the frame does not move once started (O8).

**A function in a place of another function type** (added 2027-01-02). A function type has no position: what it says
of its places is no origin of the body. Each operand that holds a function, and each function in a constant, is compared
with the type of the place it goes to (`function-flows.yo`; `function_fits`): it may tie no two places that the place's
type leaves independent, and may take no `static` where that takes any. Behind a `&mut` or in a cell the two types fit
each other. A function type nested in the slot of another one says the same on both sides. E0923.

### 5.6 A literal and its slot

A closure, `io.async`, `gen` or `coro` literal always fills a typed slot: an `Impl(...)` or `Dyn(...)` binding, a
parameter, a field. A binding with no annotation is an error today
(`issues/2026-11-21-an-unannotated-closure-binding-says-expected-a-function-type-got-and-names-no-type.md`), so no
local has "the literal's type". The slot is opaque: one position `π` (§3).

- **At the literal**, every capture position flows into `π`, and what the body puts from one capture into another
  goes there too: a flow `N → M` for each pair the body asks for (below), of those `capture_stores` (`relate.yo`)
  has. `M` is an invariant position (the pointee of a `&mut` capture, anything in a cell) or one of the closure's own
  by-value state (`last` of an `FnMut` closure, a holder it owns: not below a reference); `N` is any other position
  but the own position of a `&mut`. So `{ s : &mut slot, rx : &x }() => { s.* = .Some(rx); }` sends what `rx` holds
  into `slot`, from the literal on, whenever the body runs. That is VERDICTS-37's capture-store join. The pairs are
  one statement's flows, so they are closed under each other: a body that puts `N` into `M` and `M` into `K` has put
  `N` into `K` when it is called twice (`capture-flow-two-calls`). `slot = .None` after the closure's last use
  empties the class (H3; `closure-push-capture-then-clear`).
  - Corrected 2026-12-25: the first text made `M` and `π` one class. The loan of `slot` goes into `π`, so `slot` held
    a `&mut` loan of itself and every read of it after the closure was C1 (12 rows of `tests/origins/`). The own
    position of a `&mut` capture is no source because the closure lends that place again at each call: a reference
    made through it that stayed in another capture would be alive beside the next lend.
  - Changed 2026-12-26: until then the literal made every pair of `capture_stores` and its body asked nothing. That
    refused right programs: `{ a, s }` with `s.r` a `&mut`, two `&mut` captures the body never mixes
    (`capture-flow-*-pos`).
  - Changed 2026-12-28: by-value state was no `M`, so `{ rb : &b, last : Option(&String).None }() => { last =
    .Some(rb); }` was E0923. Nothing outside reads that place after the literal, and `π` holds `N` already, so the flow
    adds nothing for the program around it; it matters for a second call, which can put `last` where another capture
    leads (`capture-flow-state-then-out`).
  - `M` and `π` are one class still where another path than the closure's reaches `M` (`Position.shared`): what a
    cell holds changes beside the closure, and the closure holds what is put there after the literal (§7, row 21).
- **In the literal's body** each capture position is a named origin. `N ⊆ M` for a pair of `capture_stores` is no
  violation there: the body relies on it, so it is written down as asked, and the literal makes it true
  (`Known.by_literal`, `ask`, `stores_asked`, `literal_stores`). Two captures' origins that one class joins ask both
  ways. A body that is one literal's is solved before the body that holds it, inner before outer, and an inner
  literal's flow between two captures of the outer one is asked of the outer literal by the same rule. When a
  literal's body has no verdict (it is not lowered, has no facts, or is evaluated at its calls), the literal makes
  every pair. A per-call
  parameter into a capture is N1 (E0923), and a loan of a body local into one is N2 (E0912), as O-3 has them. A
  capture into the result is judged against the origins the slot's signature gives the result (the corpus row
  `closure-returns-capture`: E0923).

If a carrier that is not opaque is ever admitted (an inferred closure type on a binding), the body's pairs must
hold between the positions of every local whose type contains the record's, references to it included, at every
step where that local is live or is an operand. That is a new rule and a new accepted surface, not part of this
design.

### 5.7 One body, worked

`first_mut` and `last_mut` stand for any `fn(self : &mut Self) -> &mut T`.

```yo ignore
pick :: (fn(xs : &mut ArrayList(i32), c : bool) -> &mut i32)({
  r := xs.first_mut();
  if(c, {
    return(r);
  });
  xs.push(i32(0));
  xs.last_mut()
});
```

```text
named   'xs (xs's position), 'ret (the result's)        known 'xs ⊆ 'ret
s0  t0 = ref(&mut, xs.deref-ref)   two-phase s1         loan L0; flows L0 → ?t0, 'xs → ?t0   (R1)
s1  r = call(first_mut, move t0)                        flows ?t0 → p (fresh), p → ?r
s2  read(c); branch s3 | s5
s3  result = use(move r)                                flow ?r → 'ret
s4  return
s5  t1 = ref(&mut, xs.deref-ref)   two-phase s6         loan L1 ...
s6  call(push, move t1, const)
s7  t2 = ref(&mut, xs.deref-ref)   two-phase s8         loan L2 ...
s8  result = call(last_mut, move t2)
s9  return
```

At `s5` the new `ref` overlaps `L0`. `L0` is held by `?t0` and `?r`; `t0` and `r` are dead on this path, and
`'ret` took `L0` at `s3`, which is not on a path to `s5`. No conflict: accepted, as the checker accepts it today
and NLL does not (a `polonius` row of `DIVERGENCES.tsv`). The lazy first pass rejects it, so this body is solved
twice.

## 6. The rules that are hard to state as facts

### 6.1 The `Rc` handle entries (O9)

`&h.*.x` over `h : Rc(X)` is `ref(&, h.deref-own.field)`, and the normal form makes it a loan of `h`. A move,
reassignment or drop of `h` overlaps it; another handle of the same cell does not, which is O9's argument (the
frozen handle keeps the count above zero). A `&mut` through the handle is E0919, a type rule that stays in the
evaluator. The step pin of a re-point is an ordinary owning local (§4.1). **Expressed, with no rule of its own.**

### 6.2 The cell-lent shared loan

`alloc(self : &Self, …) -> &mut(T, self)` on an arena: the caller's `ref(&, arena)` makes a `&` loan, and the
result is a `&mut T` whose position holds that loan. Two results coexist and the arena can be read, because both
hold one shared loan; a write, a move or a `&mut` lend of the arena conflicts with it; a write through a result is
an access of `r.deref-ref`, another place. `LocalBorrowInfo.shared_loan` exists because the checker takes a loan's
mode from its holder. **Expressed by choice 3, with no rule of its own.**

An origin under a cell is invariant (K1): `relate` emits an equality, so a holder lent `&` to a callee that may
store through the cell is in one class with the callee's instantiated position, and what the other operands carry
reaches the holder at the `call` step. That is `lend_through`'s write-back. Where the signature elides both, nothing
relates the operand to the cell (`set :: (fn(self : &Uc, v : Option(&i32)) -> unit)` with an `UnsafeCell` in `Uc`), and
the store is in unsafe code, which no body shows. So a call adds the flows (2026-12-24): through a `&` to a type with an
`UnsafeCell` in it, each position of another parameter flows into each invariant position of the pointee that has its
type (`_cell_stores`, `derive.yo`; `_slot_may_store_through` is the checker's).

### 6.3 The capture rules

Decision 35's entries are operands of the literal's `aggregate` (§4.1). R-CLOSURE-LIT and the store through a
`&mut` capture are `relate` on the capture record and its slot (§5.6). **Expressed, by choice 5.**

R-CLOSURE-CALL is a `call` of the trait's `call` member, `self : &Self` for `Fn` and `self : &mut Self` for
`FnMut`, read as any signature is (§4.6). An elided origin of the result is read as a named function's is (ruling of
2026-12-26). Where a parameter of the slot can lend, which is where its type has an origin position that the slot
itself writes (`x : &i32`, `x : Option(&i32)`; not one of a type variable, since the literal's own instance of it may
hold nothing), the result holds what the parameters hold and nothing else: a body that returns a capture is refused
(E0923, N1, `closure-returns-capture`), and the call takes neither what the closure holds nor its loan, so two
results of one `FnMut` may live side by side. A closure behind a `Dyn` is called the same way: its
`call` member is read without its receiver (`_closure_member`, `derive.yo`; row `closure-call-static-pos`). Where no parameter can lend (`Fn() -> Option(&i32)`), the result takes
what the closure holds (`π`). The result of a call, of an `Fn` or an `FnMut`, does not keep the closure borrowed, and may
outlive it. An `FnMut` call had the receiver's loan until 2026-12-31, because two live results of one `FnMut` could both be
made from one `&mut` capture (decision 37). The literal of such a closure is refused since 2026-12-30 (`_of_mut_capture`,
below; rows `fnmut-gives-its-mut-capture-*`), and what an iterator behind a `&mut` capture gives is another item each time
(row `fnmut-gives-the-items-of-its-mut-capture-pos`). From B4 to 2026-12-28 it had the loan too, because of `r := c(); drop(c); r` over a
by-value capture. That refused `{ g }(k : i32) => g(k)` for a `g` that returns a future, and every function that returns
what its closure parameter returned, while the program it was for is refused at the closure's literal (next paragraph). A position of a type variable of the result (`Fn(x : &T) -> U`) holds what the
closure holds in both cases: the caller says what `U` is before the call. An origin that the slot spells
(`Fn(a : &T, b : &T) -> Option(&(T, a))`, `-> Option(&(T, static))`) is what the literal's body is judged against,
with the literal's own names for the parameters (`slot_by_names`): the evaluator registers a literal with the type of
its body as the result, which spells none of them. Tests: `closure-result-*` and `closure-slot-spelled-result*` in
`tests/origins/facts/review/`, and "a literal's result holds what the slot's parameters hold" (`loans-relate`).

**What a called closure keeps** (2026-12-31; `_closure_keeps`, `derive.yo`): the next call may read an argument that the closure
put in its state, so at a call each argument position with an origin that the closure's type names flows into what the
closure holds. An elided origin is each call's own, and a literal that would keep one is refused in its body. What the type
says is `static` takes nothing, since the literal was refused if its body puts anything there. A body that hands such an
argument to a captured closure, or that has an `F <: FnMut(a : A)` or an `Impl(FnMut(a : A))` parameter, asks for the same of its
own caller or literal (`OriginAsked`; `bound_flows`, `is_called`; `impl_stores`). Rows: `closure-state-behind-*`,
`closure-keeps-*`, `closure-given-*`.

**§6.3a A lent `Dyn`** (2026-12-31). A `Dyn` that owns its value (`Box(Dyn(Tr))`) hides only what is `static` (E0909).
`&Dyn(Tr)` and `&mut Dyn(Tr)` erase nothing: the value stays where it is. So such a type has one position, the
reference's own, and `dyn(&k)` sends all that `k` holds into it, as Rust reads `&'a dyn Tr` (`_lent_dyn`, `relate.yo`; `_erase`,
`derive.yo`). It is a flow at one statement, so nothing may come to be in the value later that the reference does not
know of. Where that can happen, what `k` holds has to be `static`, as it had for every value before: a position in a cell,
behind a `&mut`, or in what may hide a cell, such as a generator's frame (`can_be_filled`); a `&mut Dyn` of a value with
two positions, since a member may put one into the other; a `&mut Dyn` of a closure that takes an argument with a named
origin, which it may keep (`takes_a_named_origin`); and a trait whose member gives out a named origin
(`gives_a_named_origin`). Nothing replaces the value under a `&mut Dyn`, which has no size. The result of a call of a closure
behind a `Dyn` holds what the closure holds (§6.3): the reference's position, and for an owned `Dyn` that the call lends right
there only what is `static`, not the loan of its box (`_held_by_lent_dyn`). A downcast reads a type id, which has no origin
in it, so `downcast(d, V)` gives a view whose positions hold what the reference's does, but for those that the definition of a
type in `V` says are `static`; through a `&mut V` a store would reach the value behind the `Dyn`, so there each of those
positions has to be `static`, and through a `&V` each one in a cell or in what may hide one (2027-01-02; `_downcast`; rows
`dyn-mut-downcast-store`, `dyn-ref-downcast-*`, `dyn-downcast-*`). Rows: `dyn-ref-*`, `dyn-boxed-*`.

**§6.3b The origins that the trait of a `Dyn` names** (2027-01-02). `Dyn(Sink(Option(&(i32, q))))` has no position for `q`,
so no fact follows it through the `Dyn`. What the type says is read as: the members do for EVERY origin at the places that
its arguments name, as long as the places with one name have one origin and the `static` ones are `static`. Three
questions make that true.

- *Which places may a call write, and is each tied to the value?* A place is an input where a parameter has it, an output
  where the result has it, and both behind a `&mut`, in a cell, and in the slots of a function or a trait object that a
  parameter is. What comes in at an input may come to be in each variable and origin parameter of the impl that stands
  there and that the receiver keeps (`_kept_by`): that one is given "any origin", which nothing that lives on can hold.
  Where the impl says `static` and the `Dyn` does not, it is refused. What goes out through a parameter, and what the
  result gives under a name, has to be `static` in the value; what an elided result gives is held by the reference to the
  `Dyn` (§6.3a).
- *At `dyn(...)`* (`_any_by_member`, `hidden_fits`, `loans/ties.yo`): also, where what comes in at one place can go out at
  another and the impl gives both one origin, the `Dyn` has to. An `Impl(...)` or a type variable whose type is not
  known has its bounds alone: they must say the same, and name no origin. A function or a closure goes through the check of
  every function slot (`function_value_origin_mismatch`, E0923).
- *From one `Dyn` to another* (`dyns_fit`, asked by `_carry`, so at each argument, result, binding, field and upcast, and
  for a `Dyn` inside another type): the places of each member say the same in both, by the same two questions.
  A `Dyn` over `q` goes where one over `r` is wanted, for both stand for every origin.
- *At `downcast`*: §6.3a.

Where the two sides have not the same places, the answer is no. Each refusal is an E0923. Rows: `dyn-names-*`.

A by-value capture is storage of the closure. In the literal's body it is a field of the `captures` local and
is a local of the body, not a place behind the receiver, so N2 applies to it: a reference into it that reaches
the result is E0912, as today (review probes `f1` to `f4`). For a `gen` or `coro` it is storage of the frame, which G6
names. **The call rule for `Fn` rests on this rejection**, and on E0913: a closure that returns a reference made from a
`&mut` capture is an `FnMut`. Rows: `closure-call-*` and `future-of-a-captured-closure-*` in `tests/origins/facts/review/`.

**A closure that can be called again does not hand out what its `&mut` capture refers to** (2026-12-30; `_of_mut_capture`,
`solve.yo`): a loan of a place reached from the capture record through `&mut` only is refused by N2 as the frame's own
storage is, for every named origin; past a `&` no call can write, and an `FnOnce` literal that owns its captures runs once.
Rust has the same rule. Until then the literal was accepted, and the loan of the receiver was to keep two results apart.
That holds for a call whose slot writes the reference itself. Where the callee has a type variable there
(`fn(generic(U : Type), f : &mut Impl(FnMut() -> U)) -> U`) the result holds what the closure holds and not the loan of
one call, which `U` cannot name, so two results were live side by side and one freed what the other read. The tree checker
refused the literal, so no program lost anything. Rows: `fnmut-gives-*`, `fnonce-gives-its-mut-capture-pos`.

What stays in the evaluator: a `&mut` capture's place must be writable (decision 38 D), `Escapable`/`Send` at the
no-origin positions (E0909), and how O2 reads a slot's `Fn` type.

### 6.4 The loop

There is no loop rule. `H` is iterated to a fixpoint, so an entry the body makes late in its text reaches an
access made early in it by the back edge, and a copy at the loop's head is a step like any other (class F). The
replay, its two logs and `_lb_runs_again` have no counterpart.

### 6.5 Liveness

V1 is a dataflow over locals. There is no look-ahead frame, no binding-site table, no cap on the statements
scanned, and a pattern binding, a destructured name and an operator's result are locals like any other (class L).

### 6.6 What is not expressed, and stays where it is

- Origins in types and signatures: O1 well-formedness, O2 elision, whether an impl member's origins fit its trait
  member's (O7-c, [`VERDICTS-131`](../verdicts/VERDICTS-131-what-an-impl-member-may-return.md)). The pass checks a
  body against the named origins it is handed. A wrong signature is not found by it (§7, rows 2 and 13). A function
  value at a slot of a function type is the same question, one signature against another (`fn-value-static-param-at-slot`,
  `-static-result-at-slot`, `-related-params-at-slot` in `tests/origins/unsound/`): the evaluator compares them, and the
  operand's type in the body is the slot's (added 2026-12-24). So is a bound on an associated type, at an impl and at a
  call (`o7c-bound-item-static`, `o7c-call-bound-item-*`; added 2026-12-27). One such rule the pass RESTS on and does not check: a
  trait argument is said before any call, so it names no place that one call is lent. An impl whose trait argument is
  a reference with no origin while its member returns a loan of `self` (`impl(IoOwned, IoConv(&i32)(conv : (fn(self :
  &Self) -> &i32)(&self.n)))`) is refused where it is written (E0923, "never a place lent to one call"), and the
  spelled form (`IoConv(&(i32, p))` on `IoView(p)`) is accepted. A caller through a bound sees `U` alone, so the facts
  of such a call give the result no tie to the receiver (`_is_elided_reference` in `relate.yo`); without the rule
  that would be an unsound accept. `tests/origins/impl-origin-result.test.yo` holds both programs (added 2026-12-25).
- `Escapable`, `Send`, `Sync` (E0909), and with it one thing the pass takes from the hidden type: in an instance,
  what a parameter `g : Impl(Tr)`, or `&Impl(Tr)`, holds is `static` when the type behind it is known and no position
  of it is anything else (`holds_only_static`, `relate.yo`), as it is for a type parameter bound to such a type. So
  `dyn(Box.new({ g : g.* }() => ..))` is accepted for a closure that captures nothing, a number or a raw pointer. For
  one that captures a reference the position keeps its named origin and N3 refuses the body; E0909 refuses the program
  at the erasure first, and the programs `impl-parameter-erased-*` of `review/` are held by it alone (2026-12-26); a
  write through a `&` borrow (E0908) or an `Rc` (E0919); the `mut` markers
  (E0917); a `mut(G)` lent to a call (E0916); moves (E0901, E0907); the reference read rule (E0926). **The codes
  the pass owns are E0910, E0911, E0912, E0923 and E0942**, and no other.
- Unsafe code: a place through a raw pointer. Two `&mut` made from one raw pointer, `two(&mut p.*.b, &mut p.*.b)`,
  are the author's promise at `unsafe(...)` and are not checked, not even in one call (ruling of 2026-12-26; the tree
  checker refused that one shape, E0910).
- What the C does with a value that is not a drop or a storage end: the ABI of a `&T` parameter, a closure's
  calling convention. §8.2 does not see those.

**Rule by rule, with what each reads of the checker's own state** (added 2026-12-25, read from the code at
`3a0f2b8b0f`). A rule in the first table needs nothing B4 deletes. A rule in the second does, so B4 gives it
another source first. The tests are the ones that hold the rule.

| Stays as it is | Code | Tests |
| --- | --- | --- |
| a result origin that names a by-value parameter (`_result_origin_names_into`) | E0912 | corpus `ret-byvalue-param` |
| an impl member's origins against its trait's (`_impl_member_header_origin_check`, `_impl_self_result_origin_wall`, `_trait_with_rigid_arguments`, `_impl_member_origin_checks`) | E0923 | `unsound/o7*`, `unsound/impl-param-origins-narrower*`, `tests/origins/impl-origin-result.test.yo` |
| a function value's signature against its slot's (`raise_function_value_origin_mismatch`: an argument, a field, a write, a result) | E0923 | `unsound/fn-value-*` |
| moves, and a move on some paths alone (`_consume_variable`, `merge_and_check_envs`) | E0901, E0907 | `move-only.test.yo`, `unsound/guard-moves-*`, `cli-cases/move-on-one-way-out-of-a-loop-is-e0907` |
| the reference read rule (`reject_reference_without_deref`) | E0926 | `deref-explicit.test.yo`, `reference-read-rule.test.yo`, `unsound/generic-slot-ref-*` |
| the `mut` markers (`place_require_mut`, `binding_require_mut`) | E0917 | `mut-bindings.test.yo`, `global-lend.test.yo`, `unsound/constant-*` |
| a `mut(G)` place lent to a call (`_judge_global_lend`; it reads `_call_lends`, which stays with it) | E0916 | `global-lend.test.yo` |
| a write through an `Rc`; the address of a `&T` parameter; `.*` of a value | E0919, E0921, E0920 | `rc.test.yo`, `cell-handles.test.yo`, `addr-of.test.yo`, `local-borrows.test.yo` |
| a second-class value sent where no scope can hold it: a `Dyn`, a box, a thread, a module-level place, `_ :=` of a future | E0909 | `unsound/b1-*`, `closure-capture-list.test.yo`, `async-await.test.yo` |
| a projection result whose mode is wider than the place it is reached through (the rows of `_projection_root_error` with **no code**) | none today; E0908 is the right one | `index.test.yo` |

| Rests on what B4 deletes | Reads today | After B4 |
| --- | --- | --- |
| whether a binding is `&` or `&mut` (`variable_is_mut_borrow`, 17 callers: E0908, E0926, the `match` mode, the receiver mode) | `LocalBorrowInfo.is_mut` | the mode of the binding's own reference type, which `variable_set_reference_mut` writes at every binding site already; `g_borrow_capture_outer` stays for a capture-list entry |
| a write through a `&` local borrow (`local_borrow_require_writable`) | a table row to know that the root is a local borrow, and its declaration for the note | the root's slot type (`local_borrow_root_is_shared_reference` decides already) and `Variable.token` |
| a write through a `&` payload (`_check_capture_borrow_write`) | `g_ref_payload_sources` | the same table: it is filled by `match`, not by the checker |
| **a borrowing future's origin**: the call's type names the parameters its result holds (`_stamp_future_origin`), and the rules of the async runtime read that type | `return_check` (`_note_fn_future_result_roots`, by `origin_of`) and `g_future_roots` | the pass does not read the stamp: it has its own answer, `FnRef.result_holds` (§4.6), which is in the tree before the switch (§8.5 item 1). The stamp stays for the checks of the async runtime (`_check_future_call_lends` and those beside it, O8), and takes its names from the same note once `origin_of` goes. Tests: `result-holds-*` in `tests/origins/facts/review/` |
| a closure or a future that outlives what it borrows, when it leaves a block, is bound outside it or is put into a specialized slot (`note_second_class_binding`, `reject_second_class_result_outliving`, the slot's row in `calls/function.yo`; all through `raise_outlives_violation`) | `origin_of` | E0909 becomes the pass's E0911 (the end of the storage), E0912 (a return) and E0923 (a slot): the same question for a holder of any type. The type-level rows of E0909 above stay |
| a module-level place borrowed across a `yield` (`_check_live_across`) | `local_borrows_live_at` | the pass's G6, so E0916 becomes E0942 at a `yield` |
| a projection call that borrows no argument (`_bind_projection_result`) | the roots of the binding | E0951 from the signature and the arguments' modes, which the function has without the roots |
| the owning local of a re-point into an `Rc` cell (**`step_pin`**, a real local that codegen and YIR emit) | `LocalBorrowRange.has_repoint` and `LocalBorrowInfo.step_pin` | stays: a look-ahead for a re-point of the name alone, and `lookup_local_borrow_step_pin`. The other pin, `HANDLE_PIN_PREFIX` (rule P), is the checker's and goes |
| a re-point through the payload of a by-value `match` (no code) | `g_local_borrow_patterns` | stays, with the binding's own `borrow_match_source` |
| the gate of a move while a borrower the checker does not track is in scope (`_untracked_inout_borrowers`, no code) | `g_local_borrows` | goes: with no table every borrower would be untracked, and the pass judges the move |

## 7. The S1s as test cases

The open ownership S1s, and the origin S1s fixed on 2026-12-22 and 2026-12-23 (`issues/`, `issues/fixed/`; the
stem is the file name without its date). "Alone" means the facts and rules above find it with nothing added.

| # | Issue | Fact and rule | Found |
| --- | --- | --- | --- |
| 1 | open: `a-by-value-holder-parameter-is-returned-under-an-origin-it-does-not-have` | `b`'s elided position is a named origin `β`; `result = use(b)` relates the two types: flow `β → 'a`. N1: E0923. `strip` is N3 | alone |
| 2 | open: `a-member-that-returns-self-may-lend-its-receivers-own-storage` | `ref(&, self.deref-ref.own.deref-own)` takes `self`'s outer origin `σ` by R1, and the aggregate puts it in `Self`'s position `η`. With `Self`'s positions opaque in the signature (§4.6) `σ → η` is N1: E0923, and `r : self.r` is `η → η` | **with §4.6's reading of `Self`**, which is the issue's own fix and a signature rule |
| 3 | open: `a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin` (19 shapes) | `&b.*.*` holds `q` by R1; `.Some(b.*)` and `s.r` have `q` in their type's position. The store into `a.*` relates it to `p`: N1, E0923. The `p` twins are accepted because R1 stops at the first `&` | alone; the cause, "an empty root set", has no counterpart |
| 4 | open: `a-match-payload-bound-through-a-box-freezes-nothing-in-its-arm` | `p = ref(&, scrut.payload.deref-own)`: `relate` puts what `H` holds in `p`'s pointee position. `s = …` assigns `s` and drops its old value, the loan is live through `p`: C1, E0911 | alone |
| 5 | fixed: `a-binding-of-an-operators-result-has-no-live-range` | `c = call(add, move a, move b)`; `c` is live at `grow(&mut ys)` by V1 | cannot be written (L) |
| 6 | fixed: `a-borrow-of-a-place-that-holds-a-reference-is-tracked-as-its-referents` | `ref(&, r)` is a loan of the local `r`; returned inside `W`, it reaches the result's origin: N2 | alone, given that `&r` is read as the binding's own slot, which the place-type check of §4.2 verifies (P) |
| 7 | fixed: `a-mutable-pattern-binding-has-no-live-range…` | the binding is a local; `h = .Some(a.index(…))` holds a loan of `a.deref-ref`; `grow(&mut a.*)` overlaps it: C1 | cannot be written (L, R) |
| 8 | fixed: `a-str-projection-in-an-untyped-literal-loses-its-borrow` | the call's result type is `&(str, p)` and the destination was typed `str`: `relate` has no rule for the pair | as a builder abort, not as a verdict |
| 9 | fixed: `an-argument-lent-through-a-call-is-not-checked-against-the-other-arguments` | the receiver temp holds a `&` loan of `x.deref-ref.xs`; `inner(x)` is a deep access of `x`: C1 | cannot be written (A) |
| 10 | fixed: `a-later-element-of-a-literal-can-change-what-an-earlier-element-borrows` | the first operand's temp is live at the `aggregate`; `clear(&mut s)` activates before it: C1 | cannot be written (an aggregate's operands are a call's) |
| 11 | fixed: `a-match-payload-that-holds-references-freezes-nothing-in-its-arm` | as row 4, with a moved payload | alone |
| 12 | fixed: `the-origin-walks-stop-at-a-fixed-depth…`, `the-type-walks-stop-at-a-fixed-depth…` | no expression walk; a type walk with a visited set and an abort | cannot be written (W) |
| 13 | fixed: `an-impls-associated-type-may-leave-out-an-origin-its-members-result-holds` | a signature against its trait's | not found: §6.6 |
| 14 | fixed: `a-mut-payload-of-a-compile-time-known-scrutinee-loses-its-writes` | wrong code, not a borrow: the payload was no run-time local | not found |
| 15 | fixed: `the-thread-reach-walk-trusts-a-projection…` | `Send` | not found: §6.6 |
| 16 | fixed: `a-short-circuit-drops-a-binding-that-a-later-local-is-named-like` | codegen's trace has a drop of `x` in the operand's branch; the facts have none there | by §8.2 |
| 17 | fixed: `an-exit-inside-a-binding-s-initializer-drops-the-pattern-binding-of-the-same-name` | the exit's drops in the facts name only locals the path declared | by §8.2 |
| 18 | fixed: `a-temporary-with-nothing-to-drop-lent-across-an-await…`, `a-closure-literal-with-a-capture-passed-before-an-await…` | the temp is live across the `suspend`; codegen's trace gives it no slot | by §8.2's slot list |
| 19 | fixed: `a-call-returning-a-reference-lent-to-a-spelled-reference-to-a-reference-slot…`, `a-lent-capture-list-closure-fills-a-by-value-callable-slot…` | an address and a calling convention | not found: §6.6 |
| 20 | found by the review, open, not filed when this was written: **the value of an assignment expression holds no loan** (`h = .Some(a.as_str()); prev := (h = .Some(b.as_str())); a = String.from("q");` then `prev` is read) | `old = use(move h)` relates `h`'s type to `old`'s, so what `h` held flows to `old`, and `prev = use(move old)` carries it on. `a = …` drops `a`'s old value while the loan of `a` is live through `prev`: C1, E0911 | alone, by the lowering of `p = e` (§4.1). The first text had no step for the old value and accepted it too |
| 21 | found by the review, open, not filed when this was written: **a closure's capture-store join runs once, at the literal** (`(c : Impl(Fn() -> unit)) = ({ o : &out, k : &cell }() => { o.set(k.get()); })`, then `cell.set(.Some(y.as_str()))`, `c()`, `y` ends, `out` is read) | both captures are under a cell, so `out`'s position, `cell`'s and the slot's `π` are one class (§5.6). `cell.set(…)` puts the loan of `y` in it, and the class is live through `out` at `y`'s end: C1, E0911 | alone: there is no join to run. The first text's summary missed the form where an argument of `c(…)` writes the cell |
| 22 | accepted by this document's first text only (the checker rejects them; review probes `e1`, `a2`, `a4`, `d1` to `d3`, `f1` to `f4`): a store through `r := &mut x` after a reference into `x` was taken; a right side that frees what the old value's `Drop` reads; a guard that copies a binding; `r := c(); drop(c); r` over a by-value capture. And one found while the corrections were applied, which the checker rejects too (E0911, this lane's probe `rhs_reborrow`): a right side that borrows through the value being replaced, whose `Drop` then clears what the borrow points into | V1 (`r.* = v` uses `r`); the old value's `drop` with `uses-origins` makes the save deep, which keeps the place's local live across the right side (it read "keeps `old` live across the right side" while the save stood before it); the bindings come before the guard (§4.5); the result holds the receiver's loan, and the body is N2 (§6.3); a deep save after the right side overlaps a loan taken through the place (§5.3; it read "the store is deep when the save is") | by the corrected rules |

Of the thirteen checker holes (rows 1 to 12 without 8, and rows 20 and 21): twelve are found alone or cannot be
written and one needs a signature rule first. Row 8 surfaces as an abort. Row 22 is the other lesson: four rules
of the first text were unsound by hand, and so was the corrected assignment until one more program was run. Only
running the present checker against the rules showed it, which is what B2's gate and its ablation run (§8.3) are
for. The three older classes follow the same way and are not
repeated: a stored reborrow (H2) is R1 with N2, a loop-head copy is §6.4, a caller's local named like a callee's
parameter is the per-body ids. Rows 13 to 15 and 19 are the measure of what the pass does not cover.

## 8. The two ledgers and the gates

### 8.1 `tests/origins/facts/DISAGREEMENTS.tsv`

*The file and its gate went with the tree checker (§8.5, item 7); this is what it held until v0.2.98.*

One row per program (in a corpus) or body (in `./src`, `./std`, the tests, the generator's programs) where the
pass's verdict differs from the checker's. A verdict is ACCEPT or the first code.

`id`, `checker`, `pass`, `kind`, `evidence`, `issue`, with `kind` one of:

- `hole`: the checker accepts, the pass rejects, and the program is dirty under the sanitizer or unsound by
  reading. An S1 is filed. B4 waits for zero open rows of this kind.
- `precision`: the checker rejects, the pass accepts. Evidence: a rustc twin that accepts and a clean sanitizer
  run under the pass's verdict. `a2`, `a3`, `a7`, `e1` and the `parity` rows of `DIVERGENCES.tsv` that a kill or
  path liveness explains land here.
- `missed` (2026-12-29): the checker rejects, the pass accepts, and the program is unsound. It names an issue. A user is
  safe while both must accept (§8.5, item 2a); the pass does not decide alone while such a row stands.
- `pass-bug`: the pass is wrong either way. A row is closed by a fix, never kept.
- `facts-wrong`: the builder described a step the C does not make.
- `design`: the two read a rule differently; an `issues/questions/` doc names it.
- `code`: both reject, with different owned codes (E0910 against E0911, E0912 against E0911). Does not block B2;
  empty before B4.
- `site`: both reject with the same owned code, and the first diagnostic is on another line. The checker's site
  is the one it recorded under the knob (§2). Without this a pass that rejects an unsound row for an unrelated
  reason passes. Does not block B2; empty before B4.
- `not-owned`: the checker's code, or the row's `expect`, is not one the pass owns (§6.6). Decided by the code,
  never by hand. The body's evaluation ends at that error, so the pass has no verdict for it. At 54e6b7555f: 117 of
  the 820 rejecting files of `tests/origins/unsound/` (E0901 39, E0926 26, E0909 25, E0908 9, eight other codes 18).
  The rows of `corpus.tsv` were 13 when this was written and were not counted again.
- `signature` (*2026-12-24, the adviser's ruling*): an owned code raised by the check of an impl member's signature
  against its trait's (O7), which the pass does not own (§6.6). Decided by the knob's line
  `[loan-facts] signature checker=<code> at <token>`, which the check prints itself, inside a body too. The check of a
  function's own result origin (`_result_origin_names_into`, E0912) prints it as well, and so does the routing
  function when no body is open. An owned code with no `[loan-facts]` line at all is a raise site that was not routed,
  and fails the job. A rejection in a compile-time execution has the line `[loan-facts] executed checker=<code> at
  <token>`. Where a body has the same refusal at the same place, it is a function literal that the running function makes,
  judged as a body of its own, and the line says nothing more; any other fails the job until it has a ruling.
- `cut-short` (*2026-12-24, the adviser's ruling*): a body recorded an owned code, and a rule the pass does not own
  then ended its evaluation, so the pass has no facts for it. Decided by the line's `skip=failed:<code>`. It does
  not block B2 and is never counted as agreement; B2 reports the number. Each `cut-short` file is a row by name,
  with its second code; a new one fails the job until it has its row. B4 waits until there is no `cut-short` row.
  The way there: under the knob, at a site of a rule the pass does not own that fires in a body which has already
  recorded an owned rejection, record that second rejection too and go on, so that the body reaches its end and the
  pass has a verdict. Done for the three sites of E0909 that needed it (`reject_second_class_result_outliving`,
  `_wall_value_slot_outside_container`, `note_second_class_binding`).

A disagreement with no row fails the job, and so does a row whose verdicts now agree.

**What is compared when a body breaks more than one owned rule** (*2026-12-24, the adviser's ruling*). The checker
used to stop at its first rejection. Under the knob a body goes on, and the line lists every rejection the checker
recorded, in its order, one entry for a code on a line: `checker=<code>@<token> then=<code>@<token> …`. The pass reports every rejection it finds in the body too, not its first alone. Two
comparisons are made and both must hold.

1. Entry by entry. An entry of one side agrees with an entry of the other that has the same code on the same line.
   An entry of the checker that is left over is judged as `precision`, with its evidence, or as `pass-bug`. A
   diagnostic of the pass that is left over is judged as `hole` or as `pass-bug`. One left-over entry of each side
   that are the same violation, seen on two lines or under two codes, are one `site` or `code` row that names both.
2. The first of each side, which is what a user sees without the knob. The checker's order is the evaluator's (a
   closure's result and a coroutine's body are checked after the body's evaluation); the pass reports by program
   point. When the entries agree and the firsts differ, the row is `code`, or `site` when the codes are equal.

No row is closed because the pass's first verdict equals a later entry of the checker: that says nothing of the
checker's first.

**Left-over entries, after the pairing of (1)** (*2026-12-24, the adviser's second ruling*).

- **The same line.** A left-over entry on a line where another entry of its own side is paired needs no row: both
  sides reject that line. The report lists each such line with both sides' codes. Each is read once; where a line
  holds two separate violations, the fixture is split so that each has its own line. Such an entry may still be paired
  by hand with a left-over entry of the other side in a `site` row (the pass reports a storage's end where the checker
  reported the call).
- **`follow-on`, another line.** A left-over entry that exists only because its side went on after an earlier
  rejection. Evidence, run by the job: a twin of the file with the earlier violation repaired, `<name>.repaired.yo`,
  which that side accepts. With no twin, or a twin that still has the entry, it is judged as (1) says: `precision` or
  `pass-bug` for the checker's, `hole` or `pass-bug` for the pass's. A `follow-on` row with its twin is closed and does
  not block B2. When both sides report the later line there is nothing left over and no row.
- **A `precision` row is for the body**: the rustc twin accepts the whole program, so it covers every entry of the
  checker in that body.
- **The checker's first entry always has a pair or a row.** When the pass reports its line under another code of the
  checker's, that is the `code` row of (2), with a written reason; on any other line it is an open row until judged.
- **A repeated N1 to N4.** The solver solves the body once more with "a put that N1 to N4 refuses does not enter the
  class". An entry of N1 to N4 that the normal solve has and this one lacks exists only because of an earlier refusal,
  and the pass writes it with a `+` after its rule (`:N1+`). The mark is by cause: a second, independent violation
  keeps its entry in both solves and carries no mark. A left-over entry with the mark is a `follow-on` row whose
  evidence is the mark; the script checks that the line carries it. It needs no twin.
- **An unreached line.** The pass does not judge a statement that no path from the body's entry reaches, as rustc. A
  left-over entry of the checker on such a line is a `design` row whose evidence is `dead-after:<module>:<row>`, the
  line of the `return(…)` or `panic(…)` statement that ends the path. The script checks both: the entry's line is in
  the pass's `unreached=`; and, in the source text, the named line begins with `return(` or `panic(`, the entry's line
  comes after it, and between the two the nesting of `{` and `(` never falls below the named line's. `unreached=`
  lists a line only when every statement of that line is unreached.

Both kinds of evidence are written with the solver and the ledger (branch `v0294/loans-solve`), which are not on
develop yet (2026-12-24).

**Measured 2026-12-24** (branch `v0294/ir-routing` at 33a2f0ed6f, on develop 177afb9393; `YO_BORROW_FACTS=1 yo
check`, one process a file, over the 695 files of `tests/origins/unsound/` whose `expect` is an owned code):

| Outcome | Files |
| --- | --- |
| the expected code is recorded and the check ends without an error | 636 |
| it is recorded, then the check fails with another code | 23 |
| it is raised by a check of a signature (`signature`) | 36 |
| the compiler aborts, or an owned code has no line | 0 |

The 23 are of two kinds:

- **19 hold a second error of their own**, which the first one hid: 17 read through an `Rc` or a `Box` without its
  `.*` (E0623), 2 bind the result of a call that borrows no argument (E0951). They are corrected on their own branch.
  As they were, they would not compile if the checker missed the bug they hold, so the sanitizer leg of
  `scripts/origins-unsound.sh` could not show it either.
- **In 4 the caller of the rejected body fails** (`closure-holder-capture-returned-over-local`,
  `closure-ref-capture-returned-over-local`, `p4-1-returned-over-local`, `p4-1-wrapped-in-returned-closure`): it
  binds a value whose type borrows the rejected body's local, which is E0909, and it has no owned rejection of its
  own. The rejected body reached its end and has its verdict. A later body that fails with a code the pass does not
  own, because of the rejected body, is that body's skip. The report counts these files by name.

With the three sites of E0909 going on, no row is `cut-short`. Before that there were 9.

41 files have a `then=` entry, 44 entries in all: 35 with an owned code and 9 of E0909. 32 bodies hold more than one
owned entry: in 21 the second is another code on the same line (E0923 where a spelled origin is widened, then E0911
where the referent dies first), in 10 the same code on later lines, in one another code on the next line.

**Measured again 2026-12-25** at 7bfa9915f2, on develop ca5ff5db39, over the 901 files that then expected an owned code:
851 / 4 / 44 / 2 in the rows of the table above. The 4 are the files whose caller fails with E0909. The 2 stopped in the YIR
builder, which runs under the knob since #2745 (`static-value-result-returns-param`: rule `place-type`;
`element-read-own-index`: rule `type-argument`). With the families merged (fd6ba34a96, 2026-12-26) both end and record their
expected code, and `YO_BORROW_FACTS=1 yo check` over `./src` (331 files) and `./std` (212) ends without a fault and prints no line.
A trait default is checked a second time over an open `Self` (`_check_defaults_as_bounded`): that is a trial, and a rejection
there has `skip=abstract`.

A run of B2 checks one file a process. Checked together in one process, 11 of these files got another first code,
with the knob and without it: a file's verdict depended on the files checked before it
(`issues/check-of-the-tests-directory-leaks-state-between-files.md`).

### 8.2 `tests/origins/facts/DROPS.tsv`

Under `YO_DROP_TRACE=1` codegen prints, per body key and in emission order: each drop it emits (the id of the
scheduled `__yo_drop` node when it has one, else the kind, the target's declaration token and the node being
generated), each temporary's end, and at each `await` or `yield` the locals that have a frame slot. The script
compares, per path, the drops and storage ends with the facts' `drop` and `storage_dead` steps, and the slots with
the locals the solver finds live across the `suspend`.

`id`, `body`, `difference`, `kind`, `issue`, with `kind` one of `codegen-bug` (an issue is filed), `facts-wrong`
(the builder is fixed) and `order` (the same set in another order, with no access between). A difference with no
row fails the job.

**As built (the `ledger` lane, 2026-12-24).** The body's side is printed too, by `drop_lines`
(`src/evaluator/loans/report.yo`): one `[yir-drops]` line for the body, for each `drop`, each `storage_dead` and
each `suspend`, under the key the trace prints, so one compile under both knobs joins the two by the root node.
`scripts/yir-drop-compare.sh` runs the programs and `scripts/yir-drop-compare.py` compares, for each emission of
a body: the drops as pairs of a target and the node the drop stands at, in both directions; the order of the
drops that stand at one node; each `temp-end` against a `storage_dead` of a nameless local at the same node, in
that direction only (the body makes a temporary of every operand, the emitter of the ones it needs); and at each
suspension the locals live across it (`live_across`, `LiveMode.Value`) against the frame's slots, where a live
local with no slot is a difference and a slot of a dead local is one only under `--slots both`. The two sides'
reasons for a drop are printed and not compared: the emitter has twelve, the body six. An emitted body that was
not lowered was not compared and fails the job unless the run allows it. A row names the body by position and
instance, and `tests/origins/facts/README.md` has the columns. The comparison has run on made-up lines and on
the trace lane's twelve real traces (10,248 lines read, none refused); no binary prints both sides yet.

### 8.3 Gates

| Step | Gate |
| --- | --- |
| B1 | The rejections of the five owned codes are routed (§2). `YO_BORROW_FACTS=1` over `./src`, `./std` (`check`), `tests/origins/**` and the language tests (`yo test`): every body lowers or is counted under a skip reason of §2; no abort of the builder or of YIR's validator (rules V1 to V7 and V9 to V11 of [`LOWERED_IR`](LOWERED_IR.md) §7: V3 is the place-type check of §4.2, and V7 holds that every `move` or `copy` the builder decides equals the evaluator's own decision for that variable, `consumed_at_token`); `tests/internal/yir-validator.test.yo` refuses one body per rule. `scripts/check-loan-facts-kinds.sh` green. At most 5% of user CPU on `check ./src` with the knob on; nothing measurable with it off. The line count of §8.4 |
| B2 | Over every file of `tests/origins/unsound/` (1,293 at 54e6b7555f: 473 accepted, 703 rejected with an owned code, 117 `not-owned`; of the owned ones the `signature` and `cut-short` rows of §8.1 have no verdict of the pass), the rows of `tests/origins/corpus.tsv` (158), the rustc twins (86) and the G6, G7, C6 and C16 rows of `tests/generators/corpus.tsv`: for an accepted row and a row with an owned code the pass's verdict equals the row's `expect`, **or the row is in `DISAGREEMENTS.tsv` as `precision`, `code` or `site`**. The ruling's gate said "equals `expect`" alone; the rows it wants accepted (`a2`, `a3`, `a7`, `e1`) expect a rejection today, and 117 files expect a code the pass does not own. No row of another kind is open. **The ablation run:** with each of H1 to H4, R1, C2, N1 to N4, rules 3 and 4, G6, the old value's save and the slot's merge (§5.6) switched off in turn, at least one row changes verdict; a rule no row needs is reported and gets a row before B3 (`tests/generators/model.yo` does this for three rules already) |
| B3 | As the ruling has it: 14 nights over `./src`, `./std`, the language tests and G-D's programs; both ledgers with no unexplained line. *Amended 2026-12-23 ([`LOWERED_IR`](LOWERED_IR.md) §14.5, §14.6):* the second opinion and the drop comparison are jobs of every develop battery from v0.2.95, and what B4 reads is one commit on which all of it holds (no waiting time since 2026-12-30) |
| B4 (added 2026-12-23) | The pass decides and the checker's tables, look-ahead, loop replay and pins are deleted, in v0.2.96. B2's gate and its ablation hold. `DISAGREEMENTS.tsv` has no open row of kind `hole`, `pass-bug`, `facts-wrong` or `design`, and no `code` or `site` row. Every S1 that §12 made wait has its row in `tests/origins/unsound/` and the pass rejects it. G-A to G-D are green, `a2`, `a3`, `a7` and `e1` are accepted, the `polonius` rows still are. All of that on one commit. The pass's errors carry the notes the CLI goldens have today (the `site` rows being empty is what shows it). The ruling's cost rule stands: above 10% of `check ./src` the pass stays a CI job. `src/` and `std/` hold no program that only the pass accepts until v0.2.96 is the seed |

### 8.4 B1's size against the ruling's limit

The ruling put the builder at 4,000 to 5,000 lines and named "more than about 8,000" as a reason to take the
facts from codegen's emission points instead. This document's own count does not clear that limit. All of it is
judgment; the anchors are `src/evaluator/effects/mutation-summary.yo`, which walks the same tree for one bit per
place in 4,654 lines, and the two toy solvers (`tests/origins/model.yo` 1,454, `tests/generators/model.yo` 3,334).

| Part | Lines |
| --- | --- |
| `facts.yo`: the tables and their dump | 500 to 700 |
| `build.yo`: the rows of §4.1 (about 30 forms) | 3,300 to 4,000 |
| the recorded lowerings, the drops and the temporaries (§4.2, §4.4) | 600 to 800 |
| `match` (§4.5) | 400 to 600 |
| signatures and calls (§4.6) | 500 to 700 |
| the three readings of a reference binding and the place-type check | 300 to 500 |
| state machines: `suspend`, the slots, the other save order of an assignment (*no longer a second order since the correction of §4.1*) | 400 to 600 |
| literals lowered at their capture record, the keys, the `move`/`copy` check | 250 to 400 |
| `report.yo` and the knob | 150 to 250 |
| **the builder** | **6,400 to 8,550** |
| the routed rejections, about 90 sites in the evaluator's own files | 250 to 400 |
| `relate.yo`, counted with the solver as the ruling counts "constraints" | 800 to 1,000 |

Two rows of the builder (the three readings with the place-type check; literals at their capture record, the keys
and the `move`/`copy` check) and the routed rejections came with the review; without those two rows the builder's
count was 5,850 to 7,650. **The reason to stop this would meet is the ruling's second one**: "the builder needs more than
about 8,000 lines, or keeps disagreeing with codegen on where temporaries die. Then the facts should come from
codegen's own emission points, and `check` runs that walk without emitting." Two things about that alternative:
it removes §4.4 and the state-machine row and nothing else that is certain, and it needs the routed rejections
just the same, since codegen never runs on a body the checker rejected.

**The checkpoint.** B1 reports its line count when the rows for bindings, assignments, blocks, calls and `match`
lower `./std` without an abort. *It read: "Above 4,500 lines of `build.yo` at that point the projection passes the
limit (judgment), and B1 stops for the adviser before writing the rest."*

**Amended 2026-12-23 ([`LOWERED_IR`](LOWERED_IR.md) §4.3, item 6).** The limit measured when a walk beside
codegen's is no longer worth having. The builder is now the first part of the one lowering that the C emitter is
to print (LOWERED_IR L4, behind its gate), so its size alone stops nothing, and "the facts from codegen's
emission points" is closed: that walk is the one being replaced. The checkpoint reports two things: the line
count, and for the bodies of `./std` lowered at that point, how many have the same drops and storage ends as
codegen's trace (§8.2; `YO_DROP_TRACE` lands before the checkpoint, not with B3). B1 stops for the adviser on the
other half of the ruling's reason: a difference whose cause is a decision codegen takes from state the evaluator
does not record. A list the builder misread is a bug of the builder and stops nothing.

### 8.5 B4 in commits (added 2026-12-25)

The switch and the deletion are separate commits, so the switch can be reverted alone. Each commit type-checks.
`scripts/yir-b4-list.py` lists the raises; the counts are a reachability sweep over `src/` at `3a0f2b8b0f`.

1. **What an opaque result holds comes from the callee's body** (§4.6; before the switch, ruled 2026-12-25). Without it
   the switch refuses three bodies of our own source that lend a local to a callee which copies it. No verdict of
   the tree checker changes.
2. **The switch**. The pass's errors (`loans/decide.yo`, `loans/explain.yo`) end a body. What else raises the five
   codes are the rules about signatures (§6.6) and the tree checker (2a).
   - **A body on which the pass has no verdict is an internal compiler error** that names the function (`_no_verdict` in
     `yir-build/build.yo`, `loans/verdicts.yo`): a form with no lowering, a fault of the builder, or a body that looks like a
     generic definition's trial to the lowering and is none to the evaluator (`_is_abstract`). The evaluator can still refuse
     the program for another reason after the hook, with a better error, so the fault is raised where the program's
     evaluation ends. `tests/internal/yir-build-roots.test.yo` plants a form without a lowering.
   - **A function with an `Impl(...)` parameter** is judged at its definition (`_open_reason`, `yir-build/build.yo`;
     `tests/impl-parameter-at-its-definition.test.yo`). What the parameter hides is not known there, so it is taken to have no
     cell and to borrow no place that ends: every call runs an instance, a body of its own, which
     is judged with the type the call gives and assumes neither. What may be assumed is so bound to the `Impl(...)` that keep
     a body from ever running (`_hidden_by_each_call`, `yir-build/build.yo`): a parameter's of the definition, and one that
     an instance got from the definition around its call. The literals in such a body are judged with it.
   - **A function with a `generic` parameter, or a method of a generic `impl`**, is judged at each call, and one that nothing
     calls is not judged (the manual's limits say so;
     `issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md`).
   - **The argument of a `comptime_expect_error`** (`loans/expected.yo`) waits for the body around it, which is
     judged as it runs and then once more for each waiting argument, lowered where its call stands on a path beside the body's
     (`lower_beside`). What is refused then is the argument's. A call that no judgement has answered when the program's
     evaluation ends is an error, so an expectation is never met in silence.
   - With `YO_BORROW_FACTS=pass` the tree checker refuses nothing, so the answer is the pass's alone: the corpora and
     `scripts/origins-unsound.sh` are read with it. With any other value the pass refuses nothing either and prints a line for
     each body it would refuse (`loans/report.yo`).

   **2a. Both must accept.** After the switch programs were found that the tree checker refuses, the pass accepts, and the
   address sanitizer reports. So the checker's first rejection of a body that the pass accepts is the body's error as well
   (`loans/rejections.yo`; `yir_body_evaluated`, `yir-build/build.yo`). In v0.2.100's batch the checker was deleted, after
   every program that only it refused had been read. Two independent readers then broke the pass alone in two days, and a
   program of the second one (a local that borrows a module-level `mut(G)`, passed to a function that writes `G`) is one
   that v0.2.99 refuses. So the checker is back. The price is that what only the pass accepts waits:
   `tests/origins/BOTH-REFUSE.tsv` lists these programs, the right ones, and the holes of the pass if it has any.
   `tests/cli-cases/test-what-only-the-loans-pass-accepts-runs-right/` runs five more with the pass alone, for codegen; its
   file goes back to `tests/` when the pass decides alone.
   `scripts/origins-unsound.sh` checks each program both ways and fails where a row is not true any more. A language test may
   hold no such program. Three things are the pass's alone, and the checker does not repeat them: what the checker read from a
   callee's body (the mutation mask) is the rule about writable places (`loans/modes.yo`), a body the pass has no verdict
   on is an error whatever the checker says, and a `comptime_expect_error` whose argument the checker accepts waits for the pass.
   The pass decides alone, and the checker and the list are deleted (target: v0.3.2, by this evidence and not by a date), when
   - no wrong program is in the list;
   - two full rounds in a row, each by a reader who is new to the pass and only tries to break it (`YO_BORROW_FACTS=pass`),
     end without a wrong program that the pass accepts, whatever the checker says of it; a find starts the count again
     (2027-01-02; the count is at none);
   - each program that only the checker refuses has an explanation: it is right, or the pass refuses it too by now;
   - the table of the paths by which a call's result gets its loans (§6.3) has a program in every cell;
   - each place where the pass answers "nothing" for a type it does not know has been read, with a verdict beside it.

   The commits that deleted it are the recipe for the next time: `git show 18ec5230b2` and items 4, 5 and 7.
3. **The rest of the second table of §6.6**, one commit a row, each with the row's tests. Open: the future's origin.
4. **The raises and what only they use** (done once, back since 2a): the checks of `check_call_loans`, `check_literal_element_loans`,
   `check_tuple_element_lends`, `require_capture_borrow_exclusivity`, `_check_awaited_future`, `_check_coro_body`,
   `_check_item_origin`, `_projection_root_error`'s owned rows, `return_check`, `_closure_result_origin_check`,
   `reject_used_assignment_loan` with `g_loan_assignments`, the `static` checks, `lend_through`. They write no state
   but the row of a future's origin, so nothing else changes. A trial of
   2026-12-25 on a throwaway branch at `a8ee70acc4` deleted them: 190 definitions, 6,530 lines out and 242 in over 15
   files, and `yo check ./src` passes on all 325 files. It was type-checked and not built, and no test was run on it.
5. **The tables and what feeds them** (done once, back since 2a; `g_local_borrows` stays longer, for a borrow's mode, its places and its step pin): `g_local_borrows`, `g_local_borrow_joins`, `g_local_borrow_match_places`, the
   receiver marks, the flow regions and exits, the statement aliases, the look-ahead (`local_borrow_range_of`), the
   loop replay (`g_lb_loop*`), the joins (`bind`, `bind_join`, `place_write_join`, `store_through_mut_join`), the
   accesses (`access_*`, `local_borrow_access*`), the capture joins and rule P's pin. With 4: about 10,500 lines.
6. **`origin_of`** and `ExprInfo.origin` (open), once 3 has taken its last readers. With 4 and 5: about 11,500 lines, 390 definitions.
7. **The comparison's own plumbing**: the ledgers of the differences and their gate are gone; the record of the checker's
   rejections (`loans/rejections.yo`) goes with the checker. `YO_BORROW_FACTS_SHOW` stays: it is how a verdict is traced to its facts; `YO_BORROW_FACTS_ABLATE` too
   (`scripts/yir-facts-ablation.sh`). `scripts/check-origin-sinks.sh` holds that every place that stores a value reads
   the value's origin first (`--totality`), by a list of places kept by hand, and goes with the checker too: a store that
   the lowering does not know is a body without a verdict.

## 9. Not verified, and what would stop this design

Read and not run: every rule of §5; no line of the pass exists. Every "found" of §7 is the rules applied by hand.
Run with `yo check`, on stage 1 binaries built from develop (the probes are in the coordinator's working
directory, not in the tree): `a2` and `a3` of the ruling are still E0911; the emitted C of an assignment saves the
old value before the right side (an S1 of the emitter, as §4.1's correction of 2026-12-23 says), stores, then drops it, and drops a lent temporary after its statement and the
others at the block's end; rows 20 and 21 of §7 are accepted (the review ran them under the sanitizer: both read
freed memory; this lane did not repeat the sanitizer runs); every program of row 22 is rejected by the checker.

- **Least sure: H3 with the equalities.** The review tried to break it and could not, with V1 corrected: a member
  that is dead at the assignment can be read later only through a reference made before, a `&mut` one keeps a
  member live, and a `&` one took its copy by a flow and freezes the storage against any store but one through a
  cell, which is an equality again. That is an argument by hand, not Polonius's or Rattle's. If B2 finds a
  program where a class is emptied while a dead member's view is read later, equalities lose the kill, and
  `a7`-shaped programs with a `&mut`-lent holder stay rejected: a loss of precision, not a reason to stop.
- **Evaluation after a muted rejection** (§2) was untested; *measured 2026-12-24 over the rejecting fixtures
  (§8.1): no abort, and no body cut short by a rule the pass does not own once the three sites of E0909 go on. `./src` and `./std`
  compile, so no concrete body there is rejected and they say nothing about it.* The checker's code after a raise site was written
  knowing the body had ended; some of it may read state the rejection left half-made. A body that fails then is a
  skip, and too many skips make B2's gate say little. This is the main risk the review's corrections add.
- **The size** (§8.4): the estimate's upper half is over the ruling's limit.
- **`move` or `copy` by position and type** is now checked against the evaluator's decision in B1's gate. What a
  disagreement means (the facts' rule, or the evaluator's) is decided case by case.
- **The drops are read from the evaluator's lists**, and codegen reaches several of them through side tables and
  rules of its own (`lookup_skipped_operand_drops`, `lookup_immediate_old_value_drop`, the lent-temporary flush,
  the arm-end and exit lists). The step pin's order, the `&&`/`||` drops, the contract lowerings and `try` were
  read at their recording sites and not traced through codegen.
- **Module-level initializers** (settled 2026-12-24). Each statement the module walk records for the module's
  initialization (`x := e`, `(x : T) = e`, `x = e` on a global) is one body of kind `init`, lowered by a hook of its
  own in the module walk (`yir_module_statement`), and the pass runs on it as on any body. Today it can hold few
  loans: a global's type carries no origin but `static` (E0909), a named borrow (`y := &p`) is refused outside a
  function body, and a binding inside an initializer's block is judged as a global, so it can hold no reference,
  cannot be moved, and cannot be lent when it is `mut` (E0916). What is left are the borrows lent to calls, which the
  checker judges there (E0910), and the references a `match` binds. No program was found that the checker accepts
  there and that is unsound. When a block's bindings become locals
  (`issues/fixed/2026-12-24-a-local-of-a-module-level-initializers-block-is-undeclared-in-the-c.md`), an initializer holds
  the loans a function body does, and the pass needs no change.
- **The codes and sites.** E0910 against E0911 and E0912 against E0911 are decided by different facts than
  today. Hence the `code` and `site` kinds.
- **Reasons to stop.** The ruling's first, a rule of the design with no fact: §6 found none by reading, and the
  review found none. R-ASSIGN's result chains were traced by the review (the lowering is `{ t := e; r = t }` in
  the enclosing scope, and no rule is missing). `builtins/gen.yo` was read at its E0942 sites only, so `gen` and
  `coro` remain the candidate. The second, size or a builder that keeps disagreeing with codegen: §8.4 and the
  bullet on drops.

## 10. The review of 2026-12-23

The adviser's review accepted this design with twelve corrections. Each was checked against the code at
`origin/develop` `8d0c1cf222` before it was applied; none is disputed. Three are refined, and that is said below.

| # | Correction | Where |
| --- | --- | --- |
| 1 | a store or a drop through a reference is a use of the reference | V1, §5.1 |
| 2 | an assignment's old value is a local, saved where the C saves it, and is the expression's value | `p = e` in §4.1; the depths in §5.3. Refined: the review made the save deep; the store is deep with it, or a loan the right side takes through the place being assigned is lost (row 22 of §7). *Corrected 2026-12-23: the C's place for the save was itself wrong. The save is after the right side, and the deep store is removed (§4.1, §5.3)* |
| 3 | a closure call's result holds the receiver's loan for `Fn` too | §6.3. Refined: both halves the review offered were taken (the call rule, and today's E0912 in the body); *since 2026-12-28 the second alone, for an `FnMut` since 2026-12-31*, and the result's origin is whatever the slot's `Fn` type names, because the corpus row `closure-returns-capture` shows a slot that ties it to a parameter alone |
| 4 | every carrier of a literal is an opaque slot; the summary is never read by an enclosing body | §5.6, choice 5 of §1. Evidence beside the review's: the issue cited in §5.6, and a `h := ({ x, y : &y }(m : i32) => …)` of this lane's own, which is the same error |
| 5 | G6 also forbids a reborrow through a `&mut` capture; the lazy pass checks every rule | §5.5, §5.2 |
| 6 | one atom `r` has three readings and `r.*` is rewritten to it; four more tables; a place-type check | §4.1, §4.2 |
| 7 | a rejection is an `.Err`, so the hook never sees a rejected body: record and go on, under the knob | §2, B1's gate, §8.4. Refined: the routed sites are counted in B1's size, beside the builder's lines and not inside its 8,000 |
| 8 | a `not-owned` ledger kind, decided by the code; E0908 stays in the evaluator. *2026-12-24: `signature` and `cut-short` beside it, decided by the knob's lines* | §8.1, §6.6 |
| 9 | a literal's body is lowered when its capture record exists; the key carries the impl's bindings | §2 |
| 10 | per arm: test, bindings, guard, `branch` | §4.5 |
| 11 | B2 compares the site too, and an ablation run shows each rule is needed | §8.1 (`site`), §8.3 |
| 12 | B1's gate carries the place-type check and compares `move`/`copy` with the evaluator's decision | §8.3 |

Counts corrected with it: 1,237 files in `tests/origins/unsound/`, 86 twins.

## 11. The registry row

`LOAN_FACTS_PASS.B0` in [`DECISIONS.tsv`](../DECISIONS.tsv), check `none` until B2's gate script exists. The
schedule and §12's rule are `LOWERED_IR.L-D8`.

## 12. Until the pass decides: what happens to an open S1 (added 2026-12-23)

From the v0.2.93 tag to B4. The rule is `VERDICTS-130.no-new-origin-surface-until-b3` made specific
([`LOWERED_IR`](LOWERED_IR.md) §14.6). It exists because a fix in the tree checker is code B4 deletes, and
because the lanes and the build slots it takes are the ones the builder and the solver need.

| Class | The S1 | What is done |
| --- | --- | --- |
| **now** | the pass never owns it (§6.6): method resolution, a compile-time value, a contract, `asm`, an internal error; a rule about a signature, a trait or a type | fixed where it is |
| **wall** | the pass will own it, and a wall that fails closed is a few lines with no new rule | the wall now; B4 lifts it |
| **lands** | the pass will own it, and a fix is written and READY before v0.2.94 is cut | it lands; no successor is started. One that misses the cut waits |
| **waits** | the pass will own it, and the fix would be a new rule in `origin_of`, `return_check`, the look-ahead, the loop replay, the join table or the capture join | the issue doc, and a row in `tests/origins/unsound/` with its `expect`. It is a known issue in the notes of every release until B4 closes it |

A waiting S1 costs a row, and the row is B2's gate: the pass must reject it, at the line the doc names. A
`hole` row of `DISAGREEMENTS.tsv` for it is expected, not a finding.

The S1 docs open on develop at `177afb9393` (23; the stem is the file name without its date). "By" is the rule of
this file that finds it, applied by hand as in §7.

| Stem | Class | By, or why not the pass's |
| --- | --- | --- |
| `a-receiver-typed-by-a-type-parameter-is-probed-through-its-instantiation` | now | method resolution |
| `a-field-or-element-typed-by-a-type-parameter-runs-the-referents-impl` | now | method resolution |
| `a-compile-time-f32-is-not-rounded-to-f32` | now | a compile-time value |
| `an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot` | now | a compile-time value and its slot |
| `a-recursive-generator-with-a-type-parameter-does-not-compile` | now | an internal error and invalid C |
| `next-on-a-mut-impl-iterator-parameter-is-e1301` | now | an internal error |
| `self-in-a-struct-fields-default-is-an-empty-type` | now | a compile-time value |
| `an-asm-out-may-share-an-input-register-and-positions-count-inputs-first` | now | `asm` |
| `a-member-that-returns-self-may-lend-its-receivers-own-storage` | now | a signature rule (§7 row 2; O7-d of VERDICTS-135) |
| `an-impls-associated-type-is-not-checked-against-the-traits-bound-on-it` | now | a trait rule (§6.6) |
| `the-value-of-an-assignment-holds-no-loan` | wall | §7 row 20: `old` is a local (§4.1) |
| `a-store-through-a-capture-reads-what-a-captured-cell-holds-at-the-literal` | wall | §7 row 21: the slot's class (§5.6) |
| `a-match-payload-bound-through-a-box-freezes-nothing-in-its-arm` | lands | §7 row 4 |
| `a-copy-made-in-a-loop-loses-the-back-edges-loan-after-the-loop` | lands | §6.4: the fixpoint over the back edge |
| `a-reference-to-a-holder-over-static-accepts-a-holder-of-local-references` | lands | `relate` at the call and N3 |
| `an-element-read-out-of-a-list-is-taken-for-a-static-value` | lands | the call's result position and N3: no root set that can be empty |
| `a-static-holder-in-a-loop-takes-what-its-source-is-given-later-in-the-loop` | lands | §6.4 and N3 |
| `a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin` | lands | §7 row 3 |
| `a-by-value-holder-parameter-is-returned-under-an-origin-it-does-not-have` | waits, unless a fix is READY by the v0.2.94 cut | §7 row 1: N1 |
| `a-value-of-one-type-parameter-stored-as-another-is-no-flow-at-the-call` | waits | in the instance's body the positions of `T` and of `U` are two named origins (§4.6), and the store is N1 |
| `a-closure-called-twice-moves-a-loan-between-its-captures-unseen` | waits | §5.6: the captures' positions are one class with the slot's, so there is no join to repeat |
| `a-loan-stored-into-a-borrowed-cell-ends-at-the-cells-own-last-use` | waits | §5.1 V2: a class is live while any member's local is, and a `&` to a cell is an equality (§6.2) |
| `a-mut-in-a-tuple-lent-to-a-call-keeps-the-store-from-its-target` | waits | `relate` on the tuple's type at the call: the `&mut` field's pointee is an equality with the target's position |

Ten are fixed now, two get a wall, six land if READY by the cut, five wait. The four rows marked "waits"
with no condition have no test of this file's rules yet: each needs its `unsound/` row, and the last three are
candidates for a row of the ablation run (§8.3), because the rule that finds each is one this file states and
nothing has executed.

Added 2026-12-25, an S1 filed after that census:

| Stem | Class | By, or why not the pass's |
| --- | --- | --- |
| `a-generic-body-may-return-its-parameters-place-as-a-type-variable-whose-argument-elides-its-origin` | waits | the generic body: N1 in the instance, where a position of `T` is a named origin (§4.6). The slot (`Impl(Fn(x : &T) -> T)` filled by a function or a closure that lends its parameter): N5, the place a slot lends for one call may not reach a variable that outlives the call; added to the pass before B4 because rule O2-d, which was to close it, comes after B4. Its rows are in `tests/origins/facts/review/`, since the tree checker accepts them |

Not classed: the S1s whose docs are on a lane's branch and not on develop. The coordinator classes each by the
table when its doc arrives.
