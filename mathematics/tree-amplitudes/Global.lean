import Verify
set_option maxHeartbeats 0
namespace Tree
namespace Blocks
variable {E A I : Type}

/-- Each nontrivial vertex has its own block of slots. Edges not in those
blocks are singleton blocks, each fixed separately. -/
structure Layout (E A I : Type) where
  pos : E → Option (A × I)
  edge : A → I → E
  locate : ∀ a i, pos (edge a i) = some (a,i)
  back : ∀ x a i, pos x = some (a,i) → edge a i = x

def Bij (f : E → E) := (∀ x y, f x = f y → x = y) ∧ ∀ y, ∃ x, f x = y

variable (L : Layout E A I)
def block (x : E) : Sum E A :=
  match L.pos x with
  | none => .inl x
  | some (a,_) => .inr a

def allowed (f : E → E) := Bij f ∧ ∀ x, block L (f x) = block L x

def lift (p : A → I → I) (x : E) :=
  match L.pos x with
  | none => x
  | some (a,i) => L.edge a (p a i)

theorem at_slot (p : A → I → I) (a i) :
    lift L p (L.edge a i) = L.edge a (p a i) := by simp [lift,L.locate]

theorem edge_inj (a : A) (i j : I) (h : L.edge a i = L.edge a j) : i = j := by
  have t := congrArg L.pos h
  simpa [L.locate] using t

theorem lift_inj (p q : A → I → I) (h : lift L p = lift L q) : p = q := by
  funext a i
  apply edge_inj L a
  simpa only [at_slot] using congrFun h (L.edge a i)

theorem lift_ok (p : A → I → I) (hp : ∀ a, Bij (p a)) : allowed L (lift L p) := by
  refine ⟨⟨?_,?_⟩,?_⟩
  · intro x y he
    have hh := congrArg L.pos he
    cases hx : L.pos x with
    | none =>
      cases hy : L.pos y with
      | none => simpa [lift,hx,hy] using he
      | some z => simp [lift,hx,hy,L.locate] at hh
    | some z =>
      obtain ⟨a,i⟩ := z
      cases hy : L.pos y with
      | none => simp [lift,hx,hy,L.locate] at hh
      | some z =>
        obtain ⟨b,j⟩ := z
        simp [lift,hx,hy,L.locate] at hh
        obtain ⟨rfl,eq⟩ := hh
        rw [← L.back x a i hx, ← L.back y a j hy, (hp a).1 i j eq]
  · intro y
    cases hy : L.pos y with
    | none => exact ⟨y,by simp [lift,hy]⟩
    | some z =>
      obtain ⟨a,i⟩ := z
      obtain ⟨j,h⟩ := (hp a).2 i
      exact ⟨L.edge a j,by rw [at_slot,h,L.back y a i hy]⟩
  · intro x
    cases hx : L.pos x <;> simp [block,lift,hx,L.locate]

theorem in_block (x : E) (a : A) (h : block L x = .inr a) :
    ∃ i, L.edge a i = x := by
  cases hx : L.pos x with
  | none => simp [block,hx] at h
  | some z =>
    obtain ⟨b,i⟩ := z
    simp [block,hx] at h
    subst b
    exact ⟨i,L.back x a i hx⟩

theorem restrict_lift (f : E → E) (hf : allowed L f) :
    ∃ p, (∀ a, Bij (p a)) ∧ lift L p = f := by
  have inside (a : A) (i : I) : ∃ j, L.edge a j = f (L.edge a i) := by
    apply in_block
    rw [hf.2]
    simp [block,L.locate]
  let p := fun a i => Classical.choose (inside a i)
  have he (a i) : L.edge a (p a i) = f (L.edge a i) := Classical.choose_spec (inside a i)
  refine ⟨p,?_,?_⟩
  · intro a
    constructor
    · intro i j h
      apply edge_inj L a
      apply hf.1.1
      rw [← he, ← he, h]
    · intro i
      obtain ⟨x,hx⟩ := hf.1.2 (L.edge a i)
      have hb : block L x = .inr a := by rw [← hf.2 x,hx]; simp [block,L.locate]
      obtain ⟨j,rfl⟩ := in_block L x a hb
      exact ⟨j,edge_inj L a _ _ ((he a j).trans hx)⟩
  · funext x
    cases hx : L.pos x with
    | none =>
      have h := hf.2 x
      cases hy : L.pos (f x) <;> simp [block,hx,hy] at h
      simp [lift,hx,h]
    | some z =>
      obtain ⟨a,i⟩ := z
      rw [← L.back x a i hx,at_slot,he]

