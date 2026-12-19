import Std
set_option autoImplicit false
set_option maxHeartbeats 1500000
namespace Malkoun
structure Z where
  re : Int
  im : Int
deriving DecidableEq, Repr
def zero : Z := ⟨0,0⟩
def one : Z := ⟨1,0⟩
def bar (z : Z) : Z := ⟨z.re,-z.im⟩
instance : Add Z := ⟨fun x y => ⟨x.re+y.re,x.im+y.im⟩⟩
instance : Mul Z := ⟨fun x y => ⟨x.re*y.re-x.im*y.im,x.re*y.im+x.im*y.re⟩⟩
theorem assoc (x y z : Z) : x*(y*z) = x*y*z := by
  change Z.mk _ _ = Z.mk _ _
  congr 1 <;> simp only [HMul.hMul, Mul.mul] <;> grind
theorem dist (x y z : Z) : x*z + y*z = (x+y)*z := by
  change Z.mk _ _ = Z.mk _ _
  congr 1 <;> simp only [HMul.hMul, Mul.mul,HAdd.hAdd,Add.add] <;> grind
@[simp] theorem zm (x : Z) : zero*x = zero := by
  cases x
  change Z.mk (0*_ - 0*_) (0*_ + 0*_) = zero
  simp [zero]
@[simp] theorem az (x : Z) : x+zero = x := by
  cases x
  change Z.mk (_+0) (_+0) = _
  simp
@[simp] theorem mi (x : Z) : x*one = x := by
  cases x
  change Z.mk (_*1 - _*0) (_*0 + _*1) = _
  simp

abbrev Mask := Nat → Bool
-- Edge j joins j and j+1. The odd color is true.
def odd (j : Nat) : Bool := decide (j%2 = 1)
def move (m : Mask) (p : Bool) (j : Nat) :=
  if odd j = p then (if m j then j+1 else j)
  else if j > 0 ∧ m (j-1) then j-1 else j

def valid (m : Mask) := ∀ j, 38 ≤ j → m j = false
theorem bounded (m : Mask) (h : valid m) (p : Bool) (j : Nat) (hj : j < 39) :
    move m p j < 39 := by
  unfold move
  have h38 := h 38 (by decide)
  by_cases e : j = 38
  · subst j
    simp [h38]
    grind
  grind
theorem edge (m : Mask) (j : Nat) :
    move m (odd j) j = (if m j then j+1 else j) ∧
    move m (odd j) (j+1) = (if m j then j else j+1) := by
  have ne : odd (j+1) ≠ odd j := by simp [odd]; omega
  simp [move,ne]
theorem square (m : Mask) (p : Bool) (j : Nat) :
    move m p (move m p j) = j := by
  by_cases hp : odd j = p
  · subst p
    have ⟨a,b⟩ := edge m j
    cases e : m j <;> simp [e] at a b <;> simp [a,b]
  cases j with
  | zero => simp [move,hp]
  | succ j =>
    have eq : odd j = p := by cases p <;> simp [odd] at hp ⊢ <;> omega
    subst p
    have ⟨a,b⟩ := edge m j
    cases e : m j <;> simp [e] at a b <;> simp [a,b]
theorem intersection (m n : Mask) (j : Nat)
    (h : move m false j = move n true j) : move m false j = j := by
  unfold move at *
  grind

-- A pair of independently chosen color permutations has a unique common mask.
theorem pairExists (m n : Mask) (hm : valid m) (hn : valid n) :
    ∃ r : Mask, valid r ∧ move r false = move m false ∧ move r true = move n true := by
  refine ⟨fun j => if odd j then n j else m j, ?_, ?_, ?_⟩
  · intro j hj
    simp [hm j hj,hn j hj]
  all_goals
    funext j
    cases j with
    | zero => simp [move,odd]
    | succ j =>
      have e : odd (j+1) = !(odd j) := by cases hx : odd j <;> simp [odd] at hx ⊢ <;> omega
      simp only [move,Nat.add_sub_cancel,e]
      cases odd j <;> simp
