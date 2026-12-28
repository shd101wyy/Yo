# The two ledgers of the loans pass

[`LOAN_FACTS_PASS.md`](../../../plans/backlog/LOAN_FACTS_PASS.md) §8. Under `YO_BORROW_FACTS` the tree checker
records its rejections of the five codes the pass owns (E0910, E0911, E0912, E0923, E0942) and goes on, the pass
judges the same body from its lowered form, and each body that either side rejects prints one line:

```text
[loan-facts] <key> instance=<i|-> checker=<code>@<token> then=<code>@<token> … pass=<code>@<token>:<rule> pass-then=… [unreached=…] [needs=…] [skip=…]
```

`src/evaluator/loans/rejections.yo` writes the line and `src/evaluator/loans/report.yo` the text from `pass=` on.
`scripts/yir-facts-gate.sh` runs the corpora one program a process and hands the logs to
`scripts/yir-facts-compare.py`, which reads the two files of this directory.

## `review/`

Programs the pass is judged on that are no part of `tests/origins/unsound/`, whose every negative program the TREE
checker must reject in CI (`scripts/origins-unsound.sh`): here are the ones it accepts and the pass must not. Each has
the header `// expect: E0xxx | accept`, as there, and is a unit `review/<name>` of `scripts/yir-facts-gate.sh`.

The first set is an independent review's of 2026-12-24: 18 programs that are a use-after-free where a borrow rule
accepts them (`f*`, `extra-*`) and 4 right ones a stricter rule refused (`r*`). Each names the review's hole in its
second line; the holes of the tree checker have their `issues/` docs, named by the `hole` rows below. The pass
rejects all 18 and accepts the four right ones.

The second set (`sr-*`, 35 programs) is from the parked lane deref-store-root (`v0292/deref-store-root`), which
closed the same holes in the tree checker before the pass took them over. They are the rows of that lane, of 306,
on which the pass and the row's header disagreed on the first combined tree that judged them, plus the rows whose
header recorded the lane's own over-refusal: those four headers are `accept` here, and the second line of each
says what the lane did. `sr-param-origin-future-forwarded` and its `-by-value` twin are E0909, a rule the pass
does not own.

`element-read-loop-late` and its accepted twin `-pos` are a hole found on develop on 2026-12-25: a list read at
the top of a loop's body and pushed into below it.

Three pairs of 2026-12-25 are stores the tree checker does not see at a call, each with its accepted twin `-pos`:
`where-bound-sink-store` (through `where(S <: Sink(R))`), `where-bound-fnmut-store` (through
`where(F <: (FnMut(arg : R) -> unit))`) and `closure-param-outer-origin-store` (a closure whose parameter spells an
outer origin). The pass rejects all three (the second since the tree of combined-12).

`binder-*` (34 programs, 2026-12-25) are pairs that differ in one name: in `-p` the calling function's origin
binder is `p`, the name of the binder of the impl whose method it calls, and in `-q` it is `q`. The tree checker
reads the method result's origin as the caller's binder of that name, so of the nine rejecting shapes
(`binder-list-enumerate`, `binder-method-*`) it accepts `-p` and rejects `-q`: nine `hole` rows, which name the
issue on `v0294/iterator-origin-binder` by its stem until that branch lands. The eight right shapes (`binder-r-*`)
are accepted under both names. The pass gives both programs of a pair one verdict (combined-12).

`r01-loop-field-text-renamed` is `r01-loop-field-text` with its origin parameter named `q`: the tree checker
accepts one and refuses the other, and both are right.

Four right programs of 2026-12-25 are entry conditions of rule O2-d (a type definition names every origin it
holds), which waits for B4 because the tree checker refuses them and the pass accepts them:
`static-field-beside-named-origin` and `static-field-beside-generic-field` (P1), `member-self-result-assigned-twice`
(P5) and `holder-copy-through-reference-returned` (P6). Each has a `precision` row, so the gate fails if the pass refuses one. An
accepted program of `tests/origins/unsound/` that the tree checker refuses has a row in
`tests/origins/BOTH-REFUSE.tsv` as well: a user gets the tree checker's error for it until the pass decides alone
(LOAN_FACTS_PASS §8.5, item 2a).

