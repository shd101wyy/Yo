/-
Certificates of several sizes for one kernel or another to evaluate (`run.sh`). A measuring tool: nothing of `yo` uses it.

`CERTS` lists goals, "mulComm:5 addAssoc:32": a goal over bit-vectors and its width. Each is bit-blasted by Lean's library and
refuted by the SAT solver of Lean's toolchain, and this file gets theorems that say that a checker accepts the certificate, closed by `rfl`:

  Rec.<goal>    `Yo.Rup.check`, written with recursors
  Rup.<goal>    `Yo.Rup.go`, the same with `match` (only with `MATCH=1`)
  Cert.<goal>   `Std.Tactic.BVDecide.LRAT.check`, the checker of Lean's `bv_decide` (only with `LEANK=1`)

Lean's kernel judges each and its time is printed. `UNCHECKED=1` adds them without that.
-/
import Lean
import Yo.Rup
open Lean Meta Elab Command Std.Internal.Sat Std.Tactic.BVDecide Lean.Meta.Tactic.BVDecide

abbrev V (w i : Nat) : BVExpr w := .var i
abbrev bin {w} (a : BVExpr w) (o : BVBinOp) (b : BVExpr w) : BVExpr w := .bin a o b
/-- "a = b" is refuted: its negation is unsatisfiable when it holds. -/
def ne {w} (a b : BVExpr w) : BVLogicalExpr := .not (.literal (.bin a .eq b))

def addAssoc (w) := ne (bin (bin (V w 0) .add (V w 1)) .add (V w 2)) (bin (V w 0) .add (bin (V w 1) .add (V w 2)))
def mulComm (w) := ne (bin (V w 0) .mul (V w 1)) (bin (V w 1) .mul (V w 0))
def mulDist (w) := ne (bin (V w 0) .mul (bin (V w 1) .add (V w 2))) (bin (bin (V w 0) .mul (V w 1)) .add (bin (V w 0) .mul (V w 2)))

def nat (n : Nat) : Expr := mkRawNatLit n
def int (i : Int) : Expr := match i with
  | .ofNat n => mkApp (mkConst ``Int.ofNat) (nat n)
  | .negSucc n => mkApp (mkConst ``Int.negSucc) (nat n)
def list (t : Expr) (l : List Expr) : Expr :=
  l.foldr (fun a r => mkApp3 (mkConst ``List.cons [0]) t a r) (mkApp (mkConst ``List.nil [0]) t)
def arr (t : Expr) (l : List Expr) : Expr := mkApp2 (mkConst ``Array.mk [0]) t (list t l)
def nats (a : Array Nat) : Expr := arr (mkConst ``Nat) (a.toList.map nat)
def litT : Expr := mkApp2 (mkConst ``Prod [0,0]) (mkConst ``Nat) (mkConst ``Bool)
def lit (l : Nat × Bool) : Expr := mkApp4 (mkConst ``Prod.mk [0,0]) (mkConst ``Nat) (mkConst ``Bool) (nat l.1) (toExpr l.2)

def action (a : LRAT.IntAction) : Expr :=
  let i := mkConst ``Int; let ai := mkApp (mkConst ``Array [0]) i; let n := mkConst ``Nat
  match a with
  | .addEmpty id h => mkApp4 (mkConst ``LRAT.Action.addEmpty [0,0]) ai n (nat id) (nats h)
  | .addRup id c h => mkApp5 (mkConst ``LRAT.Action.addRup [0,0]) ai n (nat id) (arr i (c.toList.map int)) (nats h)
  | .addRat .. => panic! "rat"
  | .del ids => mkApp3 (mkConst ``LRAT.Action.del [0,0]) ai n (nats ids)

/-- The formula as data: a clause is made from its literals by the kernel. -/
def formula (l : List (List (Nat × Bool))) : CNF Nat := ⟨⟨l.map CNF.Clause.ofLiterals⟩⟩

def prove (nm : Name) (b : Expr) : CoreM Unit := do
  let ty := mkApp3 (mkConst ``Eq [1]) (mkConst ``Bool) b (mkConst ``Bool.true)
  let pf := mkApp2 (mkConst ``Eq.refl [1]) (mkConst ``Bool) (mkConst ``Bool.true)
  let t0 ← IO.monoMsNow
  if (← IO.getEnv "UNCHECKED").isSome then
    match (← getEnv).toKernelEnv.addDeclWithoutChecking (.thmDecl { name := nm, levelParams := [], type := ty, value := pf }) with
    | .ok env => setEnv (Environment.ofKernelEnv env)
    | .error _ => throwError "not added"
    return
  match (← getEnv).addDeclCore 0 0 (.thmDecl { name := nm, levelParams := [], type := ty, value := pf }) none with
  | .ok env => setEnv env; IO.println s!"{nm}: Lean's kernel accepts it in {(← IO.monoMsNow) - t0} ms"
  | .error e => IO.println s!"{nm}: Lean's kernel refuses it after {(← IO.monoMsNow) - t0} ms: {← (e.toMessageData {}).toString}"

def litBit (l : Nat × Bool) : Nat := 2 * l.1 + (if l.2 then 0 else 1)
def intBit (i : Int) : Nat := litBit (i.natAbs - 1, i > 0)
def mask (l : List Nat) : Nat := l.foldl (fun m k => m ||| (1 <<< k)) 0

