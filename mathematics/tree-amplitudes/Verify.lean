/- The basis is 1, √2, √3, √6. No division in the permutation sum. -/
set_option maxHeartbeats 0
set_option maxRecDepth 8192
namespace Tree
structure R where
  a : Int
  b : Int
  c : Int
  d : Int
  deriving DecidableEq

def k (a : Int) : R := ⟨a,0,0,0⟩
def s3 : R := ⟨0,0,1,0⟩
def plus (x y : R) : R := ⟨x.a+y.a,x.b+y.b,x.c+y.c,x.d+y.d⟩
def mul (x y : R) : R :=
  ⟨x.a*y.a+2*x.b*y.b+3*x.c*y.c+6*x.d*y.d,
   x.a*y.b+x.b*y.a+3*(x.c*y.d+x.d*y.c),
   x.a*y.c+x.c*y.a+2*(x.b*y.d+x.d*y.b),
   x.a*y.d+x.d*y.a+x.b*y.c+x.c*y.b⟩
instance : Add R := ⟨plus⟩
instance : Mul R := ⟨mul⟩
abbrev V := R × R
def e : V := (k 1,k 0)
def J (x : V) : V := (k (-1)*x.2,x.1)
def tilt (x : V) : V := (x.1+s3*(J x).1,x.2+s3*(J x).2)
def dot (x y : V) : R := x.1*y.1+x.2*y.2
def sq (x : V) := dot x x
abbrev T := Fin 3 × Fin 3 × Fin 3
def perms : List T := [(0,1,2),(0,2,1),(1,0,2),(1,2,0),(2,0,1),(2,1,0)]
def distinct (p : T) : Prop :=
  p.1 ≠ p.2.1 ∧ p.1 ≠ p.2.2 ∧ p.2.1 ≠ p.2.2
instance (p : T) : Decidable (distinct p) := by unfold distinct; infer_instance

theorem local3 : perms.Nodup ∧ ∀ i j l : Fin 3,
    ((i,j,l) ∈ perms ↔ distinct (i,j,l)) ∧
    (distinct (i,j,l) → ∀ t : Fin 3, t=i ∨ t=j ∨ t=l) := by decide +kernel

abbrev Slots := V × V × V
def pick (v : Slots) (i : Fin 3) : V :=
  match i.val with | 0 => v.1 | 1 => v.2.1 | _ => v.2.2
def act (v : Slots) (t : T) : Slots := (pick v t.1,pick v t.2.1,pick v t.2.2)

def cross (xs : List α) (ys : List β) := xs.flatMap fun x => ys.map (x,·)
def pair3 := cross perms perms
def sum (xs : List α) (f : α → R) : R :=
  xs.foldr (fun x z => f x + z) (k 0)

def c (sign : Int) : V := (k 1,⟨0,0,-1,sign⟩)
def leaf (v : V) (change : Bool) := if change then J v else v
-- tuple order at each vertex matches the edge order in act below
def arm (v : V) (change : Bool) (root : V) (p : T × T) :=
  let b := J v
  let a := tilt v
  let w := leaf v change
  let i := act (v,b,a) p.1
  let o := act (a,v,w) p.2
  dot root i.1 * dot b i.2.1 * dot i.2.2 o.1 * dot v o.2.1 * dot w o.2.2

def cat (change : Bool) :=
  sum perms fun p =>
    let r := act (e,c (-1),c 1) p
    sum pair3 fun l =>
      sum pair3 fun t =>
        dot e r.1 * arm (c (-1)) false r.2.1 l * arm (c 1) change r.2.2 t

def armD (v : V) (change : Bool) :=
  sq v * sq (J v) * sq (tilt v) * sq v * sq (leaf v change)
def catD (change : Bool) := sq e * armD (c (-1)) false * armD (c 1) change


theorem left_distrib (x y z : R) : x * (y+z) = x*y + x*z := by
  change mul x (plus y z) = plus (mul x y) (mul x z)
  simp only [mul,plus,R.mk.injEq]
  grind

theorem sum_left (xs : List α) (a : R) (f : α → R) :
    sum xs (fun x => a * f x) = a * sum xs f := by
  induction xs with
  | nil =>
    change k 0 = mul a (k 0)
    simp [k,mul]
  | cons x xs ih =>
    change a * f x + sum xs (fun t => a * f t) = a * (f x + sum xs f)
    rw [ih,left_distrib]