`typevar-result-lends-parameter` (with its accepted twin `-pos`) and `typevar-result-lends-receiver` are the
generic-body half of the open S1 on a result written with a type variable: the tree checker accepts both and the
pass rejects both in the instance of the callee.

The sets of 2026-12-26 are pairs of a rejecting program and its accepted twin `-pos`: `capture-raw-*` (a raw pointer
captured by value, in an instance of a generic function, a nested closure, an `io.async`, a `gen` and a `coro`; the
twin captures the same place by borrow), `captured-static-reference`, `reference-local-lent-as-static` (an open S1 of
the tree checker), `two-phase-argument-read-through-a-view`, `closure-result-*` (what the result of a closure slot
holds, LOAN_FACTS_PASS §6.3) and `impl-parameter-erased-*` (a closure behind an `Impl` parameter put into a `Dyn`,
§6.6: the rejecting ones are E0909, which the pass does not own). `capture-flow-*` is what a closure's body puts from
one capture into another (§5.6): by a call, by a closure inside it, under a branch, on a loop's second turn, out of a
`match` payload, in an `io.async`, over two calls, through a captured holder's field and between two lists; the twin
has the same captures and does not mix them. `two-phase-element-pushed-again` and `annotated-reference-of-a-reference`
are two more pairs, for §5.3 (C2) and for the origin an annotation spells.

`fn-slot-hidden-lend`, `fn-slot-elided-lend` and `closure-slot-hidden-lend` are the slot half of that S1: a
function or a closure that lends its parameter fills a slot `Impl(Fn(x : &T) -> T)` at a `T` whose definition hides
its origin (`-elided-`: whose type argument elides it). The tree checker accepts all three. A closure literal has no
written signature, so its body decides, and `closure-slot-hidden-lend-pos` is its accepted twin. A function is
judged by its signature: `fn-slot-hidden-copy` copies what its parameter holds and is refused with
`fn-slot-hidden-lend`, because the two are one type; the accepted twin is `fn-slot-named-copy-pos`, where the holder
names its origin and the result is written over it (the tree checker refuses that one). The pass refuses the three
functions at the call that hands them to the slot (N5) and the lending closure in its own body (N1).

Five sets of 2026-12-26 are about what a value of another type holds, or gives out, at a suspension:

- `gen-item-*` and `generator-item-outlives-the-list`: a generator's item is a borrow that its caller keeps while the
  body goes on. Handing out the same place twice is refused, two elements or two fields are accepted (`-pos`).
- `opaque-iterator-item-outlives-*`: an item of an iterator behind an `Impl(Iterator(Item := &T))` holds what the
  iterator holds and never the borrow that `next` is called with, so it outlives the iterator (`-pos`) and not the list.
  An impl whose item borrows its receiver is refused itself (`impl-item-reborrows-the-receiver`).
- `rc-across-await-*`, `arc-across-await-thread-pos` and `global-across-await`: a borrow of what a counted cell holds
  is kept across an `await` when the body owns a count of the cell; it is refused when the count is in a place that
  another task can write (rules 3 and 4).
- `*-element-store`, `element-part-store*`, `field-type-spells-a-part-of-its-origins` and
  `match-binding-payload-stored-in-async`: a store that the tree checker does not relate to the container.
- `static-list-*-of-a-local`: a container declared over `static` that is given a reference to a local (E0912).

`result-holds-*` are about what an `Impl(...)` result holds, which the pass reads from the callee's body
(LOAN_FACTS_PASS §4.6): the accepted ones lend a local to a callee that copies it, or change a place the result does
not hold, for a future, a closure and a generator; each has a twin where the result does hold the place. The tree
checker refuses the two accepted generators, `result-holds-none-generator` and `result-holds-one-parameter-generator`.
`result-holds-static-*` call one function with a `static` origin and with a local, in each order; the directory
`review/modules/` has the module one of them imports, and the gate runs no program of it.

Twelve pairs of 2026-12-27 are the open S1s of the tree checker that had no row: `by-value-holder-returned-*`,
`array-element-of-another-origin-*`, `box-of-another-origin-*`, `two-origins-of-a-holder-*`, `cell-filled-while-*`,
`mut-in-a-tuple-lent-*`, `reference-read-out-of-a-holder-*`, `holder-over-static-lent-*`, `captured-cell-filled-after-*`,
`value-of-one-type-parameter-*`, `element-lent-as-a-static-*` and `element-behind-a-mut-field-*`.

