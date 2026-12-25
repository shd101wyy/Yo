/-
Linear integer arithmetic over machine integers, with a wrap read as a remainder.
-/
namespace Yo.Lia

/-- A value of an obligation. -/
inductive Val where
  | bool (b : Bool)
  | bv (w : Nat) (x : BitVec w)

abbrev Val.b : Val → Bool
  | .bool b => b
  | .bv _ _ => false

abbrev Val.x (w : Nat) : Val → BitVec w
  | .bool _ => 0#w
  | .bv v x => match Nat.decEq v w with
    | .isTrue h => h ▸ x
    | .isFalse _ => 0#w

/-- One node of an obligation's term graph. A child is the index of a node. -/
inductive Nd where
  | unk
  | bvar
  | blit (b : Bool)
  | not (a : Nat)
  | and (a b : Nat)
  | or (a b : Nat)
  | beq (a b : Nat)
  | bite (c a b : Nat)
  | slt (w a b : Nat)
  | sle (w a b : Nat)
  | ult (w a b : Nat)
  | ule (w a b : Nat)
  | eq (w a b : Nat)
  | var (w : Nat)
  | lit (w n : Nat)
  | ite (w c a b : Nat)
  | add (w a b : Nat)
  | sub (w a b : Nat)
  | mul (w a b : Nat)
  | neg (w a : Nat)
  | not' (w a : Nat)
  | and' (w a b : Nat)
  | or' (w a b : Nat)
  | xor' (w a b : Nat)
  | udiv (w a b : Nat)
  | umod (w a b : Nat)
  | sdiv (w a b : Nat)
  | srem (w a b : Nat)
  | shl (w a b : Nat)
  | lshr (w a b : Nat)
  | ashr (w a b : Nat)
  | zext (w v a : Nat)
  | sext (w v a : Nat)
  | ext (w v lo a : Nat)