end Blocks
end Tree

namespace Tree.Cat
open Blocks
abbrev E := Fin 11
abbrev I := Fin 3
abbrev Code := T × (T × T) × (T × T)
abbrev Maps := (E → E) × (E → E)

def at3 (x y z : α) (i : I) := match i.val with
  | 0 => x | 1 => y | _ => z
def decode (p : T) := at3 p.1 p.2.1 p.2.2
def encode (f : I → I) : T := (f 0,f 1,f 2)
theorem undo (f : I → I) : decode (encode f) = f := by
  funext i
  have h : ∀ j : I, j = 0 ∨ j = 1 ∨ j = 2 := by decide
  rcases h i with h|h|h <;> subst i <;> rfl
theorem triple (p : T) : distinct p ↔ Bij (decode p) := by
  have all : ∀ i j k : I, distinct (i,j,k) ↔
      (∀ a b, decode (i,j,k) a = decode (i,j,k) b → a = b) ∧
      ∀ b, ∃ a, decode (i,j,k) a = b := by decide +kernel
  exact all p.1 p.2.1 p.2.2

-- Edge numbers 0, (1,...,5), (6,...,10) are the central leaf and
-- two arms in the order of factors of Tree.arm.
def bp (x : E) : Option (I × I) :=
  match x.val with
  | 0 => some (0,0) | 1 => some (0,1) | 6 => some (0,2)
  | 3 => some (1,0) | 4 => some (1,1) | 5 => some (1,2)
  | 8 => some (2,0) | 9 => some (2,1) | 10 => some (2,2)
  | _ => none
def be (a i : I) : E :=
  at3 (at3 0 1 6 i) (at3 3 4 5 i) (at3 8 9 10 i) a
def black : Layout E I I := ⟨bp,be,by decide +kernel,by decide +kernel⟩

def wp (x : E) : Option (Bool × I) :=
  match x.val with
  | 1 => some (false,0) | 2 => some (false,1) | 3 => some (false,2)
  | 6 => some (true,0) | 7 => some (true,1) | 8 => some (true,2)
  | _ => none
def we (a : Bool) (i : I) : E := if a then at3 6 7 8 i else at3 1 2 3 i
def white : Layout E Bool I := ⟨wp,we,by decide +kernel,by decide +kernel⟩

def B (z : Code) (a : I) := decode (at3 z.1 z.2.1.2 z.2.2.2 a)
def W (z : Code) (a : Bool) := decode (if a then z.2.2.1 else z.2.1.1)
def pack (z : Code) : Maps := (lift black (B z), lift white (W z))
def unpack (b : I → I → I) (w : Bool → I → I) : Code :=
  (encode (b 0),(encode (w false),encode (b 1)),(encode (w true),encode (b 2)))
def codes := cross perms (cross pair3 pair3)
def pairs := codes.map pack
def valid (p : Maps) := allowed black p.1 ∧ allowed white p.2

theorem pack_inj (x y : Code) (h : pack x = pack y) : x = y := by
  have hb := lift_inj black (B x) (B y) (congrArg Prod.fst h)
  have hw := lift_inj white (W x) (W y) (congrArg Prod.snd h)
  change unpack (B x) (W x) = unpack (B y) (W y)
  rw [hb,hw]

