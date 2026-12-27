/-
Net N5 of plans/backlog/PROOF_KERNEL.md §11.6: Lean's own kernel judges what Yo's kernel accepted.

  lean --run Check.lean <proofs.ndjson>

The file holds the theorems of `yo check --report --proofs-to` as records of Lean's export
format, without the constants they name: those come from the modules this program imports
(`Yo.Lia` and Lean core), which Lean compiled itself. Each theorem goes to the kernel through
`addDeclCore`. `check-proofs.sh` runs it.
-/
import Lean
open Lean

structure Tables where
  names : Array Name := #[.anonymous]
  levels : Array Level := #[.zero]
  terms : Array Expr := #[]

abbrev Read := StateT Tables (Except String)

def num (j : Json) (key : String) : Except String Nat := do (← j.getObjVal? key).getNat?

def at' {α} (xs : Array α) (i : Nat) : Except String α :=
  match xs[i]? with
  | some x => .ok x
  | none => .error s!"the number {i} names nothing read before"

def nameOf (j : Json) (key : String) : Read Name := do at' (← get).names (← num j key)
def termOf (j : Json) (key : String) : Read Expr := do at' (← get).terms (← num j key)
def levelOf (j : Json) : Read Level := do at' (← get).levels (← j.getNat?)

def binder (j : Json) : Except String BinderInfo := do
  match ← (← j.getObjVal? "binderInfo").getStr? with
  | "default" => return .default
  | "implicit" => return .implicit
  | "strictImplicit" => return .strictImplicit
  | "instImplicit" => return .instImplicit
  | other => throw s!"an unknown binder info: {other}"

def readName (j : Json) : Read Name := do
  if let .ok s := j.getObjVal? "str" then
    return .str (← nameOf s "pre") (← (← s.getObjVal? "str").getStr?)
  let n ← j.getObjVal? "num"
  return .num (← nameOf n "pre") (← num n "i")

def readLevel (j : Json) : Read Level := do
  if let .ok a := j.getObjVal? "succ" then return .succ (← levelOf a)
  if let .ok a := j.getObjVal? "param" then return .param (← at' (← get).names (← a.getNat?))
  let isMax := (j.getObjVal? "max").isOk
  let xs ← (← j.getObjVal? (if isMax then "max" else "imax")).getArr?
  let a ← levelOf (← at' xs 0)
  let b ← levelOf (← at' xs 1)
  return if isMax then .max a b else .imax a b

def readTerm (j : Json) : Read Expr := do
  if let .ok a := j.getObjVal? "app" then return .app (← termOf a "fn") (← termOf a "arg")
  if let .ok a := j.getObjVal? "bvar" then return .bvar (← a.getNat?)
  if let .ok a := j.getObjVal? "sort" then return .sort (← levelOf a)
  if let .ok a := j.getObjVal? "const" then
    let us ← (← (← a.getObjVal? "us").getArr?).toList.mapM levelOf
    return .const (← nameOf a "name") us
  if let .ok a := j.getObjVal? "lam" then
    return .lam (← nameOf a "name") (← termOf a "type") (← termOf a "body") (← binder a)
  if let .ok a := j.getObjVal? "forallE" then
    return .forallE (← nameOf a "name") (← termOf a "type") (← termOf a "body") (← binder a)
  if let .ok a := j.getObjVal? "letE" then
    return .letE (← nameOf a "name") (← termOf a "type") (← termOf a "value") (← termOf a "body") false
  if let .ok a := j.getObjVal? "proj" then
    return .proj (← nameOf a "typeName") (← num a "idx") (← termOf a "struct")
  if let .ok a := j.getObjVal? "natVal" then
    match (← a.getStr?).toNat? with
    | some n => return .lit (.natVal n)
    | none => throw "a natural literal that is not decimal"
  if let .ok a := j.getObjVal? "strVal" then return .lit (.strVal (← a.getStr?))
  throw s!"an unknown record: {j.compress}"

/-- The theorem that `j` states, or none for a record that states a name, a level or a term. -/
def readLine (j : Json) : Read (Option TheoremVal) := do
  if let .ok i := j.getObjVal? "in" then
    let n ← readName j
    unless (← i.getNat?) == (← get).names.size do throw "a name's number is not the next one"
    modify fun t => { t with names := t.names.push n }
    return none
  if let .ok i := j.getObjVal? "il" then
    let l ← readLevel j
    unless (← i.getNat?) == (← get).levels.size do throw "a level's number is not the next one"
    modify fun t => { t with levels := t.levels.push l }
    return none
  if let .ok i := j.getObjVal? "ie" then
    let e ← readTerm j
    unless (← i.getNat?) == (← get).terms.size do throw "a term's number is not the next one"
    modify fun t => { t with terms := t.terms.push e }
    return none
  let t ← j.getObjVal? "thm"
  return some { name := ← nameOf t "name", levelParams := [], type := ← termOf t "type", value := ← termOf t "value" }

def main (args : List String) : IO UInt32 := do
  let [path] := args | throw (.userError "usage: lean --run Check.lean <proofs.ndjson>")
  initSearchPath (← findSysroot) (← searchPathRef.get)
  let env ← importModules #[{ module := `Yo.Lia }] {}
  let mut tables : Tables := {}
  let mut good := 0
  let mut bad := 0
  let mut row := 0
  for line in ← IO.FS.lines path do
    row := row + 1
    match (do (readLine (← Json.parse line)).run tables) with
    | .error why => throw (.userError s!"{path}:{row}: {why}")
    | .ok (none, t) => tables := t
    | .ok (some thm, t) =>
      tables := t
      match env.addDeclCore 0 0 (.thmDecl thm) none with
      | .ok _ => good := good + 1
      | .error _ =>
        bad := bad + 1
        IO.eprintln s!"{path}:{row}: Lean's kernel refuses {thm.name}"
  if good + bad == 0 then throw (.userError s!"{path} has no theorem, so nothing was checked")
  IO.println s!"Lean {Lean.versionString}: {good} theorems accepted, {bad} refused"
  return if bad == 0 then 0 else 1