theorem unique (m n : Mask) (hm : valid m) (hn : valid n)
    (h : ∀ p j, j < 39 → move m p j = move n p j) : m = n := by
  funext j
  by_cases hj : 38 ≤ j
  · rw [hm j hj, hn j hj]
  have e := h (odd j) j (by omega)
  rw [(edge m j).1,(edge n j).1] at e
  cases a : m j <;> cases b : n j <;> simp [a,b] at *

def B (p : Bool) (r s : Nat) : Z :=
  match r,s with
  | 0,0 | 2,2 => ⟨3,0⟩
  | 0,2 => ⟨1, if p then -2 else 2⟩
  | 2,0 => ⟨1, if p then 2 else -2⟩
  | _,_ => one
def A (i j : Nat) : Z :=
  if i/3 = j/3 then B (odd (i/3)) (i%3) (j%3) else zero
def v (p : Bool) (r : Nat) : Z :=
  match r with
  | 0 => one
  | 1 => zero
  | _ => ⟨0,if p then -1 else 1⟩
-- Coordinates (1,v,v) in each block, with distinct blocks orthogonal.
def gram (w : Bool → Nat → Z) (i j : Nat) :=
  if i/3 = j/3 then
    let x := w (odd (i/3)) (i%3)
    let y := w (odd (j/3)) (j%3)
    bar one * one + bar x * y + bar x * y
  else zero
theorem psd : ∃ w, A = gram w := by
  refine ⟨v,?_⟩
  funext i j
  unfold A gram
  by_cases e : i/3 = j/3
  · simp only [e,ite_true]
    exact (by decide : ∀ p : Bool, ∀ r s : Fin 3,
      B p r s = bar one * one + bar (v p r) * v p s + bar (v p r) * v p s)
      _ ⟨i%3,by omega⟩ ⟨j%3,by omega⟩
  simp [e]
theorem hermitian (i j : Nat) : A i j = bar (A j i) := by
  unfold A
  by_cases e : i/3 = j/3
  · simp only [e,ite_true]
    exact (by decide : ∀ p : Bool, ∀ r s : Fin 3, B p r s = bar (B p s r))
      _ ⟨i%3,by omega⟩ ⟨j%3,by omega⟩
  rw [ite_eq_right e, ite_eq_right (Ne.symm e)]
  rfl

def entry (m : Mask) (j : Nat) := A (move m false j) (move m true j)
def triple (k : Nat) (m : Mask) :=
  entry m (3*k) * entry m (3*k+1) * entry m (3*k+2)
def prod : Nat → Nat → Mask → Z
  | 0,_,_ => one
  | n+1,k,m => triple k m * prod n (k+1) m

def W (a b : Bool) : Z :=
  if a then (if b then ⟨1,2⟩ else ⟨3,0⟩)
  else if b then ⟨3,0⟩ else ⟨9,0⟩

def clear (k : Nat) (m : Mask) := ¬ (3*k > 0 ∧ m (3*k-1) = true)
theorem localValue (k : Nat) (m : Mask) (h : clear k m) :
    triple k m = if m (3*k+2) then zero else W (m (3*k)) (m (3*k+1)) := by
  have e1 : odd (3*k+1) = !(odd k) := by cases hx : odd k <;> simp [odd] at hx ⊢ <;> omega
  have e0 : odd (3*k) = odd k := by simp [odd]; omega
  have e2 : odd (3*k+2) = odd k := by simp [odd]; omega
  unfold clear at h
  simp only [triple,entry,move,h,e0,e1,e2,Nat.add_sub_cancel,
    show 3*k+2-1 = 3*k+1 by omega, show 3*k+1 > 0 by omega, show 3*k+2 > 0 by omega]
  have d0 : 3*k/3 = k := by omega
  have d1 : (3*k+1)/3 = k := by omega
  have d2 : (3*k+2)/3 = k := by omega
  have d3 : (3*k+3)/3 = k+1 := by omega
  have r0 : 3*k%3 = 0 := by omega
  have r1 : (3*k+1)%3 = 1 := by omega
  have r2 : (3*k+2)%3 = 2 := by omega
  cases p : odd k <;> cases m (3*k) <;> cases m (3*k+1) <;> cases m (3*k+2) <;>
    simp [A,d0,d1,d2,d3,r0,r1,r2,p,show 3*k+1+1 = 3*k+2 by omega,
      show 3*k+2+1 = 3*k+3 by omega] <;> rfl

