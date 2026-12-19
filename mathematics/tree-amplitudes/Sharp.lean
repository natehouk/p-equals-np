import Path
namespace Tree.Path
open Lean.Grind Std
variable {K V ι : Type} [CommRing K] [LE K] [LT K] [LawfulOrderLT K]
  [IsLinearOrder K] [OrderedRing K] (S : Space K V)

theorem gain (s d : K) (hs : 0 ≤ s) (hd : d^2 = 1-s+s^2) (h : 0 ≤ d) :
    1 ≤ s+d ∧ (s+d = 1 → s = 0) := by
  constructor
  · by_cases ge : 1 ≤ s+d
    · exact ge
    · have hp := OrderedRing.mul_pos (a := 1-s-d) (b := 1-s+d) (by grind) (by grind)
      have he : (1-s-d)*(1-s+d) = -s := by grind
      grind
  · intro he
    have hh : (1-s-d)*(1-s+d) = -s := by grind
    grind

def perpendicular (v : ι → V) (u : ι) : List ι → Prop
  | [] => True
  | c :: l => overlap S (v (last u l)) (v c) = 0 ∧ perpendicular v u l

theorem gains (v : ι → V) (D : ι → ι → K) (u : ι) (l : List ι)
    (hd : roots S v D u l) :
    1 ≤ factors u (sharp S v D) l ∧
    (factors u (sharp S v D) l = 1 → perpendicular S v u l) := by
  induction l with
  | nil => rw [factors,perpendicular]; grind
  | cons c l ih =>
    obtain ⟨eq,h,tail⟩ := hd
    obtain ⟨a,b⟩ := ih tail
    have g : 1 ≤ sharp S v D (last u l) c ∧
        (sharp S v D (last u l) c = 1 → overlap S (v (last u l)) (v c) = 0) :=
      gain _ _ (nn _) eq h
    obtain ⟨d,e⟩ := g
    have h₁ := OrderedRing.mul_le_mul_of_nonneg_right d
      (show 0 ≤ factors u (sharp S v D) l by grind)
    have h₂ := OrderedRing.mul_le_mul_of_nonneg_left a
      (show 0 ≤ sharp S v D (last u l) c by grind)
    rw [factors,perpendicular]
    grind