`own-elided-field-*` are about a definition with a field that elides its origin and has the type that a type parameter
stands for (`struct(v : T, r : &ArrayList(i32))` at `T := &ArrayList(i32)`). The two fields hold two things when the
constructor marked the argument's origins (LOAN_FACTS_PASS §3, `_mark_told`). Rule O2-d will refuse such a definition.

`one-type-at-two-origins-*` have one type at two patterns of origins in one body (`Iter(Tok(p), p)` and `Iter(Tok(p), q)`,
in either order): what a field of it holds follows from the names, so the walk of types knows the two as two instances
(`_Node.said`, `src/evaluator/loans/relate.yo`). The `r01-*` programs have the two in different bodies.

`rule-*` (32 programs, 2026-12-28) are one program for each error site of the tree checker that no other program
reached; the second line names the site. Five are accepted (`-pos`), two of them where the checker was wrong. The
other sites and their programs are in the text of the PR that made the pass decide.

`coro-slot-that-a-callee-*`, `operand-*`, `closure-returned-over-*` and `generator-over-a-function-parameter-*` are
programs of `tests/*.test.yo` on which the two sides differed when the pass took over, each with its twin.

`claims-static-*` (2026-12-28) are programs in which a type says `static` of a value that may hold a local, one for
each place that takes a type from a value: an assignment, a join, a capture, a type argument. A generic callee and a
literal rely on it, so the value has to be `static` there
(`issues/fixed/2026-12-28-a-variable-takes-the-origins-of-the-value-stored-in-it.md`).

`narrower-static-result-*` (2026-12-28) are calls of a trait's method that lends from its receiver, by an impl that
returns `static`.

`bound-gives-*` (2026-12-28) are generic functions that return what a member of a bound gives them, and their callers
(`issues/fixed/2026-12-28-a-result-of-a-bounds-method-is-refused-as-another-type-variables.md`).

## `DISAGREEMENTS.tsv`

One row for each difference that the rules below do not excuse. Columns, separated by tabs:

| Column | Holds |
| --- | --- |
| `id` | the unit: `unsound/<name>`, `corpus/<id>`, `generators/<id>`, `review/<name>` for a program of a corpus; `run/src` or `run/std` for the check of a whole tree, whose bodies without a verdict are counted and whose rows are judged only where the manifest has the run. Never a `#<node>` |
| `checker` | the checker's entry the row is about, `<code>@<module>:<row>`; `-` when it has none |
| `pass` | the pass's entry, the same way; `ACCEPT` or `-` when it has none |
| `kind` | one of the kinds below |
| `evidence` | what shows the row is right: a rustc twin and a sanitizer run, the reason of a `code` or `site` row, the twin's unit id of a `follow-on` row or `mark`, `dead-after:<module>:<row>` of a `design` row for an unreached line |
| `issue` | the stem of the `issues/` doc; a `hole` always has one |

The kinds, as §8.1 defines them: `hole` (the checker accepts what the pass rejects, and the program is unsound),
`precision` (the checker rejects what the pass accepts; the row covers every left-over entry of the checker in
that unit), `missed` (the checker rejects what the pass accepts, and the program is unsound: a user is safe while
both must accept, and the pass may not decide alone while such a row stands; it names an issue), `pass-bug`, `facts-wrong`, `design`, `code` (one line under two codes, or the two sides' first
entries differ by code), `site` (one violation on two lines, or the firsts differ by line), `follow-on` (an entry
that exists only because its side went on after an earlier rejection; its `evidence` is the unit of the twin
`<name>.repaired.yo`, which that side accepts), `cut-short` (a rule the pass does not own ended the body after an
owned rejection; a row by name), `no-verdict` (a body that runs and that the pass does not judge: it is not lowered;
where the pass decides, the checker's rejection of it stands, and B4 wants no such row).

A difference with no row fails the job. So does a row that explains nothing any more.

**An entry in the caller of a refused callee.** The pass judges a call by the callee's written signature, as
rustc does, so a body that breaks its signature is one entry, in that body. The checker often refuses the caller
too. When it refuses the caller also with the callee repaired (its body keeps its signature), its entry there is
an over-refusal and the row is `precision` with `-` in the `pass` column: the evidence names the rule that makes
the caller right, the rustc twin that reports the callee alone, and the repaired callee the checker was run on.

## What needs no row

- **Both sides reject a line under different codes** and one of the codes is paired: the other entry is listed in
  the report (`same-line`) and needs no row. The checker's first entry is never excused this way.
- `signature` lines (an owned code raised by the check of an impl member's signature against its trait's) and
  units whose expected code the pass does not own (`not-owned`) are counted by the line and by the code.
- **An entry at `auto-generated:<row>:<column>`**, of either side, in a body of another module is read as that
  module's `<row>`: a statement made from a node the evaluator rewrote (a projection tail's `&mut place`) carries a
  generated token with the source's row and column. In a body that is itself generated (a `Drop` impl's `drop`) it is
  read as the row of the module that the other side's entry of that code and row names.