def put (a : Bool) (m : Mask) : Mask
  | 0 => a
  | j+1 => m j
def empty : Mask := fun _ => false
-- Ordinary binary expansion of the finite sum over all edge selections.
def total : Nat → (Mask → Z) → Z
  | 0,f => f empty
  | n+1,f => total n (fun m => f (put false m)) + total n (fun m => f (put true m))
theorem totalMul (n : Nat) (z : Z) (f : Mask → Z) :
    total n (fun m => z*f m) = z*total n f := by
  induction n generalizing f with
  | zero => rfl
  | succ n ih =>
    simp only [total,ih]
    generalize total n _ = x
    generalize total n _ = y
    change Z.mk _ _ = Z.mk _ _
    congr 1 <;> simp only [HMul.hMul,Mul.mul,HAdd.hAdd,Add.add] <;> grind
@[simp] theorem totalZero (n : Nat) : total n (fun _ => zero) = zero := by
  induction n <;> simp_all [total]
def power : Nat → Z
  | 0 => one
  | n+1 => (⟨16,2⟩ : Z) * power n
theorem factor (n k : Nat) (g : Mask → Mask)
    (prev : ∀ m, clear k (g m)) (tail : ∀ m j, g m (3*k+j) = m j) :
    total (3*n+2) (fun m => prod (n+1) k (g m)) = power (n+1) := by
  induction n generalizing g k with
  | zero =>
    simp only [total,prod,localValue _ _ (prev _),tail,show ∀ m, g m (3*k) = m 0 from
      fun m => tail m 0,put,empty,mi]
    rfl
  | succ n ih =>
    have step (a b : Bool) :
        total (3*n+3) (fun m => prod (n+2) k (g (put a (put b m)))) = W a b * power (n+1) := by
      let F := fun (c : Bool) (m : Mask) => g (put a (put b (put c m)))
      have eq (c : Bool) (m : Mask) :
          prod (n+2) k (F c m) = (if c then zero else W a b) * prod (n+1) (k+1) (F c m) := by
        rw [prod,localValue _ _ (prev _)]
        unfold F
        rw [tail,tail,show g (put a (put b (put c m))) (3*k) = a from tail _ 0]
        rfl
      have hp (m : Mask) : clear (k+1) (F false m) := by
        unfold clear F
        rw [show 3*(k+1)-1 = 3*k+2 by omega,tail]
        simp [put]
      have ht (m : Mask) (j : Nat) : F false m (3*(k+1)+j) = m j := by
        unfold F
        rw [show 3*(k+1)+j = 3*k+(j+3) by omega,tail]
        rfl
      rw [total]
      change total _ (fun m => prod (n+2) k (F false m)) +
        total _ (fun m => prod (n+2) k (F true m)) = _
      simp only [eq,ite_true,Bool.false_eq_true,ite_false,zm,totalZero,az]
      rw [totalMul,ih _ _ hp ht]
    rw [show 3*(n+1)+2 = 3*n+3+1+1 by omega,total,total,step,step,total]
    rw [step,step,dist,dist,dist]
    rfl

-- The multiplicity of each mask in the recursively expanded sum.
open Classical in
theorem multiplicity (n : Nat) (m : Mask) :
    total n (fun r => if r = m then one else zero) =
      if ∀ j, n ≤ j → m j = false then one else zero := by
  induction n generalizing m with
  | zero =>
    have e : empty = m ↔ ∀ j, 0 ≤ j → m j = false := by
      constructor
      · rintro rfl j _
        rfl
      · intro h
        funext j
        exact (h j (Nat.zero_le j)).symm
    simp only [total,e]
  | succ n ih =>
    let t : Mask := fun j => m (j+1)
    have e (b : Bool) (r : Mask) : put b r = m ↔ b = m 0 ∧ r = t := by
      constructor
      · intro h
        exact ⟨congrFun h 0,funext fun j => congrFun h (j+1)⟩
      · rintro ⟨rfl,rfl⟩
        funext j
        cases j <;> rfl
    have d : (∀ j, n+1 ≤ j → m j = false) ↔ ∀ j, n ≤ j → t j = false := by
      constructor
      · exact fun h j hj => h (j+1) (by omega)
      · intro h j hj
        cases j with
        | zero => omega
        | succ j => exact h j (by omega)
    rw [total]
    cases b : m 0 <;> simp only [e,b,Bool.false_eq_true,Bool.true_eq_false,
      false_and,true_and,ite_false,totalZero,az,d,ih] <;> split <;> rfl


