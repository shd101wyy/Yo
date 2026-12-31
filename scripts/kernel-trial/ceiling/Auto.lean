/-
What Lean's own automation makes of the obligations that Yo's prover leaves open
(plans/backlog/PROOF_KERNEL.md §11.8, first measurement). `run.sh` runs it.

$GOALS holds records of `Yo.Proved.<name>`, whose type is the obligation. A line for each: the name,
and for each tactic its answer, the milliseconds, how many axioms beyond Lean's three the proof names, and the
steps of the SAT certificate. An answer is `proved`, `false` (a counter-example was found), `timeout`, `open`
or `no: <why>`. SHARD=i/n takes each n-th, ONLY=<text> those with it in the name, TACTICS=<a,b> only these.
-/
import Check
import Yo.Lia
import Std.Tactic.BVDecide
open Lean Meta Elab Command Term Tactic

/-- Every theorem of the file (`Check.lean` reads a line). -/
def readAll (path : String) : IO (Array TheoremVal) := do
  let mut tables : Tables := {}
  let mut out := #[]
  let h ← IO.FS.Handle.mk path .read
  repeat
    let line ← h.getLine
    if line.isEmpty then break
    match (do (readLine (← Json.parse line)).run tables) with
    | .error why => throw (.userError why)
    | .ok (none, t) => tables := t
    | .ok (some thm, t) => tables := t; out := out.push thm
  return out

def tries : List (String × String) := [
  ("bv_decide", "(intros; (try simp only [BitVec.add_eq, BitVec.sub_eq, BitVec.mul_eq, BitVec.neg_eq, BitVec.not_eq, BitVec.and_eq, BitVec.or_eq, BitVec.xor_eq, BitVec.umod_eq, BitVec.udiv_eq, BitVec.smtUDiv_eq, BitVec.shiftLeft_eq, BitVec.ushiftRight_eq] at *); first | done | bv_decide (config := { timeout := 20 }))"),
  ("bv_omega", "(intros; (try simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not, BitVec.sub_eq, BitVec.add_eq] at *); first | done | bv_omega)"),
  ("simp_all", "(intros; simp_all)"),
  ("grind", "(intros; grind)")]

/-- The same proposition with numerals through `OfNat`, as Lean's elaborator writes them. -/
def usual (e : Expr) : Expr := e.replace fun | .lit (.natVal n) => some (mkNatLit n) | _ => none

def outcome (type : Expr) (tac : String) : TermElabM (String × Nat × Array Name × String) := do
  let t0 ← IO.monoMsNow
  let .ok stx := Parser.runParserCategory (← getEnv) `tactic tac | throwError "parse"
  let s ← saveState
  let r : String × Array Name ← tryCatchRuntimeEx (do
      withCurrHeartbeats do
      let g ← mkFreshExprMVar (usual type)
      withOptions (fun o => maxRecDepth.set ((((maxHeartbeats.set o 400000).setBool `trace.Meta.Tactic.sat true)).setBool `linter.unusedSimpArgs false) 4000) do
        let left ← Term.withoutErrToSorry <| Tactic.run g.mvarId! (Tactic.withoutRecover (evalTactic stx))
        let e ← instantiateMVars g
        if !left.isEmpty then pure ("open", #[]) else
        if e.hasSorry || e.hasMVar then pure ("sorry", #[]) else
        let n := `Yo.auto
        let env ← getEnv
        -- the kernel judges the term
        match env.addDeclCore 0 0 (.thmDecl { name := n, levelParams := [], type, value := e }) none with
        | .ok env => setEnv env; pure ("proved", (← collectAxioms n).filter (!#[`propext, `Quot.sound, `Classical.choice].contains ·))
        | .error _ => pure ("kernel refuses", #[]))
    (fun ex => do
      let m := (← ex.toMessageData.toString)
      pure (if (tac.splitOn "bv_decide").length > 1 && (m.splitOn "counterexample").length > 1 && (m.splitOn "spurious").length == 1 then "false" else if (m.splitOn "timed out").length > 1 then "timeout"
        else "no: " ++ ((m.replace "\n" " ").take 400).toString, #[]))
  let mut size := ""
  for t in (← getTraces) do
    for w in (← t.msg.toString).splitOn "LRAT proof has " do
      if (w.splitOn " steps after").length > 1 then size := (w.splitOn " ").head!
  s.restore
  modifyTraceState (fun s => { s with traces := {} }); Core.setMessageLog {}
  return (r.1, (← IO.monoMsNow) - t0, r.2, size)

set_option maxHeartbeats 0 in
run_cmd liftTermElabM do
  let path := (← IO.getEnv "GOALS").getD "few.ndjson"
  let only := (← IO.getEnv "TACTICS").map (·.splitOn ",")
  let (i, n) := match ((← IO.getEnv "SHARD").getD "0/1").splitOn "/" with | [a, b] => (a.toNat!, b.toNat!) | _ => (0, 1)
  let out ← IO.FS.Handle.mk ((← IO.getEnv "OUT").getD "/dev/stderr") .write
  let mut k := 0
  for t in ← readAll path do
    if let some f := (← IO.getEnv "ONLY") then if ((toString t.name).splitOn f).length == 1 then continue
    k := k + 1
    if k % n != i then continue
    let mut line := toString t.name
    for (nm, tac) in tries do
      if let some o := only then if !o.contains nm then continue
      let (r, ms, ax, size) ← outcome t.type tac
      line := line ++ s!"\t{nm}\t{r}\t{ms}\t{ax.size}\t{size}"
    out.putStrLn line; out.flush
