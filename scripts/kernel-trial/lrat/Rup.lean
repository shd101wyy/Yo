/-
A checker of clausal proofs (LRAT without RAT steps) for a kernel to evaluate: a clause is one natural number, a bit for
each literal, so that a kernel does each step of unit propagation with a few operations on naturals.

The literal `2 * v` says that variable `v` is true, and `2 * v + 1` that it is false. All clauses, the given and the learned ones,
are in one tree, and a learned clause may use the ones before it. So nothing is inserted while the proof is checked.
-/
namespace Yo.Rup

inductive Tr where
  | leaf (c : Nat)
  | node (l r : Tr)

/-- The clause `i`: its lowest bit says left or right. -/
def Tr.get : Tr → Nat → Nat
  | .leaf c, _ => c
  | .node l r, i => match i % 2 with
    | 0 => l.get (i / 2)
    | _ => r.get (i / 2)

/-- What makes a clause follow: each clause named has at most one literal that is not known to be false. -/
inductive Hs where
  | last (d : Nat)
  | unit (d k : Nat) (r : Hs)

/-- `k x`, with `x` evaluated once. -/
@[inline] def force {α : Type} (x : Nat) (k : Nat → α) : α :=
  match x with
  | 0 => k 0
  | n + 1 => k (n + 1)

theorem force_eq {α} (x : Nat) (k : Nat → α) : force x k = k x := by cases x <;> rfl

/-- `c` has no literal outside of `f`. -/
def sub (c f : Nat) : Bool := Nat.beq (c ||| f) f

/-- `f`: the literals known to be false. Only clauses before `i` are used. -/
def run (t : Tr) (i : Nat) : Hs → Nat → Bool
  | .last d, f => match Nat.blt d i with
    | true => sub (t.get d) f
    | false => false
  | .unit d k r, f => match Nat.blt d i with
    | true => match sub (t.get d) (f ||| (1 <<< k)) with
      | true => force (f ||| (1 <<< (k ^^^ 1))) (run t i r)
      | false => false
    | false => false

inductive Steps where
  | done
  | step (h : Hs) (r : Steps)

/-- The clauses from `i` on follow, and the last of them is empty. -/
def go (t : Tr) : Steps → Nat → Bool
  | .done, _ => false
  | .step h .done, i => match t.get i with
    | 0 => run t i h 0
    | _ => false
  | .step h r, i => match run t i h (t.get i) with
    | true => go t r (i + 1)
    | false => false

/-- The value of a literal. -/
def lit (a : Nat → Bool) (j : Nat) : Bool := (a (j / 2)) ^^ (j % 2 == 1)

def Holds (a : Nat → Bool) (c : Nat) : Prop := ∃ j, c.testBit j = true ∧ lit a j = true
def Out (a : Nat → Bool) (f : Nat) : Prop := ∀ j, f.testBit j = true → lit a j = false

theorem sub_spec {c f : Nat} (h : sub c f = true) (j : Nat) (hj : c.testBit j = true) : f.testBit j = true := by
  have h := Nat.eq_of_beq_eq_true h
  rw [← h, Nat.testBit_or, hj, Bool.true_or]

theorem bit_iff (k j : Nat) : (1 <<< k).testBit j = true ↔ j = k := by
  rw [Nat.one_shiftLeft, Nat.testBit_two_pow]; simp [eq_comm]

theorem lit_flip (a : Nat → Bool) (k : Nat) : lit a (k ^^^ 1) = !lit a k := by
  have h1 : (k ^^^ 1) / 2 = k / 2 := by
    have := Nat.shiftRight_xor_distrib (a := k) (b := 1) (i := 1)
    simpa [Nat.shiftRight_succ] using this
  have h2 : (k ^^^ 1) % 2 = (k + 1) % 2 := by
    have h : (k ^^^ 1) % 2 = (k % 2) ^^^ (1 % 2) := Nat.xor_mod_two_pow (a := k) (b := 1) (n := 1)
    rw [h]
    rcases Nat.mod_two_eq_zero_or_one k with h | h
    · rw [h, show (0 ^^^ 1 % 2 : Nat) = 1 from rfl]; omega
    · rw [h, show (1 ^^^ 1 % 2 : Nat) = 0 from rfl]; omega
  unfold lit
  rw [h1, h2]
  rcases Nat.mod_two_eq_zero_or_one k with h | h
  · have : (k + 1) % 2 = 1 := by omega
    simp [h, this]
  · have : (k + 1) % 2 = 0 := by omega
    simp [h, this]