theorem enumeration : enumerates pairs valid := by
  constructor
  · apply List.pairwise_map.mpr
    exact List.Pairwise.imp (fun ne eq => ne (pack_inj _ _ eq)) cat_enum.1
  · rintro ⟨b,w⟩
    constructor
    · intro hm
      obtain ⟨z,hz,h⟩ := List.mem_map.mp hm
      change valid (b,w)
      rw [← h]
      obtain ⟨a,⟨d,f⟩,g,j⟩ := (cat_enum.2 z).mp hz
      constructor
      · apply lift_ok
        intro i
        have h3 : ∀ i : I, i = 0 ∨ i = 1 ∨ i = 2 := by decide
        rcases h3 i with h|h|h <;> subst i
        · exact (triple _).mp a
        · exact (triple _).mp f
        · exact (triple _).mp j
      · apply lift_ok
        intro i
        cases i
        · exact (triple _).mp d
        · exact (triple _).mp g
    · rintro ⟨hb,hw⟩
      obtain ⟨s,hs,rfl⟩ := restrict_lift black b hb
      obtain ⟨t,ht,rfl⟩ := restrict_lift white w hw
      have ok (f : I → I) (h : Bij f) : distinct (encode f) :=
        (triple _).mpr (by rw [undo]; exact h)
      apply List.mem_map.mpr
      refine ⟨unpack s t, (cat_enum.2 _).mpr
        ⟨ok _ (hs 0),⟨ok _ (ht false),ok _ (hs 1)⟩,ok _ (ht true),ok _ (hs 2)⟩,?_⟩
      have hB : B (unpack s t) = s := by
        funext i
        have h3 : ∀ i : I, i = 0 ∨ i = 1 ∨ i = 2 := by decide
        rcases h3 i with h|h|h <;> subst i
        · exact undo (s 0)
        · exact undo (s 1)
        · exact undo (s 2)
      have hW : W (unpack s t) = t := by
        funext i
        cases i
        · exact undo (t false)
        · exact undo (t true)
      simp [pack,hB,hW]

def spin (d : Bool) (x : E) : V :=
  match x.val with
  | 0 => e
  | 1 | 4 | 5 => c (-1)
  | 2 => J (c (-1))
  | 3 => tilt (c (-1))
  | 6 | 9 => c 1
  | 7 => J (c 1)
  | 8 => tilt (c 1)
  | _ => leaf (c 1) d

def gram (d : Bool) (x y : E) := dot (spin d x) (spin d y)
def prod11 (f : E → R) :=
  f 0 * (f 1 * f 2 * f 3 * f 4 * f 5) * (f 6 * f 7 * f 8 * f 9 * f 10)
def term (H : E → E → R) (p : Maps) := prod11 fun x => H (p.1 x) (p.2 x)
def globalSum (H : E → E → R) := sum pairs (term H)

theorem dot_flip (x y : V) : dot x y = dot y x := by
  change plus (mul x.1 y.1) (mul x.2 y.2) = plus (mul y.1 x.1) (mul y.2 x.2)
  simp only [plus,mul,R.mk.injEq]
  grind

theorem slots (d : Bool) (i : I) :
    spin d (be 0 i) = pick (e,c (-1),c 1) i ∧
    spin d (be 1 i) = pick (tilt (c (-1)),c (-1),c (-1)) i ∧
    spin d (be 2 i) = pick (tilt (c 1),c 1,leaf (c 1) d) i ∧
    spin d (we false i) = pick (c (-1),J (c (-1)),tilt (c (-1))) i ∧
    spin d (we true i) = pick (c 1,J (c 1),tilt (c 1)) i := by
  have h : ∀ i : I, i = 0 ∨ i = 1 ∨ i = 2 := by decide
  rcases h i with h|h|h <;> subst i <;> exact ⟨rfl,rfl,rfl,rfl,rfl⟩