-- A walk consists of steps in one or the other color group.
inductive Reach : Nat → Prop
  | start : Reach 0
  | step {j : Nat} (h : Reach j) (p : Bool) (m : Mask) (hm : valid m) :
      Reach (move m p j)
theorem connected (j : Nat) (hj : j < 39) : Reach j := by
  induction j with
  | zero => exact .start
  | succ j ih =>
    let m : Mask := fun i => decide (i = j)
    have hm : valid m := by
      intro i hi
      simp [m,show i ≠ j by omega]
    have h := Reach.step (ih (by omega)) (odd j) m hm
    rw [(edge m j).1] at h
    simpa [m] using h

-- Unblocked product over consecutive indices, including the two permutations.
def rows (σ τ : Nat → Nat) : Nat → Nat → Z
  | 0,_ => one
  | n+1,j => A (σ j) (τ j) * rows σ τ n (j+1)
theorem regroup (m : Mask) (n k : Nat) :
    rows (move m false) (move m true) (3*n) (3*k) = prod n k m := by
  induction n generalizing k with
  | zero => rfl
  | succ n ih =>
    rw [show 3*(n+1) = 3*n+3 by omega,rows,rows,rows,
        show 3*k+1+1+1 = 3*(k+1) by omega,ih,assoc,assoc]
    rfl

theorem closure (m n : Mask) (hm : valid m) (hn : valid n) (p : Bool) :
    ∃ r : Mask, valid r ∧ ∀ j, move r p j = move m p (move n p j) := by
  let r : Mask := fun i => m i ^^ n i
  refine ⟨r,?_,?_⟩
  · intro j hj
    simp [r,hm j hj,hn j hj]
  intro j
  by_cases hp : odd j = p
  · subst p
    rw [(edge r j).1,(edge n j).1]
    cases a : m j <;> cases b : n j <;> simp [r,a,b,(edge m j).1,(edge m j).2]
  cases j with
  | zero => simp [move,hp]
  | succ j =>
    have eq : odd j = p := by cases p <;> simp [odd] at hp ⊢ <;> omega
    subst p
    rw [(edge r j).2,(edge n j).2]
    cases a : m j <;> cases b : n j <;> simp [r,a,b,(edge m j).1,(edge m j).2]

def diagonal : Nat → Z
  | 0 => one
  | n+1 => A n n * diagonal n
def lhs := total 38 (fun m => prod 13 0 m)
theorem value : lhs = (⟨-228147982434304,4975889591836672⟩ : Z) := by
  have h := factor 12 0 id (by simp [clear]) (by simp)
  exact h.trans (by decide +kernel)
theorem rhs : diagonal 39 = ⟨2541865828329,0⟩ := by decide +kernel
theorem counterexample : lhs.re < (diagonal 39).re := by
  rw [value,rhs]
  decide

theorem actualSum :
    (total 38 (fun m => rows (move m false) (move m true) 39 0)).re <
    (diagonal 39).re := by
  have eq : (fun m => rows (move m false) (move m true) 39 0) =
      (fun m => prod 13 0 m) := funext fun m => regroup m 13 0
  rw [eq]
  exact counterexample
end Malkoun
#print axioms Malkoun.actualSum
#print axioms Malkoun.connected
#print axioms Malkoun.closure
#print axioms Malkoun.counterexample
#print axioms Malkoun.multiplicity
#print axioms Malkoun.hermitian
#print axioms Malkoun.psd
#print axioms Malkoun.bounded
#print axioms Malkoun.square
#print axioms Malkoun.edge
#print axioms Malkoun.intersection
#print axioms Malkoun.pairExists
#print axioms Malkoun.unique