theorem run_sound (a : Nat → Bool) (t : Tr) (i : Nat) (H : ∀ d, d < i → Holds a (t.get d)) :
    ∀ (h : Hs) (f : Nat), run t i h f = true → Out a f → False := by
  intro h
  induction h with
  | last d =>
    intro f hr ho
    unfold run at hr
    split at hr
    · next hd =>
      have ⟨j, hj, hl⟩ := H d (by simpa [Nat.blt_eq] using hd)
      have := ho j (sub_spec hr j hj)
      simp [hl] at this
    · contradiction
  | unit d k r ih =>
    intro f hr ho
    unfold run at hr
    split at hr
    · next hd =>
      split at hr
      · next hs =>
        rw [force_eq] at hr
        refine ih _ hr ?_
        have ⟨j, hj, hl⟩ := H d (by simpa [Nat.blt_eq] using hd)
        have hb := sub_spec hs j hj
        rw [Nat.testBit_or, Bool.or_eq_true] at hb
        have hk : lit a k = true := by
          rcases hb with hb | hb
          · have := ho j hb; simp [hl] at this
          · rw [← (bit_iff k j).1 hb]; exact hl
        intro j' h'
        rw [Nat.testBit_or, Bool.or_eq_true] at h'
        rcases h' with h' | h'
        · exact ho j' h'
        · rw [(bit_iff _ j').1 h', lit_flip, hk]; rfl
      · contradiction
    · contradiction

theorem step_sound (a : Nat → Bool) (t : Tr) (i : Nat) (H : ∀ d, d < i → Holds a (t.get d)) (h : Hs) (c : Nat)
    (hr : run t i h c = true) : Holds a c := by
  apply Classical.byContradiction
  intro hn
  refine run_sound a t i H h c hr ?_
  intro j hj
  cases hl : lit a j with
  | false => rfl
  | true => exact absurd ⟨j, hj, hl⟩ hn

/-- No values of the variables satisfy the first `i` clauses. -/
theorem go_sound (a : Nat → Bool) (t : Tr) (s : Steps) :
    ∀ i, go t s i = true → (∀ d, d < i → Holds a (t.get d)) → False := by
  induction s with
  | done => intro i h _; simp [go] at h
  | step h r ih =>
    intro i hg H
    cases r with
    | done =>
      unfold go at hg
      split at hg
      · next h0 =>
        exact run_sound a t i H h 0 hg (by intro j hj; simp at hj)
      · contradiction
    | step h' r' =>
      unfold go at hg
      split at hg
      · next hr =>
        refine ih (i + 1) hg ?_
        intro d hd
        rcases Nat.lt_succ_iff_lt_or_eq.1 hd with hd | hd
        · exact H d hd
        · rw [hd]; exact step_sound a t i H h _ hr
      · contradiction

/-! The same functions by the recursors themselves: `match` and structural recursion are definitions a kernel has to unfold first. -/

noncomputable def Tr.get' (t : Tr) : Nat → Nat :=
  Tr.rec (motive := fun _ => Nat → Nat) (fun c _ => c)
    (fun _ _ l r i => Nat.rec (motive := fun _ => Nat) (l (Nat.div i 2)) (fun _ _ => r (Nat.div i 2)) (Nat.mod i 2)) t

theorem get'_eq (t : Tr) : ∀ i, t.get' i = t.get i := by
  induction t with
  | leaf c => intro i; rfl
  | node l r hl hr =>
    intro i
    show Nat.rec (motive := fun _ => Nat) (l.get' (i / 2)) (fun _ _ => r.get' (i / 2)) (i % 2) = _
    unfold Tr.get
    rw [hl, hr]
    rcases h : i % 2 with _ | n <;> rfl

noncomputable def force' {α : Type} (x : Nat) (k : Nat → α) : α :=
  Nat.rec (motive := fun _ => α) (k 0) (fun n _ => k (Nat.succ n)) x

theorem force'_eq {α} (x : Nat) (k : Nat → α) : force' x k = k x := by cases x <;> rfl

noncomputable def run' (t : Tr) (i : Nat) (h : Hs) : Nat → Bool :=
  Hs.rec (motive := fun _ => Nat → Bool)
    (fun d f => Bool.rec (motive := fun _ => Bool) false (Nat.beq (Nat.lor (t.get' d) f) f) (Nat.ble (Nat.succ d) i))
    (fun d k _ r f => Bool.rec (motive := fun _ => Bool) false
      (force' (Nat.lor f (Nat.shiftLeft 1 k)) fun g => Bool.rec (motive := fun _ => Bool) false (force' (Nat.lor f (Nat.shiftLeft 1 (Nat.xor k 1))) r) (Nat.beq (Nat.lor (t.get' d) g) g))
      (Nat.ble (Nat.succ d) i)) h

theorem run'_eq (t : Tr) (i : Nat) (h : Hs) : ∀ f, run' t i h f = run t i h f := by
  induction h with
  | last d =>
    intro f
    show Bool.rec (motive := fun _ => Bool) false (Nat.beq (t.get' d ||| f) f) (Nat.blt d i) = _
    unfold run
    rw [get'_eq]
    cases Nat.blt d i <;> rfl
  | unit d k r ih =>
    intro f
    show Bool.rec (motive := fun _ => Bool) false (force' (f ||| (1 <<< k)) fun g => Bool.rec (motive := fun _ => Bool) false (force' (f ||| (1 <<< (k ^^^ 1))) (run' t i r)) (Nat.beq (t.get' d ||| g) g)) (Nat.blt d i) = _
    unfold run
    rw [get'_eq, force'_eq, force'_eq, ih, force_eq]
    unfold sub
    cases Nat.blt d i <;> simp <;> cases Nat.beq (t.get d ||| (f ||| 1 <<< k)) (f ||| 1 <<< k) <;> rfl

/-- Every step follows. -/
noncomputable def all' (t : Tr) (s : Steps) : Nat → Bool :=
  Steps.rec (motive := fun _ => Nat → Bool) (fun _ => true)
    (fun h _ r i => Bool.rec (motive := fun _ => Bool) false (force' (Nat.succ i) r) (force' (t.get' i) (run' t i h))) s

noncomputable def Steps.len (s : Steps) : Nat := Steps.rec (motive := fun _ => Nat) 0 (fun _ _ n => Nat.succ n) s

theorem all'_sound (a : Nat → Bool) (t : Tr) (s : Steps) :
    ∀ i, all' t s i = true → (∀ d, d < i → Holds a (t.get d)) → ∀ d, d < i + s.len → Holds a (t.get d) := by
  induction s with
  | done => intro i _ H d hd; exact H d hd
  | step h r ih =>
    intro i hg H d hd
    change Bool.rec (motive := fun _ => Bool) false (force' (Nat.succ i) (all' t r)) (force' (t.get' i) (run' t i h)) = true at hg
    rw [force'_eq, force'_eq, run'_eq, get'_eq] at hg
    cases hr : run t i h (t.get i) with
    | false => rw [hr] at hg; contradiction
    | true =>
      rw [hr] at hg
      refine ih (i + 1) hg ?_ d (by have : (Steps.step h r).len = r.len + 1 := rfl; omega)
      intro d hd
      rcases Nat.lt_succ_iff_lt_or_eq.1 hd with hd | hd
      · exact H d hd
      · rw [hd]; exact step_sound a t i H h _ hr

/-- `n` clauses, of which the first `i` are given and the last is empty: no values satisfy the given ones. -/
noncomputable def check (t : Tr) (s : Steps) (i e : Nat) : Bool :=
  Bool.rec (motive := fun _ => Bool) false (Bool.rec (motive := fun _ => Bool) false (all' t s i) (Nat.ble (Nat.succ e) (Nat.add i s.len))) (Nat.beq (t.get' e) 0)

theorem check_sound (a : Nat → Bool) (t : Tr) (s : Steps) (i e : Nat) (h : check t s i e = true)
    (H : ∀ d, d < i → Holds a (t.get d)) : False := by
  unfold check at h
  cases h0 : Nat.beq (t.get' e) 0 with
  | false => rw [h0] at h; contradiction
  | true =>
    cases h1 : Nat.ble (Nat.succ e) (Nat.add i s.len) with
    | false => rw [h0, h1] at h; contradiction
    | true =>
      rw [h0, h1] at h
      have ⟨j, hj, _⟩ := all'_sound a t s i h H e (Nat.le_of_ble_eq_true h1)
      rw [get'_eq] at h0
      rw [Nat.eq_of_beq_eq_true h0] at hj
      simp at hj

end Yo.Rup