def fast (change : Bool) :=
  sum perms fun p =>
    let r := act (e,c (-1),c 1) p
    sum pair3 fun l =>
      dot e r.1 * arm (c (-1)) false r.2.1 l * sum pair3 (arm (c 1) change r.2.2)

theorem reduce_cat (change : Bool) : cat change = fast change := by
  unfold cat fast
  apply congrArg (sum perms)
  funext p
  apply congrArg (sum pair3)
  funext l
  exact sum_left pair3 _ (arm (c 1) change (act (e,c (-1),c 1) p).2.2)

theorem cat_zero : cat false = k 0 := by
  rw [reduce_cat]
  decide +kernel
theorem control : cat true = k 4956585984 := by
  rw [reduce_cat]
  decide +kernel
theorem diagonal : catD false = k 275365888 ∧ catD true = k 275365888 ∧
    k 275365888 ≠ k 0 ∧ k 4956585984 = k 18 * k 275365888 := by decide +kernel

/- Completeness and uniqueness are about numbered slots, even if the
spinors assigned to two different slots are equal. -/
def enumerates (xs : List α) (P : α → Prop) :=
  xs.Nodup ∧ ∀ x, x ∈ xs ↔ P x

theorem product_enum {xs : List α} {ys : List β} {P : α → Prop} {Q : β → Prop}
    (h : enumerates xs P) (g : enumerates ys Q) :
    enumerates (cross xs ys) (fun z => P z.1 ∧ Q z.2) := by
  constructor
  · apply List.pairwise_flatMap.mpr
    constructor
    · intro a _
      apply List.pairwise_map.mpr
      exact List.Pairwise.imp (fun ne eq => ne (congrArg Prod.snd eq)) g.1
    · apply List.Pairwise.imp _ h.1
      intro a b ne x hx y hy eq
      obtain ⟨i, _, rfl⟩ := List.mem_map.mp hx
      obtain ⟨j, _, rfl⟩ := List.mem_map.mp hy
      exact ne (congrArg Prod.fst eq)
  · rintro ⟨a,b⟩
    simp [cross,h.2,g.2]

theorem enum3 : enumerates perms distinct :=
  ⟨local3.1, fun p => (local3.2 p.1 p.2.1 p.2.2).1⟩

theorem cat_enum : enumerates (cross perms (cross pair3 pair3))
    (fun z => distinct z.1 ∧ (distinct z.2.1.1 ∧ distinct z.2.1.2) ∧
              distinct z.2.2.1 ∧ distinct z.2.2.2) :=
  product_enum enum3 (product_enum (product_enum enum3 enum3) (product_enum enum3 enum3))

abbrev D := Fin 2 × Fin 2
def swaps : List D := [(0,1),(1,0)]
def pair2 := cross swaps swaps
def diff (p : D) := p.1 ≠ p.2

theorem local2 : swaps.Nodup ∧ ∀ i j : Fin 2,
    ((i,j) ∈ swaps ↔ i ≠ j) ∧ (i ≠ j → ∀ t : Fin 2, t=i ∨ t=j) := by decide +kernel
theorem enum2 : enumerates swaps diff :=
  ⟨local2.1, fun p => (local2.2 p.1 p.2).1⟩

theorem centers_enum : enumerates (cross pair3 (cross pair2 pair2))
    (fun z => (distinct z.1.1 ∧ distinct z.1.2) ∧ (diff z.2.1.1 ∧ diff z.2.1.2) ∧
              diff z.2.2.1 ∧ diff z.2.2.2) :=
  product_enum (product_enum enum3 enum3)
    (product_enum (product_enum enum2 enum2) (product_enum enum2 enum2))

def bend (v w root : V) (p : D) :=
  let f := fun i : Fin 2 => if i = 0 then v else w
  dot root (f p.1) * dot w (f p.2)
def side (s : Int) : Slots × V × V :=
  ((e,(k 1,k (5*s)),(k 3,k (-4*s))),(k 1,k (-s)),e)
def half (s : Int) (p : T) (q : D × D) :=
  let (v,w,u) := side s
  let r := act v p
  bend v.2.1 w r.2.1 q.1 * bend v.2.2 u r.2.2 q.2
def centers :=
  sum pair3 fun p =>
    let middle := dot (act (side 1).1 p.1).1 (act (side (-1)).1 p.2).1
    sum pair2 fun l =>
      sum pair2 fun t => middle * half 1 p.1 l * half (-1) p.2 t