def contribution (d : Bool) (p : T) (l r : T × T) :=
  let v := act (e,c (-1),c 1) p
  dot e v.1 * arm (c (-1)) false v.2.1 l * arm (c 1) d v.2.2 r

theorem gram_product (d : Bool) (p : T) (l r : T × T) :
    term (gram d) (pack (p,l,r)) = contribution d p l r := by
  change dot (spin d (be 0 p.1)) e *
    (dot (spin d (be 0 p.2.1)) (spin d (we false l.1.1)) *
     dot (J (c (-1))) (spin d (we false l.1.2.1)) *
     dot (spin d (be 1 l.2.1)) (spin d (we false l.1.2.2)) *
     dot (spin d (be 1 l.2.2.1)) (c (-1)) *
     dot (spin d (be 1 l.2.2.2)) (c (-1))) *
    (dot (spin d (be 0 p.2.2)) (spin d (we true r.1.1)) *
     dot (J (c 1)) (spin d (we true r.1.2.1)) *
     dot (spin d (be 2 r.2.1)) (spin d (we true r.1.2.2)) *
     dot (spin d (be 2 r.2.2.1)) (c 1) *
     dot (spin d (be 2 r.2.2.2)) (leaf (c 1) d)) = _
  rw [dot_flip _ e, dot_flip (spin d (be 1 l.2.1)), dot_flip (spin d (be 1 l.2.2.1)),
      dot_flip (spin d (be 1 l.2.2.2)), dot_flip (spin d (be 2 r.2.1)),
      dot_flip (spin d (be 2 r.2.2.1)), dot_flip (spin d (be 2 r.2.2.2))]
  simp only [fun i => (slots d i).1,fun i => (slots d i).2.1,
     fun i => (slots d i).2.2.1,fun i => (slots d i).2.2.2.1,
     fun i => (slots d i).2.2.2.2]
  rfl

theorem sum_append (xs ys : List α) (f : α → R) :
    sum (xs ++ ys) f = sum xs f + sum ys f := by
  induction xs with
  | nil =>
    change sum ys f = plus (k 0) (sum ys f)
    simp [plus,k]
  | cons x xs ih =>
    change f x + sum (xs ++ ys) f = f x + sum xs f + sum ys f
    rw [ih]
    simp only [show ∀ a b c : R, a + (b + c) = (a + b) + c from by
      intro a b c
      change plus a (plus b c) = plus (plus a b) c
      simp [plus,Int.add_assoc]]

theorem sum_map (xs : List α) (g : α → β) (f : β → R) :
    sum (xs.map g) f = sum xs (fun x => f (g x)) := by
  induction xs with
  | nil => rfl
  | cons a xs ih => exact congrArg (fun z => f (g a) + z) ih

theorem sum_cross (xs : List α) (ys : List β) (f : α × β → R) :
    sum (cross xs ys) f = sum xs (fun x => sum ys fun y => f (x,y)) := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    change sum (ys.map (x,·) ++ cross xs ys) f =
      sum ys (fun y => f (x,y)) + sum xs (fun a => sum ys fun b => f (a,b))
    rw [sum_append,sum_map,ih]

theorem bridge (d : Bool) : globalSum (gram d) = cat d := by
  unfold globalSum pairs codes
  rw [sum_map, sum_cross]
  simp only [sum_cross,gram_product]
  rfl

theorem certificate :
    globalSum (gram false) = k 0 ∧ globalSum (gram true) = k 4956585984 ∧
    prod11 (fun x => gram false x x) = k 275365888 ∧
    prod11 (fun x => gram true x x) = k 275365888 ∧ k 275365888 ≠ k 0 :=
  ⟨(bridge false).trans cat_zero,(bridge true).trans control,
    diagonal.1,diagonal.2.1,diagonal.2.2.1⟩

#print axioms Blocks.lift_inj
#print axioms Blocks.lift_ok
#print axioms Blocks.restrict_lift
#print axioms enumeration
#print axioms gram_product
#print axioms bridge
#print axioms certificate
end Tree.Cat
