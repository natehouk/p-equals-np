/- Arbitrary-dimensional normalized path contraction.
Complex scalars are pairs over a linearly ordered commutative ring.
No square root operation is imported. A nonnegative root is specified
at each adjacent pair where the sharp factor is used. -/
set_option maxHeartbeats 0
namespace Tree.Path
open Lean.Grind Std
structure Z (K : Type) where
  r : K
  i : K

variable {K V : Type} [CommRing K]
def one : Z K := ⟨1,0⟩
def zero : Z K := ⟨0,0⟩
def add (x y : Z K) : Z K := ⟨x.r+y.r,x.i+y.i⟩
def bar (x : Z K) : Z K := ⟨x.r,-x.i⟩
def neg (x : Z K) : Z K := ⟨-x.r,-x.i⟩
def mul (x y : Z K) : Z K := ⟨x.r*y.r-x.i*y.i,x.r*y.i+x.i*y.r⟩
def scale (a : K) (x : Z K) : Z K := ⟨a*x.r,a*x.i⟩
def n (x : Z K) : K := x.r^2 + x.i^2

variable [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

theorem nn (x : Z K) : 0 ≤ n x := by
  have := OrderedRing.sq_nonneg (a := x.r)
  have := OrderedRing.sq_nonneg (a := x.i)
  unfold n
  grind

/-- Only basic inner product properties are used. The order of the
arguments is conjugate-linear first, linear second. -/
structure Space (K V : Type) [CommRing K] [LE K] where
  ip : V → V → Z K
  lin : Z K → V → Z K → V → V
  herm : ∀ a b, ip a b = bar (ip b a)
  linear : ∀ a b c x y, ip a (lin x b y c) = add (mul x (ip a b)) (mul y (ip a c))
  cs : ∀ a b, n (ip a b) ≤ (ip a a).r * (ip b b).r

variable (S : Space K V)
def M (m : V) := (S.ip m m).r
def UnitV (a : V) := S.ip a a = one
def E (a m : V) := 2*n (S.ip a m) - M S m
def step (a c m : V) := S.lin (bar (S.ip a m)) c (bar (S.ip c m)) a
def overlap (a c : V) := n (S.ip a c)

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem proj (a m : V) (ha : UnitV S a) : n (S.ip a m) ≤ M S m := by
  have h := S.cs a m
  unfold UnitV at ha
  rw [ha] at h
  simp only [one] at h
  unfold M
  grind

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem residual (a m : V) (ha : UnitV S a) :
    M S (S.lin one m (neg (S.ip a m)) a) = M S m - n (S.ip a m) := by
  unfold UnitV at ha
  unfold M
  rw [S.linear, S.herm _ m, S.herm _ a, S.linear, S.linear,ha,S.herm m a]
  simp only [one,add,bar,mul,neg,n]
  grind

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem projection (a c m : V) (ha : UnitV S a) (hc : UnitV S c) :
    n (add (S.ip c m) (neg (mul (bar (S.ip a c)) (S.ip a m)))) ≤
    (1-overlap S a c)*(M S m - n (S.ip a m)) := by
  let b := S.lin one c (neg (S.ip a c)) a
  let r := S.lin one m (neg (S.ip a m)) a
  have cs : n (S.ip b r) ≤ M S b * M S r := S.cs b r
  have hb : S.ip b r = add (S.ip c m) (neg (mul (bar (S.ip a c)) (S.ip a m))) := by
    unfold b r
    unfold UnitV at ha
    rw [S.linear, S.herm _ m, S.herm _ a, S.linear, S.linear,ha,S.herm m a,S.herm m c]
    simp only [one,add,bar,mul,neg,Z.mk.injEq]
    grind
  rw [hb] at cs
  unfold b r at cs
  rw [residual S a c ha,residual S a m ha] at cs
  unfold UnitV at hc
  unfold M at *
  rw [hc] at cs
  exact cs

def out (x y z : Z K) := n (add x (mul z y)) - (1-n z)*n y

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem update (a c m : V) (ha : UnitV S a) (hc : UnitV S c) :
    E S c (step S a c m) = out (S.ip a m) (S.ip c m) (S.ip a c) := by
  unfold UnitV at ha hc
  unfold E M step
  rw [S.linear, S.linear (S.lin _ _ _ _), S.herm (S.lin _ _ _ _) c,
      S.herm (S.lin _ _ _ _) a,S.linear,S.linear,ha,hc,S.herm c a]
  simp only [out,n,one,add,mul,bar]
  grind

def slack (x y z : Z K) (m : K) :=
  (1-n z)*(m-n x) - n (add y (neg (mul (bar z) x)))
def gap (x y z : Z K) (m D : K) :=
  out x y z - (n z + D)^2*(2*n x-m)

omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem squares (x y z : Z K) (m D : K) (hd : D^2 = 1-n z+(n z)^2) :
    (1+D)*(1-n z)*gap x y z m D =
    (1+D)*(n z+D)^2*slack x y z m +
    2*n z*n (add (scale (1+D) y) (neg (scale (n z+D) (mul (bar z) x)))) := by
  simp only [gap,slack,out,n,add,scale,mul,bar,neg] at *
  grind

theorem norm_zero (x : Z K) (h : n x ≤ 0) : x = zero := by
  have hr := OrderedRing.sq_nonneg (a := x.r)
  have hi := OrderedRing.sq_nonneg (a := x.i)
  unfold n at h
  have r : x.r = 0 := by
    by_cases hr' : x.r = 0
    · exact hr'
    · have := OrderedRing.sq_pos hr'
      grind
  have i : x.i = 0 := by
    by_cases hi' : x.i = 0
    · exact hi'
    · have := OrderedRing.sq_pos hi'
      grind
  cases x
  simp_all [zero]

theorem local_bound (x y z : Z K) (m D : K)
    (hu : n z ≤ 1) (hm : n x ≤ m) (hp : 0 ≤ slack x y z m)
    (hd : D^2 = 1-n z+(n z)^2) (hd0 : 0 ≤ D) :
    (n z+D)^2*(2*n x-m) ≤ out x y z := by
  by_cases hz : n z = 1
  · have hh : add y (neg (mul (bar z) x)) = zero := by
      apply norm_zero
      unfold slack at hp
      rw [hz] at hp
      grind
    have d : D = 1 := by
      rw [hz] at hd
      by_cases h : D = 1
      · exact h
      · by_cases lt : D < 1
        · have := OrderedRing.mul_pos (a := 1-D) (b := 1+D) (by grind) (by grind)
          have he : (1-D)*(1+D) = 0 := by grind
          grind
        · have := OrderedRing.mul_pos (a := D-1) (b := D+1) (by grind) (by grind)
          have he : (D-1)*(D+1) = 0 := by grind
          grind
    have hy : y = mul (bar z) x := by
      cases y
      simp only [add,neg,mul,bar,Z.mk.injEq,zero] at hh ⊢
      grind
    have hx : mul z y = x := by
      rw [hy]
      cases x
      simp only [mul,bar,Z.mk.injEq,n] at hz ⊢
      grind
    unfold out
    rw [d,hz,hx]
    simp only [add,n] at *
    grind
  · have hd1 : 0 < 1+D := by grind
    have hpos := OrderedRing.mul_pos hd1 (show 0 < 1-n z by grind)
    have h₁ := OrderedRing.mul_nonneg
      (OrderedRing.mul_nonneg (show 0 ≤ 1+D by grind)
        (OrderedRing.sq_nonneg (a := n z+D))) hp
    have h₂ := OrderedRing.mul_nonneg
      (OrderedRing.mul_nonneg (show (0:K) ≤ 2 by grind) (nn z))
      (nn (add (scale (1+D) y) (neg (scale (n z+D) (mul (bar z) x)))))
    have h : 0 ≤ (1+D)*(1-n z)*gap x y z m D := by
      rw [squares x y z m D hd]
      grind
    have := OrderedRing.mul_nonneg_iff.mp h
    unfold gap at *
    grind

theorem energy (a c m : V) (D : K) (ha : UnitV S a) (hc : UnitV S c)
    (hd : D^2 = 1-overlap S a c+(overlap S a c)^2) (hd0 : 0 ≤ D) :
    (overlap S a c+D)^2*E S a m ≤ E S c (step S a c m) := by
  rw [update S a c m ha hc]
  apply local_bound _ _ _ _ _ _ (proj S a m ha) _ hd hd0
  · have h := proj S a c ha
    unfold M at h
    rw [show S.ip c c = one from hc] at h
    exact h
  · have h := projection S a c m ha hc
    unfold overlap at h
    unfold slack
    grind

variable {ι : Type}
def last (u : ι) : List ι → ι
  | [] => u
  | c :: _ => c
def msg (v : ι → V) (u : ι) : List ι → V
  | [] => v u
  | c :: l => step S (v (last u l)) (v c) (msg v u l)
def factors (u : ι) (g : ι → ι → K) : List ι → K
  | [] => 1
  | c :: l => g (last u l) c * factors u g l
def sharp (v : ι → V) (D : ι → ι → K) (a c : ι) :=
  overlap S (v a) (v c) + D a c
def roots (v : ι → V) (D : ι → ι → K) (u : ι) : List ι → Prop
  | [] => True
  | c :: l =>
    let a := last u l
    let s := overlap S (v a) (v c)
    (D a c)^2 = 1-s+s^2 ∧ 0 ≤ D a c ∧ roots v D u l

theorem induction_bound (v : ι → V) (D : ι → ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (hd : roots S v D u l) :
    (factors u (sharp S v D) l)^2 ≤ E S (v (last u l)) (msg S v u l) := by
  induction l with
  | nil =>
    have h := hv u
    unfold UnitV at h
    simp only [factors,E,M,last,msg,h,n,one]
    grind
  | cons c l ih =>
    obtain ⟨eq,h,tail⟩ := hd
    have h₁ := energy S _ _ (msg S v u l) _ (hv (last u l)) (hv c) eq h
    have h₂ := OrderedRing.mul_le_mul_of_nonneg_left (ih tail)
      (OrderedRing.sq_nonneg (a := sharp S v D (last u l) c))
    rw [factors,show ∀ x y : K, (x*y)^2 = x^2*y^2 from by intros; grind]
    have tr : ∀ x y z : K, x ≤ y → y ≤ z → x ≤ z := by intros; grind
    exact tr _ _ _ h₂ h₁

/- Paths are stored with newest edge first. A bit at the junction of
c and a selects the identity or the swap in the current column color.
The next junction acts on the row color, so the shorter list of pairs
is transposed. A terminal test t replaces only the free row slot. -/
def choices : Nat → List (List Bool)
  | 0 => [[]]
  | j+1 => (choices j).map (false :: ·) ++ (choices j).map (true :: ·)

def indices (u : ι) : List ι → List Bool → ι → List (ι × ι)
  | [], _, t => [(t,u)]
  | c :: l, b, t =>
    let a := last u l
    let swap := b.headD false
    (t, if swap then a else c) ::
      (indices u l b.tail (if swap then c else a)).map Prod.swap

def product (H : ι → ι → Z K) : List (ι × ι) → Z K
  | [] => one
  | (a,b) :: l => mul (H a b) (product H l)
def total (f : α → Z K) (xs : List α) := xs.foldr (fun x z => add (f x) z) zero
def F (H : ι → ι → Z K) (u : ι) (l : List ι) (t : ι) :=
  total (fun b => product H (indices u l b t)) (choices l.length)

theorem choices_exact (j : Nat) :
    (choices j).Nodup ∧ ∀ b, b ∈ choices j ↔ b.length = j := by
  induction j with
  | zero => simp [choices]
  | succ j ih =>
    constructor
    · rw [choices,List.nodup_append]
      have h (x : Bool) : ((choices j).map (x :: ·)).Nodup := by
        apply List.pairwise_map.mpr
        exact List.Pairwise.imp (fun ne eq => ne (List.cons.inj eq).2) ih.1
      refine ⟨h false,h true,?_⟩
      simp
    · intro b
      cases b with
      | nil => simp [choices]
      | cons x xs => cases x <;> simp [choices,ih.2]

section
omit [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]

theorem transpose (H : ι → ι → Z K) (h : ∀ i j, H i j = bar (H j i))
    (l : List (ι × ι)) : product H (l.map Prod.swap) = bar (product H l) := by
  induction l with
  | nil => simp only [List.map_nil,product,one,bar,Z.mk.injEq]; grind
  | cons p l ih =>
    obtain ⟨a,b⟩ := p
    simp only [List.map_cons,Prod.swap,product,ih]
    rw [h b a]
    simp only [mul,bar,Z.mk.injEq]
    grind

theorem append (xs ys : List α) (f : α → Z K) :
    total f (xs ++ ys) = add (total f xs) (total f ys) := by
  induction xs with
  | nil =>
    change total f ys = add zero (total f ys)
    cases total f ys
    simp only [add,zero,Z.mk.injEq]
    grind
  | cons x xs ih =>
    change add (f x) (total f (xs ++ ys)) = add (add (f x) (total f xs)) (total f ys)
    rw [ih]
    simp only [add,Z.mk.injEq]
    grind

theorem linear_total (xs : List α) (g : α → β) (f : β → Z K) (v : α → Z K)
    (z : Z K) (h : ∀ a, f (g a) = mul z (bar (v a))) :
    total f (xs.map g) = mul z (bar (total v xs)) := by
  induction xs with
  | nil =>
    change zero = mul z (bar zero)
    simp only [mul,bar,zero,Z.mk.injEq]
    grind
  | cons x xs ih =>
    change add (f (g x)) (total f (xs.map g)) = mul z (bar (add (v x) (total v xs)))
    rw [h,ih]
    simp only [mul,add,bar,Z.mk.injEq]
    grind

theorem recur (H : ι → ι → Z K) (h : ∀ i j, H i j = bar (H j i))
    (u : ι) (l : List ι) (c t : ι) :
    F H u (c :: l) t =
    add (mul (H t c) (bar (F H u l (last u l))))
        (mul (H t (last u l)) (bar (F H u l c))) := by
  unfold F
  rw [List.length_cons,choices,append]
  congr 1
  · apply linear_total
    intro b
    simp only [indices,List.headD_cons,List.tail_cons,Bool.false_eq_true,ite_false,product,transpose H h]
  · apply linear_total
    intro b
    simp only [indices,List.headD_cons,List.tail_cons,ite_true,product,transpose H h]
end

def H (v : ι → V) (r : ι → K) (a c : ι) :=
  scale (r a * r c) (S.ip (v a) (v c))
def weight (r : ι → K) (u : ι) : List ι → K
  | [] => r u
  | c :: l => r c * r (last u l) * weight r u l

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem expansion (v : ι → V) (r : ι → K) (u : ι) (l : List ι) (t : ι) :
    F (H S v r) u l t =
    scale (r t * weight r u l) (S.ip (v t) (msg S v u l)) := by
  have herm (a b) : H S v r a b = bar (H S v r b a) := by
    unfold H
    rw [S.herm (v a) (v b)]
    simp only [scale,bar,Z.mk.injEq]
    grind
  induction l generalizing t with
  | nil =>
    change add (mul (H S v r t u) one) zero = H S v r t u
    cases H S v r t u
    simp only [add,mul,one,zero,Z.mk.injEq]
    grind
  | cons c l ih =>
    rw [recur _ herm,ih,ih,msg,step,S.linear,weight]
    simp only [H,bar,mul,add,scale,Z.mk.injEq]
    grind

def diagonal (G : ι → ι → Z K) (u : ι) : List ι → K
  | [] => (G u u).r
  | c :: l => (G c c).r * diagonal G u l

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem weights (v : ι → V) (r : ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) :
    diagonal (H S v r) u l = r (last u l) * weight r u l := by
  have h (i) : (H S v r i i).r = r i * r i := by
    unfold H
    rw [show S.ip (v i) (v i) = one from hv i]
    simp only [scale,one]
    grind
  induction l with
  | nil => exact h u
  | cons c l ih =>
    rw [diagonal,h,ih,weight,show last u (c :: l) = c from rfl]
    grind

omit [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K] in
theorem ratio (v : ι → V) (r : ι → K) (a c : ι) (hv : ∀ i, UnitV S (v i)) :
    n (H S v r a c) =
      (H S v r a a).r * (H S v r c c).r * overlap S (v a) (v c) := by
  unfold H
  rw [show S.ip (v a) (v a) = one from hv a,show S.ip (v c) (v c) = one from hv c]
  simp only [n,scale,one,overlap]
  grind

/-- Sharp squared modulus bound for the explicit sum over all local
path permutations, with arbitrary real scales on the unit Gram vectors. -/
theorem gram_path (v : ι → V) (r : ι → K) (D : ι → ι → K) (u : ι) (l : List ι)
    (hv : ∀ i, UnitV S (v i)) (hd : roots S v D u l) :
    (diagonal (H S v r) u l * factors u (sharp S v D) l)^2 ≤
      n (F (H S v r) u l (last u l)) := by
  have hi := induction_bound S v D u l hv hd
  have hp := proj S _ (msg S v u l) (hv (last u l))
  unfold E at hi
  have hb : (factors u (sharp S v D) l)^2 ≤
      n (S.ip (v (last u l)) (msg S v u l)) := by grind
  rw [expansion,weights S v r u l hv]
  have h := OrderedRing.mul_le_mul_of_nonneg_left hb
    (OrderedRing.sq_nonneg (a := r (last u l) * weight r u l))
  rw [show ∀ x y : K, (x*y)^2 = x^2*y^2 from by intros; grind,
      show ∀ (a : K) (z : Z K), n (scale a z) = a^2*n z from by
        intros; simp only [scale,n]; grind]
  exact h

/-- Swap precisely the adjacent pairs whose leading bit is true.
Bits between pairs belong to the opposite color. -/
def alternating : List ι → List Bool → List ι
  | c :: a :: l, b =>
    (if b.headD false then a else c) :: (if b.headD false then c else a) ::
      alternating l b.tail.tail
  | l,_ => l

theorem permutation (l : List ι) (b : List Bool) :
    (alternating l b).Perm l := by
  match l with
  | [] => exact List.Perm.refl _
  | [_] => exact List.Perm.refl _
  | c :: a :: rest =>
    have ih := permutation rest b.tail.tail
    rw [alternating]
    cases b.headD false
    · exact ih.cons a |>.cons c
    · exact (ih.cons c |>.cons a).trans (List.Perm.swap _ _ _)
termination_by l

theorem colors (u : ι) (l : List ι) (b : List Bool) (t : ι) :
    (indices u l b t).map Prod.fst = t :: alternating (l ++ [u]).tail b.tail ∧
    (indices u l b t).map Prod.snd = alternating (l ++ [u]) b := by
  induction l generalizing t b with
  | nil => exact ⟨rfl,rfl⟩
  | cons c l ih =>
    have hh : l ++ [u] = last u l :: (l ++ [u]).tail := by cases l <;> rfl
    obtain ⟨fst,snd⟩ := ih b.tail (if b.headD false then c else last u l)
    simp only [indices,List.map_cons,List.map_map,show
        (Prod.fst ∘ Prod.swap : ι × ι → ι) = Prod.snd from rfl,show
        (Prod.snd ∘ Prod.swap : ι × ι → ι) = Prod.fst from rfl,
        fst,snd,List.cons_append,List.tail_cons]
    constructor
    · trivial
    · conv => rhs; rw [hh,alternating]

#print axioms projection
#print axioms update
#print axioms squares
#print axioms energy
#print axioms induction_bound
#print axioms choices_exact
#print axioms permutation
#print axioms colors
#print axioms expansion
#print axioms ratio
#print axioms gram_path
end Tree.Path