def halfD (s : Int) :=
  let (v,w,u) := side s
  sq v.2.1 * sq w * sq v.2.2 * sq u
theorem gap : centers = k 831168 ∧ sq e * halfD 1 * halfD (-1) = k 1690000 ∧
    (0 : Int) < 831168 ∧ (831168 : Int) < 1690000 := by decide +kernel

theorem sizes : perms.length * pair3.length * pair3.length = 7776 ∧
    pair3.length * pair2.length * pair2.length = 576 := by decide +kernel
end Tree

namespace Tree
open Lean.Grind Std
attribute [local instance] Ring.intCast Semiring.natCast
variable {K : Type} [CommRing K]

def eval (u v : K) (x : R) : K :=
  (x.a : K) + (x.b : K)*u + (x.c : K)*v + (x.d : K)*u*v

theorem eval_k (u v : K) (n : Int) : eval u v (k n) = (n : K) := by
  simp only [eval,k]
  grind

theorem eval_add (u v : K) (x y : R) :
    eval u v (x + y) = eval u v x + eval u v y := by
  change eval u v (plus x y) = _
  simp only [eval,plus,Ring.intCast_add]
  grind

theorem eval_mul (u v : K) (hu : u*u = 2) (hv : v*v = 3) (x y : R) :
    eval u v (x * y) = eval u v x * eval u v y := by
  change eval u v (mul x y) = _
  simp only [eval,mul,Ring.intCast_add,Ring.intCast_mul]
  grind

/- Characteristic recurrence in paths.tex. b,c are the off-diagonal
entries of the rotating frame matrix. No eigenvalue separation. -/
theorem constant (s b c d : K) (h : b*c = s*d) (A B : Nat → K)
    (top : ∀ n, A (n+1) = (1+s)*A n+b*B n)
    (bottom : ∀ n, B (n+1) = c*A n+d*B n) (n : Nat) :
    A (n+2) = (1+s+d)*A (n+1)-d*A n := by
  rw [top (n+1),top n,bottom n]
  grind

/- H is the conjugate of h in the complex application. Entries of
T* J T - J, then trace and determinant of its factor after removing s. -/
theorem energy (s h H : K) (q : h*H = s*(1-s)) :
    (1+s)*(1+s)-h*H-1 = s*(1+2*s) ∧
    (1+s)*h-h*(1-s) = s*(2*h) ∧
    H*(1+s)-(1-s)*H = s*(2*H) ∧
    H*h-(1-s)*(1-s)+1 = s*(3-2*s) ∧
    (1+2*s)+(3-2*s) = 4 ∧
    (1+2*s)*(3-2*s)-(2*h)*(2*H) = 3 := by
  grind

#print axioms local3
#print axioms local2
#print axioms cat_enum
#print axioms centers_enum
#print axioms sizes
#print axioms cat_zero
#print axioms control
#print axioms diagonal
#print axioms gap
#print axioms eval_k
#print axioms eval_add
#print axioms eval_mul
#print axioms constant
#print axioms energy
end Tree

namespace Tree
open Lean.Grind Std

def path4 :=
  let v : V := (k 1,k (-4))
  let w : V := (k 1,k 1)
  let a := fun i : Fin 2 => if i = 0 then v else e
  let b := fun i : Fin 2 => if i = 0 then e else w
  sum pair2 fun (p,q) =>
    dot v (a p.1) * dot (a p.2) (b q.1) * dot (b q.2) w

theorem regression : path4 = k 50 ∧
    sq (k 1,k (-4)) * sq e * sq (k 1,k 1) = k 34 ∧
    (2 : Int)*50 < 3*34 := by decide +kernel

theorem common_cut {K : Type} [CommRing K] [LE K] [LT K]
    [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
    (p q r s : K) (hq : 0 ≤ q) (hp : q ≤ p) (hs : 0 ≤ s) (hr : s ≤ r) :
    0 ≤ p*r-q*s ∧ (p^2-q^2)*(r^2-s^2) ≤ (p*r-q*s)^2 := by
  have h₁ := OrderedRing.mul_le_mul_of_nonneg_right hp hs
  have h₂ := OrderedRing.mul_le_mul_of_nonneg_left hr (show 0 ≤ p by grind)
  have h₃ := OrderedRing.sq_nonneg (a := p*s-q*r)
  have h₄ : (p*r-q*s)^2 - (p^2-q^2)*(r^2-s^2) = (p*s-q*r)^2 := by grind
  grind

#print axioms regression
#print axioms common_cut
end Tree