- **The definition-time trial of a generic body** (`pass=skip:open` or `pass=skip:unlowered` with `skip=abstract`, or
  `pass=skip:open` beside an instance at the same position that has a verdict). §2 does not lower a trial: its
  instances are judged. The run counts it (`trial`). What the checker says of the trial is an entry like any other:
  the same entry of an instance pairs it, or it needs its row.

## Two marks the pass writes, and the evidence each gives its row

The pass differs from the checker in two ways that it can see itself, and it writes each into its half of the
line. The tool counts the left-over entries that carry a mark in every run (`marked:n-follow-on`,
`marked:unreached`, printed also when they are 0). **A marked entry is a left-over like any other: it needs its
row.** B2 decides whether the pass may replace the checker, so nothing is excused there by position. What the
mark buys is cheaper evidence than a twin, checked by the tool in every run:

- **An entry that exists only because of an earlier refusal** (`:N1+`, `:N2+`, `:N3+`, `:N4+`). A placeholder or
  a loan that N1 to N4 refused stays in the class it entered, so a later flow out of that class is refused
  again. The solver solves such a body a second time, where a refused put does not enter the class (it is still
  judged and reported at that put), and marks each N entry that only the first solve has. The mark is by cause:
  a second, independent violation is in both solves and carries none. Its row is `follow-on` with the evidence
  `mark`, and the tool checks that the entry the row names carries the mark.
- **A line no path reaches** (`unreached=<module>:<row>;…`). The solver judges the statements a path from the
  body's entry reaches, as rustc does; the checker also judges code after a `return` or a `panic`. The pass lists
  a line when every statement of it is unreached. Its row is `design` with the evidence
  `dead-after:<module>:<row>`, the line of the `return(…)` or `panic(…)` that ends the path, and the tool checks
  two things that share no code: the entry's line is in the body's `unreached=`; and in the source text the named
  line begins with `return(` or `panic(`, the entry's line comes after it, and between the two the nesting of `{`
  and `(` never falls below the named line's. A `design` row whose evidence held blocks no gate; any other
  `design` row is an open fault.

`--excuse-known` (the gate script and the tool) takes the marked entries that no row names out of the
left-overs and counts them as `excused:…`, for reading a first report. No gate runs with it, and it never
excuses the checker's first entry. If a full run shows many such rows, that is a reason to change the pass, not
to excuse them. `--source-root <dir>` says where a `<module>` is read from (default: the working directory).

## The ablation run

With `YO_BORROW_FACTS_ABLATE=1` the pass solves each body again with each rule switched off and writes the rules
whose absence changes the body's entries as `needs=<rule>,…`. The gate prints, for each rule, how many units need
it; a rule that no unit needs is reported, and gets a row of the corpus before B3 (§8.3).
`YO_BORROW_FACTS_OFF=<rule>,…` switches rules off for a whole run. `YO_BORROW_FACTS_SHOW=<name>` prints, before the
line of each closed body of that name (`*`: of every body), a `[loan-facts-show] <key> <name>` line and the
facts the pass derived for it, one a line: the loans, the flows, the equalities, the bounds. A verdict is traced
with it: the body from `YO_YIR=dump:<name>`, its facts from this knob.

## `DROPS.tsv`

