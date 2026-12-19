import Path
namespace Tree.Path
variable {ι : Type}

/-- Adjacent two-element blocks, with a final singleton if needed. -/
def blocks : List ι → List ι → Prop
  | [], y => y = []
  | [x], y => y = [x]
  | x :: y :: xs, t =>
    ∃ r, blocks xs r ∧ (t = x :: y :: r ∨ t = y :: x :: r)

/-- Omit the fixed leading row. -/
def pair (x : List ι) (w : List Bool) :=
  (alternating x.tail w.tail, alternating x w)

theorem legal (x : List ι) (w : List Bool) : blocks x (alternating x w) := by
  match x with
  | [] => rfl
  | [_] => rfl
  | a :: b :: xs =>
    rw [blocks,alternating]
    refine ⟨_,legal xs w.tail.tail,?_⟩
    cases w.headD false
    · exact .inl rfl
    · exact .inr rfl
termination_by x

theorem onto (a : ι) (l r c : List ι) (hr : blocks l r) (hc : blocks (a :: l) c) :
    ∃ w, w.length = l.length ∧ pair (a :: l) w = (r,c) := by
  induction l generalizing a r c with
  | nil =>
    change r = [] at hr
    change c = [a] at hc
    subst r c
    exact ⟨[],rfl,rfl⟩
  | cons b l ih =>
    rw [blocks] at hc
    obtain ⟨t,ht,hc⟩ := hc
    obtain ⟨w,hw,eq⟩ := ih b t r ht hr
    change (alternating l w.tail,alternating (b :: l) w) = (t,r) at eq
    obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
    rcases hc with rfl|rfl
    · exact ⟨false :: w,by simp [hw],rfl⟩
    · exact ⟨true :: w,by simp [hw],rfl⟩

theorem unique (a : ι) (l : List ι) (h : (a :: l).Nodup)
    (w z : List Bool) (hw : w.length = l.length) (hz : z.length = l.length)
    (eq : pair (a :: l) w = pair (a :: l) z) : w = z := by
  induction l generalizing a w z with
  | nil => simp at hw hz; rw [hw,hz]
  | cons b l ih =>
    have ne : a ≠ b := by simp at h; exact h.1.1
    cases w with
    | nil => simp at hw
    | cons i w =>
      cases z with
      | nil => simp at hz
      | cons j z =>
        simp only [List.length_cons,Nat.succ.injEq] at hw hz
        have first := congrArg Prod.fst eq
        have second := congrArg Prod.snd eq
        change alternating (b :: l) w = alternating (b :: l) z at first
        change alternating (a :: b :: l) (i :: w) =
          alternating (a :: b :: l) (j :: z) at second
        rw [alternating,alternating] at second
        have tail := (List.cons.inj (List.cons.inj second).2).2
        have same : i = j := by
          have head := (List.cons.inj second).1
          cases i <;> cases j <;> simp_all
        have rest : w = z := ih b h.tail w z hw hz (Prod.ext tail first)
        rw [same,rest]

def allPairs (a : ι) (l : List ι) := (choices l.length).map (pair (a :: l))

theorem all_pairs (a : ι) (l : List ι) (h : (a :: l).Nodup) :
    (allPairs a l).Nodup ∧ ∀ r c, (r,c) ∈ allPairs a l ↔ blocks l r ∧ blocks (a :: l) c := by
  obtain ⟨nd,mem⟩ := choices_exact l.length
  constructor
  · apply List.pairwise_map.mpr
    apply List.Pairwise.imp_of_mem _ nd
    intro w z hw hz ne eq
    exact ne (unique a l h w z ((mem w).mp hw) ((mem z).mp hz) eq)
  · intro r c
    constructor
    · intro hm
      obtain ⟨w,_,eq⟩ := List.mem_map.mp hm
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
      exact ⟨legal _ _,legal _ _⟩
    · rintro ⟨hr,hc⟩
      obtain ⟨w,hw,eq⟩ := onto a l r c hr hc
      exact List.mem_map.mpr ⟨w,(mem w).mpr hw,eq⟩

open Lean.Grind Std
variable {K : Type} [CommRing K]

theorem zip_map (l : List (ι × ι)) : List.zip (l.map Prod.fst) (l.map Prod.snd) = l := by
  induction l with
  | nil => rfl
  | cons x l ih => simp [ih]

def blockSum (G : ι → ι → Z K) (a : ι) (l : List ι) :=
  total (fun p => product G (List.zip (a :: p.1) p.2)) (allPairs a l)

theorem explicit_sum (G : ι → ι → Z K) (u : ι) (l : List ι) :
    F G u l (last u l) = blockSum G (last u l) (l ++ [u]).tail := by
  have hh : last u l :: (l ++ [u]).tail = l ++ [u] := by cases l <;> rfl
  have hl : (l ++ [u]).tail.length = l.length := by simp
  unfold F blockSum allPairs
  rw [hl,hh]
  generalize choices l.length = xs
  induction xs with
  | nil => rfl
  | cons b xs ih =>
    have hz := zip_map (indices u l b (last u l))
    rw [(colors u l b _).1,(colors u l b _).2] at hz
    change add (product G (indices u l b (last u l))) _ =
      add (product G (List.zip (last u l :: alternating (l ++ [u]).tail b.tail)
        (alternating (l ++ [u]) b))) _
    rw [hz]
    exact congrArg (add (product G (indices u l b (last u l)))) ih

#print axioms all_pairs
#print axioms explicit_sum

variable [LE K] [LT K] [LawfulOrderLT K] [IsLinearOrder K] [OrderedRing K]
variable {V : Type}

/-- Simultaneous enumeration certificate and sharp inequality.
The row at the newest edge is fixed, so only its tail is enumerated. -/
theorem global_gram_path (S : Space K V) (v : ι → V) (r : ι → K) (D : ι → ι → K)
    (u : ι) (l : List ι) (distinct : (l ++ [u]).Nodup)
    (hv : ∀ i, UnitV S (v i)) (hd : roots S v D u l) :
    let a := last u l
    let tail := (l ++ [u]).tail
    (allPairs a tail).Nodup ∧
    (∀ rows cols, (rows,cols) ∈ allPairs a tail ↔ blocks tail rows ∧ blocks (a::tail) cols) ∧
    (diagonal (H S v r) u l * factors u (sharp S v D) l)^2 ≤
      n (blockSum (H S v r) a tail) := by
  have hh : last u l :: (l ++ [u]).tail = l ++ [u] := by cases l <;> rfl
  have h := all_pairs (last u l) (l ++ [u]).tail (by rw [hh]; exact distinct)
  have bound := gram_path S v r D u l hv hd
  rw [explicit_sum] at bound
  exact ⟨h.1,h.2,bound⟩

#print axioms global_gram_path
end Tree.Path
