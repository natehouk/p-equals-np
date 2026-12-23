namespace ThresholdIdealism

theorem counterexample {α : Type} {p : α → Prop}
    (h : ∃ x, ¬ p x) : ¬ (∀ x, p x) := by
  intro all
  obtain ⟨x, hx⟩ := h
  exact hx (all x)

-- A finite transcript cannot distinguish two predicates agreeing on its domain.
theorem transcript_agreement {α : Type} (tested : α → Prop)
    (p q : α → Bool) (h : ∀ x, tested x → p x = q x)
    (x : α) (hx : tested x) : p x = q x := h x hx

-- A perfect decision oracle yields a witness for a finite Boolean search tree.
inductive Tree where
  | leaf : Bool → Tree
  | fork : Tree → Tree → Tree

def sat : Tree → Bool
  | .leaf b => b
  | .fork l r => sat l || sat r

def search : Tree → Option (List Bool)
  | .leaf true => some []
  | .leaf false => none
  | .fork l r =>
    if sat l then (search l).map (fun xs => false :: xs)
    else (search r).map (fun xs => true :: xs)

-- This explicit tree is potentially exponential in a succinct SAT input.
-- No polynomial-time SAT claim is made.
end ThresholdIdealism