theorem floor_energy (v : ι → V) (D : ι → ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (hd : roots S v D u l) :
    1 ≤ E S (v (last u l)) (msg S v u l) := by
  have a := (gains S v D u l hd).1
  have b := induction_bound S v D u l hv hd
  have c := OrderedRing.mul_le_mul_of_nonneg_left a
      (show 0 ≤ factors u (sharp S v D) l by grind)
  grind

/-- If every turn is perpendicular, all observations agree with those
of the final unit vector. No extensionality of the ambient space is used. -/
theorem straight (v : ι → V) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (hp : perpendicular S v u l) (t : ι) :
    S.ip (v t) (msg S v u l) = S.ip (v t) (v (last u l)) := by
  induction l generalizing t with
  | nil => rfl
  | cons c l ih =>
    obtain ⟨h,tail⟩ := hp
    have zeroip : S.ip (v (last u l)) (v c) = zero :=
      norm_zero _ (by unfold overlap at h; grind)
    rw [msg, step,S.linear,ih tail,ih tail,show last u (c :: l) = c from rfl,
      show S.ip (v (last u l)) (v (last u l)) = one from hv _,
      S.herm (v c) (v (last u l)), zeroip]
    cases S.ip (v t) (v c)
    simp only [one,zero,add,mul,bar,Z.mk.injEq]
    grind

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem zero_scale (v : ι → V) (r : ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (h : diagonal (H S v r) u l = 0) :
    F (H S v r) u l (last u l) = zero := by
  rw [expansion,← weights S v r u l hv,h]
  simp only [scale,zero,Z.mk.injEq]
  grind

theorem equality (v : ι → V) (r : ι → K) (D : ι → ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (hd : roots S v D u l)
    (hpos : 0 < diagonal (H S v r) u l) :
    n (F (H S v r) u l (last u l)) = (diagonal (H S v r) u l)^2 ↔
      perpendicular S v u l := by
  constructor
  · intro he
    have bound := gram_path S v r D u l hv hd
    rw [he] at bound
    obtain ⟨a,b⟩ := gains S v D u l hd
    apply b
    let d := diagonal (H S v r) u l
    let f := factors u (sharp S v D) l
    change 0 < d at hpos
    change 1 ≤ f at a
    change (d*f)^2 ≤ d^2 at bound
    change f = 1
    by_cases h : f = 1
    · exact h
    · have hh := OrderedRing.mul_pos hpos (show 0 < f-1 by grind)
      have ht := OrderedRing.mul_pos (a := d*f-d) (b := d*f+d) (by grind) (by grind)
      have eq : (d*f-d)*(d*f+d) = (d*f)^2-d^2 := by grind
      grind
  · intro hp
    rw [expansion,← weights S v r u l hv,straight S v u l hv hp,
        show S.ip (v (last u l)) (v (last u l)) = one from hv _]
    simp only [scale,n,one]
    grind

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem real_observations (v : ι → V) (u : ι) (l : List ι)
    (hr : ∀ a b, (S.ip (v a) (v b)).i = 0) (t : ι) :
    (S.ip (v t) (msg S v u l)).i = 0 := by
  induction l generalizing t with
  | nil => exact hr _ _
  | cons c l ih =>
    rw [msg,step,S.linear]
    simp only [add,mul,bar,ih,hr]
    grind

/-- At a real turn, twice the product of successive leading coefficients
is the incoming energy plus four nonnegative terms. -/
theorem real_step (a c m : V) (ha : UnitV S a) (hc : UnitV S c)
    (hx : (S.ip a m).i = 0) (he : 1 ≤ E S a m) (hp : 0 < (S.ip a m).r) :
    0 < (S.ip c (step S a c m)).r := by
  let x := S.ip a m
  let y := S.ip c m
  let z := S.ip a c
  have id : 2*x.r*(S.ip c (step S a c m)).r =
      E S a m + n x + n y + n z * M S m + slack x y z (M S m) := by
    unfold x y z step
    rw [S.linear,show S.ip c c = one from hc,S.herm c a]
    simp only [E,slack,n,one,add,mul,bar,neg,hx]
    grind
  have hs : 0 ≤ slack x y z (M S m) := by
    have pr := projection S a c m ha hc
    unfold overlap at pr
    unfold slack x y z
    grind
  have hm : 0 ≤ M S m := by
    have h := proj S a m ha
    have h' := nn (S.ip a m)
    grind
  have h₁ := OrderedRing.mul_nonneg (nn z) hm
  have h₂ := nn y
  have h₀ := nn x
  have ht : 0 < 2*x.r*(S.ip c (step S a c m)).r := by rw [id]; grind
  have h₃ := OrderedRing.mul_pos_iff.mp ht
  change 0 < x.r at hp
  grind

theorem positive (v : ι → V) (D : ι → ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (hd : roots S v D u l)
    (hr : ∀ a b, (S.ip (v a) (v b)).i = 0) :
    0 < (S.ip (v (last u l)) (msg S v u l)).r := by
  induction l with
  | nil =>
    change 0 < (S.ip (v u) (v u)).r
    rw [show S.ip (v u) (v u) = one from hv u]
    exact OrderedRing.zero_lt_one
  | cons c l ih =>
    obtain ⟨_,_,tail⟩ := hd
    exact real_step S _ _ _ (hv (last u l)) (hv c) (real_observations S v u l hr _)
      (floor_energy S v D u l hv tail) (ih tail)

theorem real_bound (v : ι → V) (r : ι → K) (D : ι → ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (hd : roots S v D u l)
    (hr : ∀ a b, (S.ip (v a) (v b)).i = 0) (hpos : 0 < diagonal (H S v r) u l) :
    diagonal (H S v r) u l * factors u (sharp S v D) l ≤
      (F (H S v r) u l (last u l)).r := by
  have hp := positive S v D u l hv hd hr
  have him := real_observations S v u l hr (last u l)
  have bound := gram_path S v r D u l hv hd
  rw [expansion,← weights S v r u l hv] at bound ⊢
  let d := diagonal (H S v r) u l
  let f := factors u (sharp S v D) l
  let x := S.ip (v (last u l)) (msg S v u l)
  change 0 < d at hpos
  change 0 < x.r at hp
  change x.i = 0 at him
  change (d*f)^2 ≤ n (scale d x) at bound
  change d*f ≤ d*x.r
  simp only [n,scale,him] at bound
  have dx := OrderedRing.mul_pos hpos hp
  by_cases h : d*f ≤ d*x.r
  · exact h
  · have := OrderedRing.mul_pos (a := d*f-d*x.r) (b := d*f+d*x.r) (by grind) (by grind)
    have eq : (d*f-d*x.r)*(d*f+d*x.r) = (d*f)^2 - (d*x.r)^2 := by grind
    grind

#print axioms gains
#print axioms floor_energy
#print axioms straight
#print axioms zero_scale
#print axioms equality
#print axioms real_step
#print axioms real_bound
end Tree.Path