/-- The tree over `c[i], c[i + s], c[i + 2 s], ...`. -/
partial def tree (c : Array Nat) (i s : Nat) : Expr :=
  if i + s < c.size then mkApp2 (mkConst ``Yo.Rup.Tr.node) (tree c i (2 * s)) (tree c (i + s) (2 * s))
  else mkApp (mkConst ``Yo.Rup.Tr.leaf) (nat (c.getD i 0))

/-- A certificate of `Yo.Rup.go`: the clauses (as masks and as lists), and the steps. -/
def ours (clauses : List (List (Nat × Bool))) (proof : Array LRAT.IntAction) : CoreM (Array Nat × Array (Array (Nat × Nat) × Nat)) := do
  let mut lits : Array (List Nat) := (clauses.map (·.map litBit)).toArray
  let mut ids : Std.HashMap Nat Nat := {}
  for i in [0:lits.size] do ids := ids.insert (i + 1) i
  let mut steps := #[]
  for a in proof do
    let some (id, c, hs) := (match a with
      | .addRup id c hs => some (id, c.toList.map intBit, hs) | .addEmpty id hs => some (id, [], hs) | _ => none) | continue
    let mut out : Std.HashSet Nat := Std.HashSet.ofList c
    let mut units := #[]
    let mut last := none
    for h in hs do
      let some d := ids[h]? | throwError "no clause {h}"
      match (lits[d]!).filter (!out.contains ·) with
      | [] => last := some d; break
      | [k] => units := units.push (d, k); out := out.insert (k ^^^ 1)
      | _ => throwError "clause {h} is no unit"
    let some d := last | throwError "no conflict"
    steps := steps.push (units, d)
    ids := ids.insert id lits.size
    lits := lits.push c
  return (lits.map mask, steps)

def steps (s : Array (Array (Nat × Nat) × Nat)) : Expr :=
  s.foldr (init := mkConst ``Yo.Rup.Steps.done) fun (u, d) r =>
    mkApp2 (mkConst ``Yo.Rup.Steps.step) (u.foldr (fun (d, k) r => mkApp3 (mkConst ``Yo.Rup.Hs.unit) (nat d) (nat k) r)
      (mkApp (mkConst ``Yo.Rup.Hs.last) (nat d))) r

def gen (tag : String) (e : BVLogicalExpr) (lean : Bool) : CoreM Unit := do
  let entry := e.bitblast.relabelNat
  let cnf := AIG.toCNF entry
  let clauses := cnf.clauses.toList.map (·.literals)
  let path : System.FilePath := (← IO.getEnv "WORK").getD "." ++ s!"/{tag}.lrat"
  let solver : System.FilePath := (← IO.getEnv "CADICAL").getD "cadical"
  let t0 ← IO.monoMsNow
  match ← runExternal cnf solver path true 300 false .default with
  | .error _ => IO.println s!"{tag}: satisfiable"
  | .ok cert =>
    let .ok proof := LRAT.parseLRATProof cert.toUTF8 | throwError "cannot parse"
    let mut rup := 0; let mut lits := 0; let mut hints := 0; let mut dels := 0
    for a in proof do match a with
      | .addRup _ c h => rup := rup + 1; lits := lits + c.size; hints := hints + h.size
      | .addEmpty _ h => rup := rup + 1; hints := hints + h.size
      | .addRat .. => throwError "rat"
      | .del ids => dels := dels + ids.size
    IO.println s!"{tag}: aig {entry.aig.decls.size}, clauses {clauses.length}, steps {rup}, literals {lits}, hints {hints}, deleted {dels}, cert {cert.length} bytes, solver {(← IO.monoMsNow) - t0} ms"
    let (cs, ss) ← ours clauses proof
    if (← IO.getEnv "MATCH").isSome then prove (.str `Rup tag) (mkApp3 (mkConst ``Yo.Rup.go) (tree cs 0 1) (steps ss) (nat clauses.length))
    prove (.str `Rec tag) (mkApp4 (mkConst ``Yo.Rup.check) (tree cs 0 1) (steps ss) (nat clauses.length) (nat (cs.size - 1)))
    if lean then
      let fT := mkApp2 (mkConst ``Prod [0,0]) (mkConst ``Nat) (mkConst ``Bool)
      let f := mkApp (mkConst ``formula) (list (mkApp (mkConst ``List [0]) fT) (clauses.map fun c => list litT (c.map lit)))
      let p := arr (mkConst ``LRAT.IntAction) (proof.toList.map action)
      prove (.str `Cert tag) (mkApp2 (mkConst ``LRAT.check) p f)

run_cmd liftCoreM do
  let some l ← IO.getEnv "CERTS" | return
  for t in l.splitOn " " do
    let [n, w] := t.splitOn ":" | throwError "CERTS"
    let w := w.toNat!
    let e ← match n with | "addAssoc" => pure (addAssoc w) | "mulComm" => pure (mulComm w) | "mulDist" => pure (mulDist w) | _ => throwError "no goal {n}"
    gen s!"{n}{w}" e ((← IO.getEnv "LEANK").isSome)