One row for each difference between the drop trace of the C emitter (`YO_DROP_TRACE=1`) and the `drop` and
`storage_dead` statements of the lowered body (§8.2). `scripts/yir-drop-compare.sh` compiles each program once
under both knobs and hands the logs to `scripts/yir-drop-compare.py`. The emitter's lines are `[drop-trace]`
(`src/codegen/utils/drop-trace.yo`), the body's are `[yir-drops]` (`drop_lines` in
`src/evaluator/loans/report.yo`), and both name a body by `<module>:<row>:<column>#<root node>`, which is the
same number inside one process.

What is compared, for each emission of a body:

- **Drops.** A drop is a target (a variable's name and where it is declared, or a temporary and where it was
  made) at a node (the block, the exit or the statement it stands at). Every emitted drop has a `drop` statement
  with the same target at the same node, and the reverse. The two sides' reasons are printed and not compared:
  the emitter has twelve and the body six.
  Two shapes are counted and are not differences. The emitter writes a node's drops after the node, so at a call
  that never returns they are C that never runs, and so are the drops at the end of a body no path of which
  returns: the body ends in `diverge` there and has no statement (its trace says where: `diverge`, `never`). And
  for a `consume(x)` the emitter names the argument where the body names the call.
- **Order.** Where several drops stand at one node, they stand in one order.
- **Temporaries.** Every `temp-end how=drop` of the trace (a temporary that ends right after its drop) has a
  `storage_dead` of a local without a name at the same node. A `temp-end how=scope` (a temporary that was moved
  out or has nothing to drop, ending with its C block) is paired the same way; one that finds no `storage_dead`
  is counted ("temporaries the emitter ends with their block and the body does not have") and is not a
  difference: a body that writes such a value straight into its place has no temporary for it, and rule V6
  already holds every temporary the body has to a `storage_dead`. The reverse is not asked: the body makes a
  temporary of every operand, the emitter of the ones it needs.
- **Slots.** At each suspension every local the body finds live across it (`live_across`, `LiveMode.Value`) has
  a frame slot, and the temporaries live across it are no more than the temporaries and operands the frame holds.
  `--slots both` also reports a slot of a local that is not live across.

Columns, separated by tabs:

| Column | Holds |
| --- | --- |
| `id` | the unit: `unsound/<name>` for a program of the corpus, the path without `.test.yo` for a test file |
| `body` | the body's position `<module>:<row>:<column>`, and ` [<instance>]` after it for an instance. Never a `#<node>` |
| `difference` | the line the tool printed for it, after the body's name |
| `kind` | `codegen-bug` (the emitter is wrong; an issue is filed), `facts-wrong` (the builder is wrong and is fixed), `order` (the same drops in another order, with no access between) |
| `issue` | the stem of the `issues/` doc; a `codegen-bug` always has one |

A difference with no row fails the job, and so does a row that closes nothing any more. An emitted body that was
not lowered was not compared, and fails too unless the run says `--allow-unlowered`. With `--gate ck1` an open
`facts-wrong` row fails: CK1 wants none ([`LOWERED_IR.md`](../../../plans/backlog/LOWERED_IR.md) §14.4).

## The lowering's counts

`scripts/yir-lower-all.sh` is CK1's first item: it runs `check ./src`, `check ./std` and the language tests under
`YO_YIR=survey`, adds up the builder's `[yir] <reason>: <n>` lines and fails when a body was refused or not
lowered, when a skip has a reason §2 does not name, when rule V8 found something, or when a body that does not
suspend holds an `opaque`. `--sum <log>…` adds up logs that exist, such as the ones the two scripts above keep
under `$OUT`.

## What B4 deletes

`python3 -I scripts/yir-b4-list.py` prints the list for the `b4` lanes
([`LOWERED_IR.md`](../../../plans/backlog/LOWERED_IR.md) §14.4, step 2), from the tree it is run in: every
definition of `src/evaluator` and `src/types` that names one of the five constants the pass owns (`raise`), and,
repeated until nothing joins, every definition all of whose uses are in the list (`dead-with`: a helper, a table,
a type). A definition that calls `note_signature_rejection`, and a raise only such a one calls, is `signature`:
the check of an impl member's signature against its trait's raises the same codes and stays. For each row the
last column names the definitions outside the list that use it, which for a raise are the call sites to edit.
The list is a superset to read: a raise that also computes what the evaluator keeps loses its rejection and
keeps the rest. It is printed, not stored, because the tree checker still changes; `--summary` counts by file.