/-- What a node says of the value `V i`. -/
abbrev Nd.step (V : Nat → Val) (i : Nat) : Nd → Val
  | .unk => V i
  | .bvar => .bool (V i).b
  | .blit b => .bool b
  | .not a => .bool (Bool.not (V a).b)
  | .and a b => .bool (Bool.and (V a).b (V b).b)
  | .or a b => .bool (Bool.or (V a).b (V b).b)
  | .beq a b => .bool (decide ((V a).b = (V b).b))
  | .bite c a b => .bool (cond (V c).b (V a).b (V b).b)
  | .slt w a b => .bool (BitVec.slt ((V a).x w) ((V b).x w))
  | .sle w a b => .bool (BitVec.sle ((V a).x w) ((V b).x w))
  | .ult w a b => .bool (BitVec.ult ((V a).x w) ((V b).x w))
  | .ule w a b => .bool (BitVec.ule ((V a).x w) ((V b).x w))
  | .eq w a b => .bool (decide ((V a).x w = (V b).x w))
  | .var w => .bv w ((V i).x w)
  | .lit w n => .bv w (BitVec.ofNat w n)
  | .ite w c a b => .bv w (cond (V c).b ((V a).x w) ((V b).x w))
  | .add w a b => .bv w (BitVec.add ((V a).x w) ((V b).x w))
  | .sub w a b => .bv w (BitVec.sub ((V a).x w) ((V b).x w))
  | .mul w a b => .bv w (BitVec.mul ((V a).x w) ((V b).x w))
  | .neg w a => .bv w (BitVec.neg ((V a).x w))
  | .not' w a => .bv w (BitVec.not ((V a).x w))
  | .and' w a b => .bv w (BitVec.and ((V a).x w) ((V b).x w))
  | .or' w a b => .bv w (BitVec.or ((V a).x w) ((V b).x w))
  | .xor' w a b => .bv w (BitVec.xor ((V a).x w) ((V b).x w))
  | .udiv w a b => .bv w (BitVec.smtUDiv ((V a).x w) ((V b).x w))
  | .umod w a b => .bv w (BitVec.umod ((V a).x w) ((V b).x w))
  | .sdiv w a b => .bv w (BitVec.smtSDiv ((V a).x w) ((V b).x w))
  | .srem w a b => .bv w (BitVec.srem ((V a).x w) ((V b).x w))
  | .shl w a b => .bv w (BitVec.shiftLeft ((V a).x w) ((V b).x w).toNat)
  | .lshr w a b => .bv w (BitVec.ushiftRight ((V a).x w) ((V b).x w).toNat)
  | .ashr w a b => .bv w (BitVec.sshiftRight ((V a).x w) ((V b).x w).toNat)
  | .zext w v a => .bv w (BitVec.setWidth w ((V a).x v))
  | .sext w v a => .bv w (BitVec.signExtend w ((V a).x v))
  | .ext w v lo a => .bv w (BitVec.extractLsb' lo w ((V a).x v))

/-- A linear form: `c + k * atom + ...`. -/
inductive Lin where
  | c (k : Int)
  | t (k : Int) (atom : Nat) (rest : Lin)

def Lin.den (A : Nat → Int) : Lin → Int
  | .c k => k
  | .t k a r => k * A a + r.den A

def Lin.addc (k : Int) : Lin → Lin
  | .c n => .c (n + k)
  | .t m a r => .t m a (r.addc k)

/-- Adds `k * atom`, and drops the atom when its coefficient is 0. -/
def Lin.ins (k : Int) (a : Nat) : Lin → Lin
  | .c n => match k with
    | .ofNat 0 => .c n
    | k => .t k a (.c n)
  | .t m b r =>
    match Nat.beq a b with
    | true => match k + m with
      | .ofNat 0 => r
      | s => .t s a r
    | false => .t m b (r.ins k a)

/-- `acc + k * l`. -/
def Lin.addmul (k : Int) (acc : Lin) : Lin → Lin
  | .c n => acc.addc (k * n)
  | .t m a r => (Lin.addmul k acc r).ins (k * m) a

theorem Lin.den_addc (A) (k : Int) (l : Lin) : (l.addc k).den A = l.den A + k := by
  induction l with
  | c n => simp [addc, den]
  | t m a r ih => simp [addc, den, ih]; omega

theorem Lin.den_ins (A) (k : Int) (a : Nat) (l : Lin) : (l.ins k a).den A = k * A a + l.den A := by
  induction l with
  | c n => unfold ins; split <;> simp [den]
  | t m b r ih =>
    unfold ins
    split
    · next h =>
      have h := Nat.eq_of_beq_eq_true h
      subst h
      split
      · next h => 
        have : (k + m) * A a = 0 := by rw [h]; simp
        rw [Int.add_mul] at this
        simp only [den]; omega
      · simp only [den, Int.add_mul]; omega
    · simp only [den, ih]; omega

theorem Lin.den_addmul (A) (k : Int) (acc l : Lin) : (Lin.addmul k acc l).den A = acc.den A + k * l.den A := by
  induction l with
  | c n => simp [addmul, den, den_addc]
  | t m a r ih => simp only [addmul, den, den_ins, ih, Int.mul_add, Int.mul_assoc]; omega

def Nd.wd : Nd → Nat
  | .var w | .lit w _ | .ite w _ _ _ | .add w _ _ | .sub w _ _ | .mul w _ _ | .neg w _ | .not' w _ | .and' w _ _
  | .or' w _ _ | .xor' w _ _ | .udiv w _ _ | .umod w _ _ | .sdiv w _ _ | .srem w _ _ | .shl w _ _ | .lshr w _ _
  | .ashr w _ _ | .zext w _ _ | .sext w _ _ | .ext w _ _ _ => w
  | _ => 0

def when {α : Type} (b : Bool) (x : Option α) : Option α :=
  match b with
  | true => x
  | false => none

theorem when_eq {α : Type} {b : Bool} {x : Option α} {y : α} (h : when b x = some y) : b = true ∧ x = some y := by
  cases b <;> simp_all [when]

/-- The literal `n` of width `w`, read with its sign. -/
def sg (w n : Nat) : Int :=
  match Nat.ble (2 ^ w) (2 * (n % 2 ^ w)) with
  | true => Int.subNatNat (n % 2 ^ w) (2 ^ w)
  | false => Int.ofNat (n % 2 ^ w)

/- The atoms of a node `i`: its value without and with a sign, its sign bit, whether it is 0,
   and the two quotients. -/
def ku (i : Nat) : Nat := 8 * i
def ks (i : Nat) : Nat := 8 * i + 1
def km (i : Nat) : Nat := 8 * i + 2
def kz (i : Nat) : Nat := 8 * i + 3
def kp (i : Nat) : Nat := 8 * i + 4
def kq (i : Nat) : Nat := 8 * i + 5

def one (k : Int) (a : Nat) (c : Int) : Lin := .t k a (.c c)
def two (k : Int) (a : Nat) (m : Int) (b : Nat) (c : Int) : Lin := .t k a (.t m b (.c c))
def three (k : Int) (a : Nat) (m : Int) (b : Nat) (n : Int) (d : Nat) (c : Int) : Lin :=
  .t k a (.t m b (.t n d (.c c)))

section
variable (N : Nat → Nd)

def W (a w : Nat) : Bool := Nat.beq (N a).wd w

/-- `mu i = some (l, d)`: the unsigned value of node `i` is `l` up to a multiple of `d`. -/
def mu (i : Nat) : Option (Lin × Nat) :=
  match N i with
  | .add w a b => when (W N a w) (when (W N b w) (some (two 1 (ku a) 1 (ku b) 0, 2 ^ w)))
  | .sub w a b => when (W N a w) (when (W N b w) (some (two 1 (ku a) (-1) (ku b) 0, 2 ^ w)))
  | .neg w a => when (W N a w) (some (one (-1) (ku a) 0, 2 ^ w))
  | .mul w a b =>
    match N b with
    | .lit v n => when (W N a w) (when (Nat.beq v w) (some (one (sg w n) (ku a) 0, 2 ^ w)))
    | _ => match N a with
      | .lit v n => when (W N b w) (when (Nat.beq v w) (some (one (sg w n) (ku b) 0, 2 ^ w)))
      | _ => none
  | .shl w a b =>
    match N b with
    | .lit v n => when (W N a w) (when (Nat.beq v w) (some (one (Int.ofNat (2 ^ (n % 2 ^ w))) (ku a) 0, 2 ^ w)))
    | _ => none
  | .umod w a b =>
    match N b with
    | .lit v n => when (W N a w) (when (Nat.beq v w) (some (one 1 (ku a) 0, n % 2 ^ w)))
    | _ => none
  | .and' w a b =>
    match N b with
    | .lit v n => when (W N a w) (when (Nat.beq v w) (when (Nat.beq (2 ^ Nat.log2 (n % 2 ^ w + 1)) (n % 2 ^ w + 1))
        (some (one 1 (ku a) 0, n % 2 ^ w + 1))))
    | _ => none
  | .zext w v a => when (W N a v) (some (one 1 (ku a) 0, 2 ^ w))
  | .ext w v lo a => when (W N a v) (when (Nat.beq lo 0) (some (one 1 (ku a) 0, 2 ^ w)))
  | _ => none

/-- `ms` is `mu` for the signed value. -/
def ms (i : Nat) : Option (Lin × Nat) :=
  match N i with
  | .add w a b => when (W N a w) (when (W N b w) (some (two 1 (ks a) 1 (ks b) 0, 2 ^ w)))
  | .sub w a b => when (W N a w) (when (W N b w) (some (two 1 (ks a) (-1) (ks b) 0, 2 ^ w)))
  | .neg w a => when (W N a w) (some (one (-1) (ks a) 0, 2 ^ w))
  | .mul w a b =>
    match N b with
    | .lit v n => when (W N a w) (when (Nat.beq v w) (some (one (sg w n) (ks a) 0, 2 ^ w)))
    | _ => match N a with
      | .lit v n => when (W N b w) (when (Nat.beq v w) (some (one (sg w n) (ks b) 0, 2 ^ w)))
      | _ => none
  | .shl w a b =>
    match N b with
    | .lit v n => when (W N a w) (when (Nat.beq v w) (some (one (Int.ofNat (2 ^ (n % 2 ^ w))) (ks a) 0, 2 ^ w)))
    | _ => none
  | .srem w a b =>
    match N b with
    | .lit v n => when (W N a w) (when (Nat.beq v w) (when (Nat.blt (2 * (n % 2 ^ w)) (2 ^ w)) (some (one 1 (ks a) 0, n % 2 ^ w))))
    | _ => none
  | .ext w v lo a => when (W N a v) (when (Nat.beq lo 0) (when (Nat.ble w v) (some (one 1 (ks a) 0, 2 ^ w))))
  | _ => none

/-- Forms that are 0. -/
def zeros (i : Nat) : List Lin :=
  match N i with
  | .lit w n => [one 1 (ku i) (- Int.ofNat (n % 2 ^ w)), one 1 (ks i) (- sg w n)]
  | .zext w v a => match W N a v, Nat.ble v w with
    | true, true => [two 1 (ku i) (-1) (ku a) 0]
    | _, _ => []
  | .sext w v a => match W N a v, Nat.ble v w with
    | true, true => [two 1 (ks i) (-1) (ks a) 0]
    | _, _ => []
  | .not' w a => match W N a w, Nat.ble 1 w with
    | true, true => [two 1 (ku i) 1 (ku a) (1 - Int.ofNat (2 ^ w)), two 1 (ks i) 1 (ks a) 1]
    | _, _ => []
  | _ => []

/-- Forms that are not negative: the two sides of a division by `d`. -/
def quo (d : Nat) (x q : Nat) : List Lin :=
  match d with
  | 0 => []
  | d + 1 => [two 1 x (- Int.ofNat (d + 1)) q 0, two (-1) x (Int.ofNat (d + 1)) q (Int.ofNat d)]

/-- Forms of a node that are not negative. -/
def pos (i : Nat) : List Lin :=
  match N i with
  | .udiv w a b => match W N a w, W N b w with
    | true, true => match N b with
      | .lit _ n => quo (n % 2 ^ w) (ku a) (ku i)
      | _ => [three 1 (ku a) (-1) (ku i) (Int.ofNat (2 ^ w)) (kz b) 0]
    | _, _ => []
  | .lshr w a b => match W N a w, W N b w with
    | true, true => match N b with
      | .lit _ n => quo (2 ^ (n % 2 ^ w)) (ku a) (ku i)
      | _ => [two 1 (ku a) (-1) (ku i) 0]
    | _, _ => []
  | .ashr w a b => match W N a w, W N b w with
    | true, true => match N b with
      | .lit _ n => quo (2 ^ (n % 2 ^ w)) (ks a) (ks i)
      | _ => []
    | _, _ => []
  | .umod w a b => match W N a w, W N b w with
    | true, true => [two 1 (ku a) (-1) (ku i) 0,
        three 1 (ku b) (-1) (ku i) (Int.ofNat (2 ^ w)) (kz b) (-1)]
    | _, _ => []
  | .sdiv w a b => match N b with
    | .lit v n => match W N a w, Nat.beq v w, Nat.blt (2 * (n % 2 ^ w)) (2 ^ w), n % 2 ^ w with
      | true, true, true, d + 1 =>
        [three 1 (ks a) (- Int.ofNat (d + 1)) (ks i) (Int.ofNat d) (km a) 0,
         three (-1) (ks a) (Int.ofNat (d + 1)) (ks i) (- Int.ofNat d) (km a) (Int.ofNat d)]
      | _, _, _, _ => []
    | _ => []
  | .srem w a b => match N b with
    | .lit v n => match W N a w, Nat.beq v w, Nat.blt (2 * (n % 2 ^ w)) (2 ^ w), n % 2 ^ w with
      | true, true, true, d + 1 =>
        [two 1 (ks i) (Int.ofNat d) (km a) 0,
         two (-1) (ks i) (- Int.ofNat d) (km a) (Int.ofNat d)]
      | _, _, _, _ => []
    | _ => []
  | .and' w a b => match W N a w, W N b w with
    | true, true => [two 1 (ku a) (-1) (ku i) 0, two 1 (ku b) (-1) (ku i) 0]
    | _, _ => []
  | .or' w a b => match W N a w, W N b w with
    | true, true => [two 1 (ku i) (-1) (ku a) 0, two 1 (ku i) (-1) (ku b) 0, three 1 (ku a) 1 (ku b) (-1) (ku i) 0]
    | _, _ => []
  | _ => []

variable (V : Nat → Val)

def U (i : Nat) : Int := Int.ofNat ((V i).x (N i).wd).toNat
def S (i : Nat) : Int := ((V i).x (N i).wd).toInt

/-- The value of an atom that is no quotient. -/
def A0 (k : Nat) : Int :=
  let i := k / 8
  match k % 8 with
  | 0 => U N V i
  | 1 => S N V i
  | 2 => (U N V i - S N V i) / Int.ofNat (2 ^ (N i).wd)
  | 3 => if U N V i = 0 then 1 else 0
  | _ => 0

def A (k : Nat) : Int :=
  let i := k / 8
  match k % 8 with
  | 4 => match mu N i with
    | some (l, d) => (l.den (A0 N V) - U N V i) / Int.ofNat d
    | none => 0
  | 5 => match ms N i with
    | some (l, d) => (l.den (A0 N V) - S N V i) / Int.ofNat d
    | none => 0
  | _ => A0 N V k

@[simp] theorem A0_ku (i) : A0 N V (ku i) = U N V i := by
  simp [A0, ku]
@[simp] theorem A0_ks (i) : A0 N V (ks i) = S N V i := by
  have h1 : (8 * i + 1) / 8 = i := by omega
  have h2 : (8 * i + 1) % 8 = 1 := by omega
  simp [A0, ks, h1, h2]
@[simp] theorem A_ku (i) : A N V (ku i) = U N V i := by
  have h2 : (8 * i) % 8 = 0 := by omega
  rw [← A0_ku]; simp only [A, ku, h2]
@[simp] theorem A_ks (i) : A N V (ks i) = S N V i := by
  have h2 : (8 * i + 1) % 8 = 1 := by omega
  rw [← A0_ks]; simp only [A, ks, h2]
@[simp] theorem A_km (i) : A N V (km i) = (U N V i - S N V i) / Int.ofNat (2 ^ (N i).wd) := by
  have h1 : (8 * i + 2) / 8 = i := by omega
  have h2 : (8 * i + 2) % 8 = 2 := by omega
  simp only [A, A0, km, h2, h1]
@[simp] theorem A_kz (i) : A N V (kz i) = if U N V i = 0 then 1 else 0 := by
  have h1 : (8 * i + 3) / 8 = i := by omega
  have h2 : (8 * i + 3) % 8 = 3 := by omega
  simp only [A, A0, kz, h2, h1]
theorem A_kp (i) {l d} (h : mu N i = some (l, d)) :
    A N V (kp i) = (l.den (A0 N V) - U N V i) / Int.ofNat d := by
  have h1 : (8 * i + 4) / 8 = i := by omega
  have h2 : (8 * i + 4) % 8 = 4 := by omega
  simp only [A, kp, h2, h1, h]
theorem A_kq (i) {l d} (h : ms N i = some (l, d)) :
    A N V (kq i) = (l.den (A0 N V) - S N V i) / Int.ofNat d := by
  have h1 : (8 * i + 5) / 8 = i := by omega
  have h2 : (8 * i + 5) % 8 = 5 := by omega
  simp only [A, kq, h2, h1, h]

theorem x_bv (w : Nat) (y : BitVec w) : (Val.bv w y).x w = y := by
  unfold Val.x; dsimp only; split
  · rfl
  · next h _ => exact absurd rfl h

variable {N V}

theorem U_of {i w} (h : (N i).wd = w) : U N V i = Int.ofNat ((V i).x w).toNat := by subst h; rfl
theorem S_of {i w} (h : (N i).wd = w) : S N V i = ((V i).x w).toInt := by subst h; rfl
theorem W_eq {a w} (h : W N a w = true) : (N a).wd = w := Nat.eq_of_beq_eq_true h

theorem U_bv {i w y} (h : V i = .bv w y) (hw : (N i).wd = w) : U N V i = Int.ofNat y.toNat := by
  rw [U_of hw, h, x_bv]
theorem S_bv {i w y} (h : V i = .bv w y) (hw : (N i).wd = w) : S N V i = y.toInt := by
  rw [S_of hw, h, x_bv]

theorem U_S (i) : Int.ofNat (2 ^ (N i).wd) ∣ U N V i - S N V i := by
  unfold U S
  rw [BitVec.toInt_eq_toNat_bmod]
  exact Int.dvd_self_sub_bmod

theorem sg_dvd (w n : Nat) : Int.ofNat (2 ^ w) ∣ sg w n - Int.ofNat (n % 2 ^ w) := by
  unfold sg
  split
  · rw [Int.subNatNat_eq_coe]
    exact ⟨-1, by simp only [Int.ofNat_eq_natCast]; omega⟩
  · exact ⟨0, by omega⟩

theorem sg_eq (w n : Nat) : (BitVec.ofNat w n).toInt = sg w n := by
  rw [BitVec.toInt_eq_toNat_cond, BitVec.toNat_ofNat]
  unfold sg
  split
  · next h => 
    split
    · next g => have := Nat.le_of_ble_eq_true g; omega
    · rfl
  · next h => 
    split
    · rw [Int.subNatNat_eq_coe]
    · next g => 
      have : ¬ Nat.ble (2 ^ w) (2 * (n % 2 ^ w)) = true := by simp [g]
      rw [Nat.ble_eq] at this; omega


theorem mod_dvd (a m : Nat) : Int.ofNat m ∣ Int.ofNat a - Int.ofNat (a % m) := by
  refine ⟨Int.ofNat (a / m), ?_⟩
  have := Nat.div_add_mod a m
  simp only [Int.ofNat_eq_natCast]
  rw [← Int.natCast_mul]; omega

theorem dvd_of {m a b : Int} (h : m ∣ a) (e : a = b) : m ∣ b := e ▸ h

theorem dvd_trans' {m a b c : Int} (h : m ∣ a - b) (g : m ∣ b - c) : m ∣ a - c := by
  have := Int.dvd_add h g
  have e : a - b + (b - c) = a - c := by omega
  rwa [e] at this

/-- `mu` and `ms` say the truth, and in base atoms. -/
theorem mu_ok (H : ∀ i, V i = (N i).step V i) (i) {l : Lin} {d : Nat} (h : mu N i = some (l, d)) :
    Int.ofNat d ∣ l.den (A0 N V) - U N V i ∧ l.den (A N V) = l.den (A0 N V) := by
  have Hi := H i
  unfold mu at h
  split at h
  case h_1 w a b e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    obtain ⟨h2, h⟩ := when_eq h
    cases h
    simp only [two, Lin.den, A_ku, A0_ku, and_true]
    rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), U_of (W_eq h2)]
    generalize (V a).x w = x; generalize (V b).x w = y
    have := mod_dvd (x.toNat + y.toNat) (2 ^ w)
    rw [← BitVec.toNat_add] at this
    refine dvd_of (this) ?_
    simp only [Int.ofNat_eq_natCast]
    show _ = _ - ((x + y).toNat : Int)
    omega
  case h_2 w a b e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    obtain ⟨h2, h⟩ := when_eq h
    cases h
    simp only [two, Lin.den, A_ku, A0_ku, and_true]
    rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), U_of (W_eq h2)]
    generalize (V a).x w = x; generalize (V b).x w = y
    have t := mod_dvd (2 ^ w - y.toNat + x.toNat) (2 ^ w)
    rw [← BitVec.toNat_sub] at t
    have t := Int.dvd_sub t (Int.dvd_refl _)
    refine dvd_of (t) ?_
    have := y.isLt
    simp only [Int.ofNat_eq_natCast]
    show _ = _ - ((x - y).toNat : Int)
    omega
  case h_3 w a e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    cases h
    simp only [one, Lin.den, A_ku, A0_ku, and_true]
    rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1)]
    generalize (V a).x w = x
    have t := mod_dvd (2 ^ w - x.toNat) (2 ^ w)
    rw [← BitVec.toNat_neg] at t
    have t := Int.dvd_sub t (Int.dvd_refl _)
    refine dvd_of (t) ?_
    have := x.isLt
    simp only [Int.ofNat_eq_natCast]
    show _ = _ - ((-x).toNat : Int)
    omega
  case h_4 w a b e =>
    rw [e] at Hi
    have key : ∀ (x : BitVec w) (n : Nat), Int.ofNat (2 ^ w) ∣ sg w n * Int.ofNat x.toNat + 0 -
        Int.ofNat (x.mul (BitVec.ofNat w n)).toNat := by
      intro x n
      have t := mod_dvd (x.toNat * (n % 2 ^ w)) (2 ^ w)
      rw [← BitVec.toNat_ofNat, ← BitVec.toNat_mul] at t
      have g := Int.dvd_mul_of_dvd_left (c := Int.ofNat x.toNat) (sg_dvd w n)
      refine dvd_trans' ?_ t
      refine dvd_of (g) ?_
      simp only [BitVec.toNat_ofNat, Int.sub_mul, Int.ofNat_eq_natCast, Int.natCast_mul]
      rw [Int.mul_comm (x.toNat : Int)]; omega
    split at h
    case h_1 v n e2 =>
      obtain ⟨h1, h⟩ := when_eq h
      obtain ⟨h2, h⟩ := when_eq h
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      cases h
      simp only [one, Lin.den, A_ku, A0_ku, and_true]
      have hb := H b; rw [e2] at hb
      rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), hb, x_bv]
      exact key _ n
    case h_2 =>
      split at h
      case h_1 v n e2 =>
        obtain ⟨h1, h⟩ := when_eq h
        obtain ⟨h2, h⟩ := when_eq h
        have h2 := Nat.eq_of_beq_eq_true h2; subst h2
        cases h
        simp only [one, Lin.den, A_ku, A0_ku, and_true]
        have hb := H a; rw [e2] at hb
        rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), hb, x_bv]
        have := key ((V b).x v) n
        rwa [show BitVec.mul ((V b).x v) (BitVec.ofNat v n) = BitVec.mul (BitVec.ofNat v n) ((V b).x v) from
          BitVec.mul_comm _ _] at this
      · cases h
  case h_5 w a b e =>
    rw [e] at Hi
    split at h
    case h_1 v n e2 =>
      obtain ⟨h1, h⟩ := when_eq h
      obtain ⟨h2, h⟩ := when_eq h
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      cases h
      simp only [one, Lin.den, A_ku, A0_ku, and_true]
      have hb := H b; rw [e2] at hb
      rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), hb, x_bv, BitVec.toNat_ofNat]
      generalize (V a).x v = x
      have t := mod_dvd (x.toNat * 2 ^ (n % 2 ^ v)) (2 ^ v)
      rw [← Nat.shiftLeft_eq, ← BitVec.toNat_shiftLeft, Nat.shiftLeft_eq] at t
      refine dvd_of (t) ?_
      show _ = _ - Int.ofNat (x <<< (n % 2 ^ v)).toNat
      simp only [Int.ofNat_eq_natCast, Int.natCast_mul]
      rw [Int.mul_comm (x.toNat : Int)]; omega
    · cases h
  case h_6 w a b e =>
    rw [e] at Hi
    split at h
    case h_1 v n e2 =>
      obtain ⟨h1, h⟩ := when_eq h
      obtain ⟨h2, h⟩ := when_eq h
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      cases h
      simp only [one, Lin.den, A_ku, A0_ku, and_true]
      have hb := H b; rw [e2] at hb
      rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), hb, x_bv]
      generalize (V a).x v = x
      have t := mod_dvd x.toNat (n % 2 ^ v)
      refine dvd_of (t) ?_
      have : (x.umod (BitVec.ofNat v n)).toNat = x.toNat % (n % 2 ^ v) := by
        have := BitVec.toNat_umod (x := x) (y := BitVec.ofNat v n)
        rwa [BitVec.toNat_ofNat] at this
      rw [this]; omega
    · cases h
  case h_7 w a b e =>
    rw [e] at Hi
    split at h
    case h_1 v n e2 =>
      obtain ⟨h1, h⟩ := when_eq h
      obtain ⟨h2, h⟩ := when_eq h
      obtain ⟨h3, h⟩ := when_eq h
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      have h3 := Nat.eq_of_beq_eq_true h3
      cases h
      simp only [one, Lin.den, A_ku, A0_ku, and_true]
      have hb := H b; rw [e2] at hb
      rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), hb, x_bv]
      generalize (V a).x v = x
      have t := mod_dvd x.toNat (n % 2 ^ v + 1)
      refine dvd_of (t) ?_
      have : (x.and (BitVec.ofNat v n)).toNat = x.toNat % (n % 2 ^ v + 1) := by
        have := BitVec.toNat_and x (BitVec.ofNat v n)
        rw [BitVec.toNat_ofNat] at this
        refine this.trans ?_
        generalize hk : Nat.log2 (n % 2 ^ v + 1) = k at h3
        rw [← h3, ← Nat.and_two_pow_sub_one_eq_mod x.toNat]
        congr 1; omega
      rw [this]; omega
    · cases h
  case h_8 w v a e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    cases h
    simp only [one, Lin.den, A_ku, A0_ku, and_true]
    rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1), BitVec.toNat_setWidth]
    have t := mod_dvd ((V a).x v).toNat (2 ^ w)
    refine dvd_of (t) ?_
    omega
  case h_9 w v lo a e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    obtain ⟨h2, h⟩ := when_eq h
    have h2 := Nat.eq_of_beq_eq_true h2; subst h2
    cases h
    simp only [one, Lin.den, A_ku, A0_ku, and_true]
    rw [U_bv Hi (by rw [e]; rfl), U_of (W_eq h1)]
    have t := mod_dvd ((V a).x v).toNat (2 ^ w)
    refine dvd_of (t) ?_
    have : (BitVec.extractLsb' 0 w ((V a).x v)).toNat = ((V a).x v).toNat % 2 ^ w := by simp
    rw [this]; omega
  · cases h

theorem ms_ok (H : ∀ i, V i = (N i).step V i) (i) {l : Lin} {d : Nat} (h : ms N i = some (l, d)) :
    Int.ofNat d ∣ l.den (A0 N V) - S N V i ∧ l.den (A N V) = l.den (A0 N V) := by
  have Hi := H i
  unfold ms at h
  split at h
  case h_1 w a b e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    obtain ⟨h2, h⟩ := when_eq h
    cases h
    simp only [two, Lin.den, A_ks, A0_ks, and_true]
    rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1), S_of (W_eq h2)]
    generalize (V a).x w = x; generalize (V b).x w = y
    have := @Int.dvd_self_sub_bmod (x.toInt + y.toInt) (2 ^ w)
    rw [← BitVec.toInt_add] at this
    refine dvd_of (this) ?_
    show _ = _ - (x + y).toInt
    omega
  case h_2 w a b e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    obtain ⟨h2, h⟩ := when_eq h
    cases h
    simp only [two, Lin.den, A_ks, A0_ks, and_true]
    rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1), S_of (W_eq h2)]
    generalize (V a).x w = x; generalize (V b).x w = y
    have := @Int.dvd_self_sub_bmod (x.toInt - y.toInt) (2 ^ w)
    rw [← BitVec.toInt_sub] at this
    refine dvd_of (this) ?_
    show _ = _ - (x - y).toInt
    omega
  case h_3 w a e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    cases h
    simp only [one, Lin.den, A_ks, A0_ks, and_true]
    rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1)]
    generalize (V a).x w = x
    have := @Int.dvd_self_sub_bmod (- x.toInt) (2 ^ w)
    rw [← BitVec.toInt_neg] at this
    refine dvd_of (this) ?_
    show _ = _ - (-x).toInt
    omega
  case h_4 w a b e =>
    rw [e] at Hi
    have key : ∀ (x : BitVec w) (n : Nat), Int.ofNat (2 ^ w) ∣ sg w n * x.toInt + 0 -
        (x.mul (BitVec.ofNat w n)).toInt := by
      intro x n
      have t := @Int.dvd_self_sub_bmod (x.toInt * (BitVec.ofNat w n).toInt) (2 ^ w)
      rw [← BitVec.toInt_mul, sg_eq] at t
      refine dvd_of (t) ?_
      show _ = _ - (x * BitVec.ofNat w n).toInt
      rw [Int.mul_comm x.toInt]; omega
    split at h
    case h_1 v n e2 =>
      obtain ⟨h1, h⟩ := when_eq h
      obtain ⟨h2, h⟩ := when_eq h
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      cases h
      simp only [one, Lin.den, A_ks, A0_ks, and_true]
      have hb := H b; rw [e2] at hb
      rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1), hb, x_bv]
      exact key _ n
    case h_2 =>
      split at h
      case h_1 v n e2 =>
        obtain ⟨h1, h⟩ := when_eq h
        obtain ⟨h2, h⟩ := when_eq h
        have h2 := Nat.eq_of_beq_eq_true h2; subst h2
        cases h
        simp only [one, Lin.den, A_ks, A0_ks, and_true]
        have hb := H a; rw [e2] at hb
        rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1), hb, x_bv]
        have := key ((V b).x v) n
        rwa [show BitVec.mul ((V b).x v) (BitVec.ofNat v n) = BitVec.mul (BitVec.ofNat v n) ((V b).x v) from
          BitVec.mul_comm _ _] at this
      · cases h
  case h_5 w a b e =>
    rw [e] at Hi
    split at h
    case h_1 v n e2 =>
      obtain ⟨h1, h⟩ := when_eq h
      obtain ⟨h2, h⟩ := when_eq h
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      cases h
      simp only [one, Lin.den, A_ks, A0_ks, and_true]
      have hb := H b; rw [e2] at hb
      rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1), hb, x_bv, BitVec.toNat_ofNat]
      generalize (V a).x v = x
      generalize n % 2 ^ v = k
      have t := mod_dvd (x.toNat * 2 ^ k) (2 ^ v)
      rw [← Nat.shiftLeft_eq, ← BitVec.toNat_shiftLeft, Nat.shiftLeft_eq] at t
      have p : Int.ofNat (2 ^ v) ∣ x.toInt - Int.ofNat x.toNat := by
        rw [BitVec.toInt_eq_toNat_bmod]; exact Int.dvd_bmod_sub_self
      have p := Int.dvd_mul_of_dvd_left (c := Int.ofNat (2 ^ k)) p
      have q : Int.ofNat (2 ^ v) ∣ Int.ofNat (x <<< k).toNat - (x <<< k).toInt := by
        rw [BitVec.toInt_eq_toNat_bmod]; exact Int.dvd_self_sub_bmod
      show _ ∣ _ - (x <<< k).toInt
      refine dvd_trans' ?_ (dvd_trans' t q)
      refine dvd_of (p) ?_
      simp only [Int.ofNat_eq_natCast, Int.natCast_mul, Int.sub_mul]
      rw [Int.mul_comm x.toInt]; omega
    · cases h
  case h_6 w a b e =>
    rw [e] at Hi
    split at h
    case h_1 v n e2 =>
      obtain ⟨h1, h⟩ := when_eq h
      obtain ⟨h2, h⟩ := when_eq h
      obtain ⟨h3, h⟩ := when_eq h
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      cases h
      simp only [one, Lin.den, A_ks, A0_ks, and_true]
      have hb := H b; rw [e2] at hb
      rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1), hb, x_bv, BitVec.toInt_srem]
      have : (BitVec.ofNat v n).toInt = Int.ofNat (n % 2 ^ v) := by
        have := Nat.le_of_ble_eq_true h3
        rw [BitVec.toInt_eq_toNat_cond, BitVec.toNat_ofNat, ite_eq_left (by omega)]; rfl
      rw [this]
      generalize ((V a).x v).toInt = x; generalize Int.ofNat (n % 2 ^ v) = m
      refine ⟨x.tdiv m, ?_⟩
      have := Int.mul_tdiv_add_tmod x m
      omega
    · cases h
  case h_7 w v lo a e =>
    rw [e] at Hi
    obtain ⟨h1, h⟩ := when_eq h
    obtain ⟨h2, h⟩ := when_eq h
    obtain ⟨h3, h⟩ := when_eq h
    have h2 := Nat.eq_of_beq_eq_true h2
    have h3 := Nat.le_of_ble_eq_true h3
    cases h
    subst h2
    simp only [one, Lin.den, A_ks, A0_ks, and_true]
    rw [S_bv Hi (by rw [e]; rfl), S_of (W_eq h1)]
    generalize (V a).x v = x
    have p : Int.ofNat (2 ^ v) ∣ x.toInt - Int.ofNat x.toNat := by
      rw [BitVec.toInt_eq_toNat_bmod]; exact Int.dvd_bmod_sub_self
    have p : Int.ofNat (2 ^ w) ∣ x.toInt - Int.ofNat x.toNat :=
      Int.dvd_trans (Int.ofNat_dvd.mpr (Nat.pow_dvd_pow 2 h3)) p
    have t := mod_dvd x.toNat (2 ^ w)
    have : (BitVec.extractLsb' 0 w x).toNat = x.toNat % 2 ^ w := by simp
    rw [← this] at t
    have q : Int.ofNat (2 ^ w) ∣ Int.ofNat (BitVec.extractLsb' 0 w x).toNat - (BitVec.extractLsb' 0 w x).toInt := by
      rw [BitVec.toInt_eq_toNat_bmod (BitVec.extractLsb' 0 w x)]; exact Int.dvd_self_sub_bmod
    refine dvd_of (dvd_trans' p (dvd_trans' t q)) ?_
    omega
  · cases h

theorem quo_ok {d x q : Nat} {x' q' : Nat} (hx : A N V x = Int.ofNat x') (hq : A N V q = Int.ofNat q')
    (h : d ≠ 0 → q' = x' / d) : ∀ l ∈ quo d x q, 0 ≤ l.den (A N V) := by
  intro l hl
  unfold quo at hl
  split at hl
  · cases hl
  · next d =>
    have h : q' = x' / (d + 1) := h (by omega)
    subst h
    have h1 := Nat.div_add_mod x' (d + 1)
    have h2 : x' % (d + 1) < d + 1 := Nat.mod_lt _ (Nat.succ_pos d)
    have h3 : (((d + 1 : Nat) : Int) * ((x' / (d + 1) : Nat) : Int)) + ((x' % (d+1) : Nat) : Int) = (x' : Int) := by
      rw [← Int.natCast_mul]; omega
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
    rcases hl with hl | hl <;> subst hl <;>
      simp only [two, Lin.den, hx, hq, Int.ofNat_eq_natCast, Int.neg_mul] <;> omega

theorem quo_ok' {d x q : Nat} {x' q' : Int} (hx : A N V x = x') (hq : A N V q = q')
    (h : d ≠ 0 → q' = x' / Int.ofNat d) : ∀ l ∈ quo d x q, 0 ≤ l.den (A N V) := by
  intro l hl
  unfold quo at hl
  split at hl
  · cases hl
  · next d =>
    have h : q' = x' / Int.ofNat (d + 1) := h (by omega)
    subst h
    have h1 := Int.mul_ediv_add_emod x' (Int.ofNat (d + 1))
    have h2 := Int.emod_lt_of_pos x' (b := Int.ofNat (d + 1)) (by simp only [Int.ofNat_eq_natCast]; omega)
    have h3 := Int.emod_nonneg x' (b := Int.ofNat (d + 1)) (by simp only [Int.ofNat_eq_natCast]; omega)
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
    rcases hl with hl | hl <;> subst hl <;>
      simp only [two, Lin.den, hx, hq, Int.neg_mul] <;> simp only [Int.ofNat_eq_natCast] at * <;> omega

/-- The sign bit, and the ranges. -/
def base (i k : Nat) : Lin :=
  let w := (N i).wd
  match k with
  | 0 => one 1 (ku i) 0
  | 1 => one (-1) (ku i) (Int.ofNat (2 ^ w) - 1)
  | 2 => one 1 (ks i) (Int.ofNat (2 ^ (w - 1)))
  | 3 => one (-1) (ks i) (Int.ofNat (2 ^ (w - 1)) - 1)
  | 4 => one 1 (km i) 0
  | 5 => one (-1) (km i) 1
  | 6 => one 1 (kz i) 0
  | 7 => one (-1) (kz i) 1
  | 8 => two 1 (ku i) 1 (kz i) (-1)
  | 9 => two (-1) (ku i) (- Int.ofNat (2 ^ w)) (kz i) (Int.ofNat (2 ^ w))
  | _ => .c 0

theorem M_eq (i) : (U N V i - S N V i) / Int.ofNat (2 ^ (N i).wd) = if S N V i < 0 then 1 else 0 := by
  have h : S N V i = U N V i ∨ S N V i = U N V i - Int.ofNat (2 ^ (N i).wd) := by
    unfold U S; rw [BitVec.toInt_eq_toNat_cond]; split
    · left; rfl
    · right; rfl
  have h0 : (0 : Int) ≤ U N V i := Int.natCast_nonneg _
  have h1 : U N V i < Int.ofNat (2 ^ (N i).wd) := Int.ofNat_lt.mpr (BitVec.isLt _)
  rcases h with h | h
  · rw [h, Int.sub_self, Int.zero_ediv, ite_eq_right (by omega)]
  · rw [ite_eq_left (by omega), h]
    have : U N V i - (U N V i - Int.ofNat (2 ^ (N i).wd)) = Int.ofNat (2 ^ (N i).wd) := by omega
    rw [this]; exact Int.ediv_self (by omega)

theorem base_ok (i k) : 0 ≤ (base (N := N) i k).den (A N V) := by
  have h0 : (0 : Int) ≤ U N V i := Int.natCast_nonneg _
  have h1 : U N V i < Int.ofNat (2 ^ (N i).wd) := Int.ofNat_lt.mpr (BitVec.isLt _)
  have h2 : S N V i < Int.ofNat (2 ^ ((N i).wd - 1)) := by
    have := @BitVec.toInt_lt _ ((V i).x (N i).wd); unfold S; simpa using this
  have h3 : - Int.ofNat (2 ^ ((N i).wd - 1)) ≤ S N V i := by
    have := BitVec.le_toInt ((V i).x (N i).wd); unfold S; simpa using this
  unfold base
  split <;> simp only [one, two, Lin.den, A_ku, A_ks, A_km, A_kz, M_eq] <;> (try split) <;> omega

theorem zeros_ok (H : ∀ i, V i = (N i).step V i) (i) : ∀ l ∈ zeros N i, l.den (A N V) = 0 := by
  have Hi := H i
  intro l hl
  unfold zeros at hl
  split at hl
  case h_1 w n e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
    rcases hl with hl | hl <;> subst hl
    · simp only [one, Lin.den, A_ku, U_bv Hi hw, BitVec.toNat_ofNat]; omega
    · simp only [one, Lin.den, A_ks, S_bv Hi hw, sg_eq]; omega
  case h_2 w v a e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl; subst hl
      simp only [two, Lin.den, A_ku, U_bv Hi hw, U_of (W_eq h1), BitVec.toNat_setWidth]
      rw [Nat.mod_eq_of_lt]; · omega
      exact Nat.lt_of_lt_of_le (BitVec.isLt _) (Nat.pow_le_pow_right (by omega) (Nat.le_of_ble_eq_true h2))
    · cases hl
  case h_3 w v a e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl; subst hl
      simp only [two, Lin.den, A_ks, S_bv Hi hw, S_of (W_eq h1),
        BitVec.toInt_signExtend_of_le (Nat.le_of_ble_eq_true h2)]
      omega
    · cases hl
  case h_4 w a e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h0 =>
      have h0 := Nat.le_of_ble_eq_true h0
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
      have hn : ((V a).x w).not.toNat = 2 ^ w - 1 - ((V a).x w).toNat := BitVec.toNat_not
      have hl' := ((V a).x w).isLt
      rcases hl with hl | hl <;> subst hl
      · simp only [two, Lin.den, A_ku, U_bv Hi hw, U_of (W_eq h1), hn, Int.ofNat_eq_natCast]; omega
      · simp only [two, Lin.den, A_ks, S_bv Hi hw, S_of (W_eq h1)]
        rw [BitVec.toInt_eq_toNat_cond, BitVec.toInt_eq_toNat_cond, hn]
        have : w ≠ 0 → 2 ^ w = 2 * 2 ^ (w - 1) := by
          intro h; rw [← Nat.pow_succ']; congr 1; omega
        have := this (by omega); split <;> split <;> omega
    · cases hl
  · cases hl

theorem sdu {w} (x y : BitVec w) (h : y.toNat ≠ 0) : (x.smtUDiv y).toNat = x.toNat / y.toNat := by
  rw [BitVec.smtUDiv_eq, ite_eq_right (by intro e; rw [e] at h; exact h rfl), BitVec.toNat_udiv]

theorem sds {w} (x y : BitVec w) (h : y ≠ 0#w) : x.smtSDiv y = x.sdiv y := by
  have h' : -y ≠ 0#w := by intro e; exact h (BitVec.neg_eq_zero_iff.mp e)
  rw [BitVec.smtSDiv_eq, BitVec.sdiv_eq]
  split <;> simp only [BitVec.smtUDiv_eq, ite_eq_right h, ite_eq_right h', BitVec.udiv_eq]

theorem pos_ok (H : ∀ i, V i = (N i).step V i) (i) : ∀ l ∈ pos N i, 0 ≤ l.den (A N V) := by
  have Hi := H i
  intro l hl
  unfold pos at hl
  split at hl
  case h_1 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      have hd := sdu ((V a).x w) ((V b).x w)
      split at hl
      · next v n e2 =>
        have h2 : v = w := by { have := W_eq h2; rw [e2] at this; exact this }
        subst h2
        have hb := H b; rw [e2] at hb
        refine quo_ok (x' := ((V a).x v).toNat) (q' := (((V a).x v).smtUDiv ((V b).x v)).toNat) ?_ ?_ ?_ l hl
        · rw [A_ku, U_of (W_eq h1)]
        · rw [A_ku, U_bv Hi hw]
        · intro h
          rw [hb, x_bv, BitVec.toNat_ofNat] at hd
          rw [hb, x_bv]; exact hd h
      · simp only [List.mem_cons, List.not_mem_nil, or_false] at hl; subst hl
        have := Nat.div_le_self ((V a).x w).toNat ((V b).x w).toNat
        have t3 := (((V a).x w).smtUDiv ((V b).x w)).isLt
        simp only [three, Lin.den, A_ku, A_kz, U_bv Hi hw, U_of (W_eq h1), U_of (W_eq h2), Int.ofNat_eq_natCast]
        split
        · omega
        · rw [hd (by omega)]; omega
    · cases hl
  case h_2 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      have hd (k : Nat) : (((V a).x w).ushiftRight k).toNat = ((V a).x w).toNat / 2 ^ k := by
        rw [← Nat.shiftRight_eq_div_pow]; exact BitVec.toNat_ushiftRight _ _
      split at hl
      · next v n e2 =>
        have h2 : v = w := by { have := W_eq h2; rw [e2] at this; exact this }
        subst h2
        have hb := H b; rw [e2] at hb
        refine quo_ok (x' := ((V a).x v).toNat) (q' := ((V a).x v).toNat / 2 ^ (n % 2 ^ v)) ?_ ?_ (fun _ => rfl) l hl
        · rw [A_ku, U_of (W_eq h1)]
        · rw [A_ku, U_bv Hi hw, hd, hb, x_bv, BitVec.toNat_ofNat]
      · simp only [List.mem_cons, List.not_mem_nil, or_false] at hl; subst hl
        have := Nat.div_le_self ((V a).x w).toNat (2 ^ ((V b).x w).toNat)
        simp only [two, Lin.den, A_ku, U_bv Hi hw, U_of (W_eq h1), hd, Int.ofNat_eq_natCast]; omega
    · cases hl
  case h_3 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      split at hl
      · next v n e2 =>
        have h2 : v = w := by { have := W_eq h2; rw [e2] at this; exact this }
        subst h2
        have hb := H b; rw [e2] at hb
        refine quo_ok' (x' := ((V a).x v).toInt) (q' := ((V a).x v).toInt / Int.ofNat (2 ^ (n % 2 ^ v))) ?_ ?_ (fun _ => rfl) l hl
        · rw [A_ks, S_of (W_eq h1)]
        · rw [A_ks, S_bv Hi hw, hb, x_bv, BitVec.toNat_ofNat, BitVec.toInt_sshiftRight, Int.shiftRight_eq_div_pow]; rfl
      · cases hl
    · cases hl
  case h_4 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      have hd : (((V a).x w).umod ((V b).x w)).toNat = ((V a).x w).toNat % ((V b).x w).toNat := BitVec.toNat_umod
      have t1 := Nat.mod_le ((V a).x w).toNat ((V b).x w).toNat
      have t2 := @Nat.mod_lt ((V a).x w).toNat ((V b).x w).toNat
      have t3 := ((V a).x w).isLt
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
      rcases hl with hl | hl <;> subst hl <;>
        simp only [two, three, Lin.den, A_ku, A_kz, U_bv Hi hw, U_of (W_eq h1), U_of (W_eq h2), hd, Int.ofNat_eq_natCast]
      · omega
      · split <;> omega
    · cases hl
  case h_5 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    case h_2 => cases hl
    next v n e2 =>
    split at hl
    · next d h1 h2 h3 h4 =>
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      have h3 := Nat.le_of_ble_eq_true h3
      have hb := H b; rw [e2] at hb
      have hn : (BitVec.ofNat v n).toInt = Int.ofNat (d + 1) := by
        rw [BitVec.toInt_eq_toNat_cond, BitVec.toNat_ofNat, ite_eq_left (by omega), h4]; rfl
      have hs : S N V i = (S N V a).tdiv (Int.ofNat (d + 1)) := by
        have h0 : BitVec.ofNat v n ≠ 0#v := by
          intro h; have := congrArg BitVec.toNat h; rw [BitVec.toNat_ofNat, h4] at this; simp at this
        rw [S_bv Hi hw, S_of (W_eq h1), hb, x_bv, sds _ _ h0, BitVec.toInt_sdiv_of_ne_or_ne, hn]
        right; intro h
        have := congrArg BitVec.toNat h
        rw [BitVec.toNat_ofNat, h4, BitVec.neg_one_eq_allOnes, BitVec.toNat_allOnes] at this
        omega
      have t1 := Int.mul_tdiv_add_tmod (S N V a) (Int.ofNat (d + 1))
      have t2 := Int.tmod_lt_of_pos (S N V a) (b := Int.ofNat (d + 1)) (by simp only [Int.ofNat_eq_natCast]; omega)
      have t3 := Int.lt_tmod_of_pos (S N V a) (b := Int.ofNat (d + 1)) (by simp only [Int.ofNat_eq_natCast]; omega)
      have t4 : 0 ≤ S N V a → 0 ≤ (S N V a).tmod (Int.ofNat (d + 1)) := fun h => Int.tmod_nonneg _ h
      have t5 : S N V a < 0 → (S N V a).tmod (Int.ofNat (d + 1)) ≤ 0 := by
        intro h
        have := Int.tmod_nonneg (Int.ofNat (d + 1)) (a := - S N V a) (by omega)
        rw [Int.neg_tmod] at this; omega
      rw [← hs] at t1
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
      rcases hl with hl | hl <;> subst hl <;>
        simp only [three, Lin.den, A_ks, A_km, M_eq, Int.neg_mul] <;>
        simp only [Int.ofNat_eq_natCast] at * <;> split <;> omega
    · cases hl
  case h_6 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    case h_2 => cases hl
    next v n e2 =>
    split at hl
    · next d h1 h2 h3 h4 =>
      have h2 := Nat.eq_of_beq_eq_true h2; subst h2
      have h3 := Nat.le_of_ble_eq_true h3
      have hb := H b; rw [e2] at hb
      have hn : (BitVec.ofNat v n).toInt = Int.ofNat (d + 1) := by
        rw [BitVec.toInt_eq_toNat_cond, BitVec.toNat_ofNat, ite_eq_left (by omega), h4]; rfl
      have hs : S N V i = (S N V a).tmod (Int.ofNat (d + 1)) := by
        rw [S_bv Hi hw, S_of (W_eq h1), hb, x_bv, BitVec.toInt_srem, hn]
      have t2 := Int.tmod_lt_of_pos (S N V a) (b := Int.ofNat (d + 1)) (by simp only [Int.ofNat_eq_natCast]; omega)
      have t3 := Int.lt_tmod_of_pos (S N V a) (b := Int.ofNat (d + 1)) (by simp only [Int.ofNat_eq_natCast]; omega)
      have t4 : 0 ≤ S N V a → 0 ≤ (S N V a).tmod (Int.ofNat (d + 1)) := fun h => Int.tmod_nonneg _ h
      have t5 : S N V a < 0 → (S N V a).tmod (Int.ofNat (d + 1)) ≤ 0 := by
        intro h
        have := Int.tmod_nonneg (Int.ofNat (d + 1)) (a := - S N V a) (by omega)
        rw [Int.neg_tmod] at this; omega
      rw [← hs] at t2 t3 t4 t5
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
      rcases hl with hl | hl <;> subst hl <;>
        simp only [two, Lin.den, A_ks, A_km, M_eq, Int.neg_mul] <;>
        simp only [Int.ofNat_eq_natCast] at * <;> split <;> omega
    · cases hl
  case h_7 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      have hd : (((V a).x w).and ((V b).x w)).toNat = ((V a).x w).toNat &&& ((V b).x w).toNat := BitVec.toNat_and _ _
      have t1 := @Nat.and_le_left ((V a).x w).toNat ((V b).x w).toNat
      have t2 := @Nat.and_le_right ((V a).x w).toNat ((V b).x w).toNat
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
      rcases hl with hl | hl <;> subst hl <;>
        simp only [two, Lin.den, A_ku, U_bv Hi hw, U_of (W_eq h1), U_of (W_eq h2), hd, Int.ofNat_eq_natCast] <;> omega
    · cases hl
  case h_8 w a b e =>
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split at hl
    · next h1 h2 =>
      have hd : (((V a).x w).or ((V b).x w)).toNat = ((V a).x w).toNat ||| ((V b).x w).toNat := BitVec.toNat_or _ _
      have t1 := @Nat.left_le_or ((V a).x w).toNat ((V b).x w).toNat
      have t2 := @Nat.right_le_or ((V a).x w).toNat ((V b).x w).toNat
      have t3 := @Nat.or_le_add ((V a).x w).toNat ((V b).x w).toNat
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hl
      rcases hl with hl | hl | hl <;> subst hl <;>
        simp only [two, three, Lin.den, A_ku, U_bv Hi hw, U_of (W_eq h1), U_of (W_eq h2), hd, Int.ofNat_eq_natCast] <;> omega
    · cases hl
  · cases hl
end

/- The certificate. -/

def look : List (Nat × Bool) → Nat → Option Bool
  | [], _ => none
  | (j, b) :: r, i =>
    match Nat.beq j i with
    | true => some b
    | false => look r i

def get {α : Type} : List α → Nat → Option α
  | [], _ => none
  | x :: r, i =>
    match i with
    | 0 => some x
    | i + 1 => get r i

theorem get_mem {α : Type} {l : List α} {i x} (h : get l i = some x) : x ∈ l := by
  induction l generalizing i with
  | nil => cases h
  | cons y r ih =>
    cases i with
    | zero => cases h; simp
    | succ i => exact List.mem_cons_of_mem _ (ih h)

section
variable (N : Nat → Nd) (σ : List (Nat × Bool))

/-- What the decided nodes `σ` say of node `i`, looking `f` nodes deep. -/
def ev : Nat → Nat → Option Bool
  | 0, _ => none
  | f + 1, i =>
    match look σ i with
    | some b => some b
    | none =>
      match N i with
      | .blit b => some b
      | .not a => match ev f a with
        | some b => some (Bool.not b)
        | none => none
      | .and a b => match ev f a with
        | some false => some false
        | some true => ev f b
        | none => match ev f b with
          | some false => some false
          | _ => none
      | .or a b => match ev f a with
        | some true => some true
        | some false => ev f b
        | none => match ev f b with
          | some true => some true
          | _ => none
      | .beq a b => match ev f a, ev f b with
        | some true, some b => some b
        | some false, some b => some (Bool.not b)
        | _, _ => none
      | .bite c a b => match ev f c with
        | some true => ev f a
        | some false => ev f b
        | none => none
      | _ => none

/-- One summand of a refutation: a factor and the fact it multiplies. -/
inductive Fact where
  | base (c i k : Nat)
  | pos (c i k : Nat)
  | hyp (c k : Nat)
  | cmp (c i : Nat)
  | sign (c : Int) (i : Nat)
  | modu (c : Int) (i : Nat)
  | mods (c : Int) (i : Nat)
  | zero (c : Int) (i k : Nat)
  | eq (c : Int) (i : Nat) (s : Bool)
  | ite (c : Int) (i : Nat) (s : Bool)

/-- The atom of the value of `i`, read with or without its sign. -/
def key (s : Bool) (i : Nat) : Nat :=
  match s with
  | true => ks i
  | false => ku i

/-- A comparison that was decided, as a form that is not negative. -/
def cmpf (i : Nat) : Lin :=
  match look σ i with
  | none => .c 0
  | some r => match N i with
    | .slt w a b => match W N a w, W N b w, r with
      | true, true, true => two 1 (ks b) (-1) (ks a) (-1)
      | true, true, false => two 1 (ks a) (-1) (ks b) 0
      | _, _, _ => .c 0
    | .sle w a b => match W N a w, W N b w, r with
      | true, true, true => two 1 (ks b) (-1) (ks a) 0
      | true, true, false => two 1 (ks a) (-1) (ks b) (-1)
      | _, _, _ => .c 0
    | .ult w a b => match W N a w, W N b w, r with
      | true, true, true => two 1 (ku b) (-1) (ku a) (-1)
      | true, true, false => two 1 (ku a) (-1) (ku b) 0
      | _, _, _ => .c 0
    | .ule w a b => match W N a w, W N b w, r with
      | true, true, true => two 1 (ku b) (-1) (ku a) 0
      | true, true, false => two 1 (ku a) (-1) (ku b) (-1)
      | _, _, _ => .c 0
    | _ => .c 0

def eqf (i : Nat) (s : Bool) : Lin :=
  match look σ i with
  | some true => match N i with
    | .eq w a b => match W N a w, W N b w with
      | true, true => two 1 (key s a) (-1) (key s b) 0
      | _, _ => .c 0
    | _ => .c 0
  | _ => .c 0

def itef (f : Nat) (i : Nat) (s : Bool) : Lin :=
  match N i with
  | .ite w c a b => match ev N σ f c with
    | some true => match W N a w with
      | true => two 1 (key s i) (-1) (key s a) 0
      | false => .c 0
    | some false => match W N b w with
      | true => two 1 (key s i) (-1) (key s b) 0
      | false => .c 0
    | none => .c 0
  | _ => .c 0

def orc : Option Lin → Lin
  | some l => l
  | none => .c 0

def modf (o : Option (Lin × Nat)) (v q : Nat) : Lin :=
  match o with
  | some (l, d) => (l.ins (-1) v).ins (- Int.ofNat d) q
  | none => .c 0

def Fact.add (Γ : List Lin) (f : Nat) (acc : Lin) : Fact → Lin
  | .base c i k => Lin.addmul (Int.ofNat c) acc (_root_.Yo.Lia.base (N := N) i k)
  | .pos c i k => Lin.addmul (Int.ofNat c) acc (orc (get (_root_.Yo.Lia.pos N i) k))
  | .hyp c k => Lin.addmul (Int.ofNat c) acc (orc (get Γ k))
  | .cmp c i => Lin.addmul (Int.ofNat c) acc (cmpf N σ i)
  | .sign c i => Lin.addmul c acc (three 1 (ku i) (-1) (ks i) (- Int.ofNat (2 ^ (N i).wd)) (km i) 0)
  | .modu c i => Lin.addmul c acc (modf (mu N i) (ku i) (kp i))
  | .mods c i => Lin.addmul c acc (modf (ms N i) (ks i) (kq i))
  | .zero c i k => Lin.addmul c acc (orc (get (zeros N i) k))
  | .eq c i s => Lin.addmul c acc (eqf N σ i s)
  | .ite c i s => Lin.addmul c acc (itef N σ f i s)

def total (Γ : List Lin) (f : Nat) : List Fact → Lin → Lin
  | [], acc => acc
  | x :: r, acc => total Γ f r (Fact.add N σ Γ f acc x)

end

inductive Cert where
  /-- The goal evaluates to `true`. -/
  | goal
  /-- The premise `k` evaluates to `false`. -/
  | prem (k : Nat)
  /-- Node `i` is `true`, or it is `false`. -/
  | split (i : Nat) (t f : Cert)
  /-- Two values that differ: one is greater, or it is less. -/
  | ne (i : Nat) (s : Bool) (gt lt : Cert)
  /-- `0 ≤ l`, or `0 ≤ -l - 1`. -/
  | cut (l : Lin) (t f : Cert)
  /-- The sum of these facts is a negative number. -/
  | sum (fs : List Fact)

section
variable (N : Nat → Nd) (f : Nat) (hs : List Nat) (g : Nat)

def check : Cert → List (Nat × Bool) → List Lin → Bool
  | .goal, σ, _ => match ev N σ f g with
    | some true => true
    | _ => false
  | .prem k, σ, _ => match get hs k with
    | some h => match ev N σ f h with
      | some false => true
      | _ => false
    | none => false
  | .split i a b, σ, Γ => match check a ((i, true) :: σ) Γ with
    | true => check b ((i, false) :: σ) Γ
    | false => false
  | .ne i s a b, σ, Γ => match look σ i, N i with
    | some false, .eq w x y => match W N x w, W N y w with
      | true, true => match check a σ (two 1 (key s x) (-1) (key s y) (-1) :: Γ) with
        | true => check b σ (two 1 (key s y) (-1) (key s x) (-1) :: Γ)
        | false => false
      | _, _ => false
    | _, _ => false
  | .cut l a b, σ, Γ => match check a σ (l :: Γ) with
    | true => check b σ (Lin.addmul (-1) (.c (-1)) l :: Γ)
    | false => false
  | .sum fs, σ, Γ => match total N σ Γ f fs (.c 0) with
    | .c (.negSucc _) => true
    | _ => false

end

section
variable {N : Nat → Nd} {V : Nat → Val} {σ : List (Nat × Bool)} {Γ : List Lin}

theorem ev_ok (H : ∀ i, V i = (N i).step V i) (hσ : ∀ i b, look σ i = some b → (V i).b = b) :
    ∀ f i b, ev N σ f i = some b → (V i).b = b := by
  intro f
  induction f with
  | zero => intro i b h; cases h
  | succ f ih =>
    intro i b h
    unfold ev at h
    split at h
    · next e => cases h; exact hσ _ _ e
    · rw [H i]
      split at h <;> rename_i e <;> (try rw [e]) <;> simp only [Nd.step]
      · cases h; rfl
      · split at h
        · next e2 => cases h; rw [ih _ _ e2]
        · cases h
      · split at h
        · next e2 => cases h; rw [ih _ _ e2]; rfl
        · next e2 => rw [ih _ _ e2, ih _ _ h]; rfl
        · split at h
          · next e2 => cases h; rw [ih _ _ e2]; exact Bool.and_false _
          · cases h
      · split at h
        · next e2 => cases h; rw [ih _ _ e2]; rfl
        · next e2 => rw [ih _ _ e2, ih _ _ h]; rfl
        · split at h
          · next e2 => cases h; rw [ih _ _ e2]; exact Bool.or_true _
          · cases h
      · split at h
        · next e2 e3 => cases h; rw [ih _ _ e2, ih _ _ e3]; cases b <;> rfl
        · next c e2 e3 => cases h; rw [ih _ _ e2, ih _ _ e3]; cases c <;> rfl
        · cases h
      · split at h
        · next e2 => rw [ih _ _ e2, ih _ _ h]; rfl
        · next e2 => rw [ih _ _ e2, ih _ _ h]; rfl
        · cases h
      · cases h

theorem key_of {i w} (s : Bool) (h : W N i w = true) :
    A N V (key s i) = match s with | true => ((V i).x w).toInt | false => Int.ofNat ((V i).x w).toNat := by
  cases s
  · exact (A_ku N V i).trans (U_of (W_eq h))
  · exact (A_ks N V i).trans (S_of (W_eq h))

theorem cmpf_ok (H : ∀ i, V i = (N i).step V i) (hσ : ∀ i b, look σ i = some b → (V i).b = b) (i) :
    0 ≤ (cmpf N σ i).den (A N V) := by
  unfold cmpf
  split
  · exact Int.le_refl _
  · next r e =>
    have hr := hσ _ _ e
    rw [H i] at hr
    split
    case h_5 => exact Int.le_refl _
    all_goals
      rename_i e2
      rw [e2] at hr
      simp only [Nd.step] at hr
      split
      case h_3 => exact Int.le_refl _
      all_goals
        rename_i h1 h2
        simp only [two, Lin.den, A_ku, A_ks, U_of (W_eq h1), U_of (W_eq h2), S_of (W_eq h1), S_of (W_eq h2),
          Int.ofNat_eq_natCast]
        simp only [BitVec.slt, BitVec.sle, BitVec.ult, BitVec.ule, decide_eq_true_eq, decide_eq_false_iff_not] at hr
        omega

theorem eqf_ok (H : ∀ i, V i = (N i).step V i) (hσ : ∀ i b, look σ i = some b → (V i).b = b) (i s) :
    (eqf N σ i s).den (A N V) = 0 := by
  unfold eqf
  split
  · next e =>
    have hr := hσ _ _ e
    rw [H i] at hr
    split
    · next e2 =>
      rw [e2] at hr
      simp only [Nd.step, decide_eq_true_eq] at hr
      split
      · next h1 h2 =>
        simp only [two, Lin.den, key_of s h1, key_of s h2, hr]
        cases s <;> simp only <;> omega
      · rfl
    · rfl
  · rfl

theorem key_bv {i w y} (s : Bool) (h : V i = .bv w y) (hw : (N i).wd = w) :
    A N V (key s i) = match s with | true => y.toInt | false => Int.ofNat y.toNat := by
  cases s
  · exact (A_ku N V i).trans (U_bv h hw)
  · exact (A_ks N V i).trans (S_bv h hw)

theorem itef_ok (H : ∀ i, V i = (N i).step V i) (hσ : ∀ i b, look σ i = some b → (V i).b = b) (f i s) :
    (itef N σ f i s).den (A N V) = 0 := by
  unfold itef
  split
  · next w c a b e =>
    have Hi := H i
    rw [e] at Hi
    have hw : (N i).wd = w := by rw [e]; rfl
    split
    · next e2 =>
      split
      · next h1 =>
        simp only [Nd.step, ev_ok H hσ _ _ _ e2, cond] at Hi
        simp only [two, Lin.den, key_of s h1, key_bv s Hi hw]
        cases s <;> simp only <;> omega
      · rfl
    · next e2 =>
      split
      · next h1 =>
        simp only [Nd.step, ev_ok H hσ _ _ _ e2, cond] at Hi
        simp only [two, Lin.den, key_of s h1, key_bv s Hi hw]
        cases s <;> simp only <;> omega
      · rfl
    · rfl
  · rfl

theorem orc_ok {P : Int → Prop} (h0 : P 0) {l : List Lin} {k : Nat} (h : ∀ x ∈ l, P (x.den (A N V))) :
    P ((orc (get l k)).den (A N V)) := by
  cases e : get l k with
  | none => exact h0
  | some x => exact h x (get_mem e)

theorem add_ok (H : ∀ i, V i = (N i).step V i) (hσ : ∀ i b, look σ i = some b → (V i).b = b)
    (hΓ : ∀ l ∈ Γ, 0 ≤ l.den (A N V)) (f acc x) :
    acc.den (A N V) ≤ (Fact.add N σ Γ f acc x).den (A N V) := by
  have nn : ∀ (c : Nat) (l : Lin), 0 ≤ l.den (A N V) → acc.den (A N V) ≤ (Lin.addmul (Int.ofNat c) acc l).den (A N V) := by
    intro c l h
    have := Int.mul_nonneg (Int.natCast_nonneg c) h
    rw [Lin.den_addmul]; simp only [Int.ofNat_eq_natCast]; omega
  have zz : ∀ (c : Int) (l : Lin), l.den (A N V) = 0 → acc.den (A N V) ≤ (Lin.addmul c acc l).den (A N V) := by
    intro c l h
    rw [Lin.den_addmul, h]; omega
  cases x with
  | base c i k => exact nn _ _ (base_ok i k)
  | pos c i k => exact nn _ _ (orc_ok (P := fun z => 0 ≤ z) (Int.le_refl _) (pos_ok H i))
  | hyp c k => exact nn _ _ (orc_ok (P := fun z => 0 ≤ z) (Int.le_refl _) hΓ)
  | cmp c i => exact nn _ _ (cmpf_ok H hσ i)
  | sign c i =>
    refine zz _ _ ?_
    have := Int.mul_ediv_cancel' (U_S (N := N) (V := V) i)
    simp only [three, Lin.den, A_ku, A_ks, A_km, Int.neg_mul]; omega
  | modu c i =>
    refine zz _ _ ?_
    unfold modf
    split
    · next l d e =>
      obtain ⟨h1, h2⟩ := mu_ok H i e
      have := Int.mul_ediv_cancel' h1
      simp only [Lin.den_ins, A_ku, A_kp N V i e, h2, Int.neg_mul]; omega
    · rfl
  | mods c i =>
    refine zz _ _ ?_
    unfold modf
    split
    · next l d e =>
      obtain ⟨h1, h2⟩ := ms_ok H i e
      have := Int.mul_ediv_cancel' h1
      simp only [Lin.den_ins, A_ks, A_kq N V i e, h2, Int.neg_mul]; omega
    · rfl
  | zero c i k => exact zz _ _ (orc_ok (P := fun z => z = 0) rfl (zeros_ok H i))
  | eq c i s => exact zz _ _ (eqf_ok H hσ i s)
  | ite c i s => exact zz _ _ (itef_ok H hσ f i s)

theorem total_ok (H : ∀ i, V i = (N i).step V i) (hσ : ∀ i b, look σ i = some b → (V i).b = b)
    (hΓ : ∀ l ∈ Γ, 0 ≤ l.den (A N V)) (f) : ∀ fs acc,
    acc.den (A N V) ≤ (total N σ Γ f fs acc).den (A N V)
  | [], _ => Int.le_refl _
  | x :: r, acc => Int.le_trans (add_ok H hσ hΓ f acc x) (total_ok H hσ hΓ f r _)

theorem look_cons {i : Nat} {b : Bool} (h : (V i).b = b) (hσ : ∀ i b, look σ i = some b → (V i).b = b) :
    ∀ j c, look ((i, b) :: σ) j = some c → (V j).b = c := by
  intro j c e
  unfold look at e
  split at e
  · next h2 => cases e; rw [← Nat.eq_of_beq_eq_true h2]; exact h
  · exact hσ _ _ e

theorem check_ok (H : ∀ i, V i = (N i).step V i) {f hs g} (hh : ∀ h ∈ hs, (V h).b = true) (c : Cert) :
    ∀ σ Γ, (∀ i b, look σ i = some b → (V i).b = b) → (∀ l ∈ Γ, 0 ≤ l.den (A N V)) →
    check N f hs g c σ Γ = true → (V g).b = true := by
  have cons {l : Lin} {Γ : List Lin} (h : 0 ≤ l.den (A N V)) (hΓ : ∀ l ∈ Γ, 0 ≤ l.den (A N V)) :
      ∀ x ∈ l :: Γ, 0 ≤ x.den (A N V) := by
    intro x hx; rcases List.mem_cons.mp hx with hx | hx
    · rw [hx]; exact h
    · exact hΓ x hx
  induction c with
  | goal =>
    intro σ Γ hσ hΓ h
    unfold check at h; split at h
    · next e => exact ev_ok H hσ _ _ _ e
    · cases h
  | prem k =>
    intro σ Γ hσ hΓ h
    unfold check at h; split at h
    · next e =>
      split at h
      · next e2 => have := ev_ok H hσ _ _ _ e2; rw [hh _ (get_mem e)] at this; cases this
      · cases h
    · cases h
  | split i a b iha ihb =>
    intro σ Γ hσ hΓ h
    unfold check at h; split at h
    · next e =>
      cases hv : (V i).b
      · exact ihb _ _ (look_cons hv hσ) hΓ h
      · exact iha _ _ (look_cons hv hσ) hΓ e
    · cases h
  | ne i s a b iha ihb =>
    intro σ Γ hσ hΓ h
    unfold check at h; split at h
    · next w x y e1 e2 =>
      split at h
      · next h1 h2 =>
        split at h
        · next e =>
          have hr := hσ _ _ e1
          rw [H i, e2] at hr
          simp only [Nd.step, decide_eq_false_iff_not] at hr
          have hk : A N V (key s x) ≠ A N V (key s y) := by
            rw [key_of s h1, key_of s h2]
            cases s
            · exact fun h => hr (BitVec.eq_of_toNat_eq (Int.ofNat.inj h))
            · exact fun h => hr (BitVec.eq_of_toInt_eq h)
          rcases Int.lt_or_gt_of_ne hk with hk | hk
          · exact ihb _ _ hσ (cons (by simp only [two, Lin.den]; omega) hΓ) h
          · exact iha _ _ hσ (cons (by simp only [two, Lin.den]; omega) hΓ) e
        · cases h
      · cases h
    · cases h
  | cut l a b iha ihb =>
    intro σ Γ hσ hΓ h
    unfold check at h; split at h
    · next e =>
      rcases (by omega : l.den (A N V) < 0 ∨ 0 ≤ l.den (A N V)) with hl | hl
      · exact ihb _ _ hσ (cons (by rw [Lin.den_addmul]; simp only [Lin.den]; omega) hΓ) h
      · exact iha _ _ hσ (cons hl hΓ) e
    · cases h
  | sum fs =>
    intro σ Γ hσ hΓ h
    unfold check at h; split at h
    · next k e =>
      have := total_ok H hσ hΓ f fs (.c 0)
      rw [e] at this
      simp only [Lin.den] at this
      omega
    · cases h

end

/-- Node `i` of the table, or `unk` past its `n` nodes. -/
def node (T : Lean.RArray Nd) (n i : Nat) : Nd :=
  match Nat.blt i n with
  | true => T.get i
  | false => .unk

/-- Each of the first `n` values is what its node says. -/
def Defs (T : Lean.RArray Nd) (V : Lean.RArray Val) : Nat → Prop
  | 0 => True
  | i + 1 => And (V.get i = (T.get i).step V.get i) (Defs T V i)

def Prems (V : Lean.RArray Val) : List Nat → Prop
  | [] => True
  | i :: r => And ((V.get i).b = true) (Prems V r)

theorem defs_at {T V} : ∀ {n}, Defs T V n → ∀ i, i < n → V.get i = (T.get i).step V.get i := by
  intro n
  induction n with
  | zero => intro _ i h; cases h
  | succ n ih =>
    intro h i e
    rcases Nat.lt_or_ge i n with g | g
    · exact ih h.2 i g
    · have : i = n := by omega
      subst this; exact h.1

theorem defs_ok {T V n} (h : Defs T V n) (i) : V.get i = (node T n i).step V.get i := by
  unfold node
  split
  · next e => exact defs_at h i (Nat.le_of_ble_eq_true e)
  · rfl

theorem prems_ok {V} : ∀ {hs}, Prems V hs → ∀ h ∈ hs, (V.get h).b = true
  | [], _, _, m => by cases m
  | _ :: _, p, h, m => by
    rcases List.mem_cons.mp m with m | m
    · rw [m]; exact p.1
    · exact prems_ok p.2 h m

theorem dcons (T : Lean.RArray Nd) (V : Lean.RArray Val) (i : Nat) (h : V.get i = (T.get i).step V.get i)
    (r : Defs T V i) : Defs T V (Nat.succ i) := ⟨h, r⟩

theorem dnil (T : Lean.RArray Nd) (V : Lean.RArray Val) : Defs T V 0 := trivial

theorem pcons (V : Lean.RArray Val) (i : Nat) (r : List Nat) (h : (V.get i).b = true) (p : Prems V r) :
    Prems V (i :: r) := ⟨h, p⟩

theorem pnil (V : Lean.RArray Val) : Prems V [] := trivial

/-- The goal `g` holds when the premises `hs` do. -/
theorem prove (n : Nat) (T : Lean.RArray Nd) (V : Lean.RArray Val) (hs : List Nat) (g : Nat) (c : Cert)
    (d : Defs T V n) (p : Prems V hs) (k : check (node T n) n hs g c [] [] = true) : (V.get g).b = true :=
  check_ok (defs_ok d) (prems_ok p) c [] [] (fun _ _ h => by cases h) (fun _ h => by cases h) k
end Yo.Lia
