/-
  ThresholdIdealism.lean

  Companion formalization for
  "Threshold Idealism and the Limits of Oracle Computation: Temporal
   Attractors, Universal Search, and a Machine-Checked Account of What a
   Constructive Proof of P = NP Would Require".

  Lean 4 core only: no Mathlib, no `sorry`, and no axioms beyond the three
  standard ones (propext, Classical.choice, Quot.sound); see the audit in §8.
  Checked with Lean 4.37.1.

  WHAT IS PROVED HERE
    1. Search-to-decision for SAT: with a correct SAT decision oracle, a
       satisfying assignment is found with at most n + 1 oracle calls.
    2. A correct (exponential-time) SAT decision oracle exists, so (1) is
       not vacuous.
    3. A verifying wrapper is sound for an ARBITRARY oracle.
    4. No finite list of black-box tests certifies an oracle correct.
    5. Universal (Levin) search in an abstract step-counting model:
       soundness, completeness, and the 2^(i+3) * t overhead bound.

  WHAT IS NOT PROVED HERE
    Nothing in this file defines Turing machines, polynomial time, P or NP.
    This file does not prove P = NP, and it does not prove P ≠ NP.
-/

namespace ThresholdIdealism

/-! ## 0. Elementary logic (retained from the first draft) -/

/-- One counterexample refutes a universal claim. -/
theorem counterexample {α : Type} {p : α → Prop}
    (h : ∃ x, ¬ p x) : ¬ (∀ x, p x) := by
  intro all
  obtain ⟨x, hx⟩ := h
  exact hx (all x)

/-- A transcript cannot distinguish two predicates that agree on its domain. -/
theorem transcript_agreement {α : Type} (tested : α → Prop)
    (p q : α → Bool) (h : ∀ x, tested x → p x = q x)
    (x : α) (hx : tested x) : p x = q x := h x hx

/-! ## 1. Propositional formulas in conjunctive normal form -/

/-- A literal: variable index and a negation flag. -/
structure Lit where
  var : Nat
  neg : Bool
deriving DecidableEq, Repr

abbrev Clause := List Lit
abbrev CNF := List Clause
abbrev Assignment := Nat → Bool

def evalLit (a : Assignment) (l : Lit) : Bool := a l.var != l.neg
def evalClause (a : Assignment) (c : Clause) : Bool := c.any (evalLit a)
def evalCNF (a : Assignment) (f : CNF) : Bool := f.all (evalClause a)

def Satisfiable (f : CNF) : Prop := ∃ a : Assignment, evalCNF a f = true

/-- A decision oracle is correct if it answers `true` exactly on satisfiable formulas. -/
def Correct (O : CNF → Bool) : Prop := ∀ f, O f = true ↔ Satisfiable f

/-- All variables of `f` have index below `n`. -/
def VarsBelow (n : Nat) (f : CNF) : Prop := ∀ c ∈ f, ∀ l ∈ c, l.var < n

/-- The unit clause forcing variable `v` to take value `b`. -/
def unitClause (v : Nat) (b : Bool) : Clause := [⟨v, !b⟩]

theorem evalCNF_cons (a : Assignment) (c : Clause) (f : CNF) :
    evalCNF a (c :: f) = (evalClause a c && evalCNF a f) := by
  simp [evalCNF]

theorem evalClause_unit (a : Assignment) (v : Nat) (b : Bool) :
    evalClause a (unitClause v b) = true ↔ a v = b := by
  cases b <;> cases h : a v <;> simp [evalClause, unitClause, evalLit, h]

theorem evalClause_congr {n : Nat} {c : Clause} (hc : ∀ l ∈ c, l.var < n)
    {a b : Assignment} (h : ∀ v, v < n → a v = b v) :
    evalClause a c = evalClause b c := by
  induction c with
  | nil => rfl
  | cons l c ih =>
    have hl : l.var < n := hc l (by simp)
    have ih' := ih (fun l' hl' => hc l' (by simp [hl']))
    simp only [evalClause, List.any_cons, evalLit] at ih' ⊢
    rw [h _ hl, ih']

/-- The value of a formula depends only on the variables it mentions. -/
theorem evalCNF_congr {n : Nat} {f : CNF} (hf : VarsBelow n f)
    {a b : Assignment} (h : ∀ v, v < n → a v = b v) :
    evalCNF a f = evalCNF b f := by
  induction f with
  | nil => rfl
  | cons c f ih =>
    have hc : ∀ l ∈ c, l.var < n := hf c (by simp)
    have ih' := ih (fun c' hc' => hf c' (by simp [hc']))
    rw [evalCNF_cons, evalCNF_cons, evalClause_congr hc h, ih']

/-! ## 2. Oracle computations with explicit query counting -/

/-- A computation that may query a SAT decision oracle. -/
inductive Query (α : Type) where
  | done : α → Query α
  | ask : CNF → (Bool → Query α) → Query α

namespace Query

/-- Run a computation against the oracle `O`. -/
def run {α : Type} (O : CNF → Bool) : Query α → α
  | .done a => a
  | .ask f k => (k (O f)).run O

/-- Number of oracle calls made when running against `O`. -/
def calls {α : Type} (O : CNF → Bool) : Query α → Nat
  | .done _ => 0
  | .ask f k => (k (O f)).calls O + 1

def map {α β : Type} (h : α → β) : Query α → Query β
  | .done a => .done (h a)
  | .ask f k => .ask f fun s => (k s).map h

theorem run_map {α β : Type} (O : CNF → Bool) (h : α → β) (q : Query α) :
    (q.map h).run O = h (q.run O) := by
  induction q with
  | done a => rfl
  | ask f k ih => simp [map, run, ih]

theorem calls_map {α β : Type} (O : CNF → Bool) (h : α → β) (q : Query α) :
    (q.map h).calls O = q.calls O := by
  induction q with
  | done a => rfl
  | ask f k ih => simp [map, calls, ih]

end Query

/-! ## 3. Search-to-decision (self-reducibility of SAT) -/

/-- Fix the listed variables one at a time, asking one oracle question each. -/
def fixVars : List Nat → CNF → Assignment → Query Assignment
  | [], _, acc => .done acc
  | v :: vs, g, acc =>
    .ask (unitClause v false :: g) fun s =>
      fixVars vs (unitClause v (!s) :: g) (fun x => if x = v then !s else acc x)

theorem fixVars_calls (O : CNF → Bool) :
    ∀ (vs : List Nat) (g : CNF) (acc : Assignment),
      (fixVars vs g acc).calls O = vs.length
  | [], _, _ => rfl
  | v :: vs, g, acc => by
    simp [fixVars, Query.calls, fixVars_calls O vs]

/-- Invariant of the prefix-fixing loop: the constrained formula stays satisfiable,
and some satisfying assignment agrees with the output on every processed variable. -/
theorem fixVars_spec (O : CNF → Bool) (hO : Correct O) :
    ∀ (vs : List Nat) (g : CNF) (acc : Assignment) (dn : List Nat),
      Satisfiable g →
      (∀ a, evalCNF a g = true → ∀ w ∈ dn, a w = acc w) →
      ∃ a, evalCNF a g = true ∧
        ∀ w, (w ∈ dn ∨ w ∈ vs) → a w = (fixVars vs g acc).run O w
  | [], g, acc, dn, ⟨a, ha⟩, hacc =>
    ⟨a, ha, fun w hw => by
      rcases hw with h | h
      · exact hacc a ha w h
      · cases h⟩
  | v :: vs, g, acc, dn, hsat, hacc => by
    simp only [fixVars, Query.run]
    generalize hs : O (unitClause v false :: g) = s
    have hsat' : Satisfiable (unitClause v (!s) :: g) := by
      cases s with
      | true => exact (hO _).mp hs
      | false =>
        obtain ⟨a, ha⟩ := hsat
        refine ⟨a, ?_⟩
        rw [evalCNF_cons, Bool.and_eq_true]
        refine ⟨?_, ha⟩
        rw [evalClause_unit]
        cases hav : a v with
        | true => rfl
        | false =>
          have hs' : Satisfiable (unitClause v false :: g) :=
            ⟨a, by
              rw [evalCNF_cons, Bool.and_eq_true]
              exact ⟨(evalClause_unit a v false).mpr hav, ha⟩⟩
          have ht := (hO _).mpr hs'
          rw [hs] at ht
          cases ht
    have hacc' : ∀ a, evalCNF a (unitClause v (!s) :: g) = true →
        ∀ w ∈ v :: dn, a w = (fun x => if x = v then !s else acc x) w := by
      intro a ha w hw
      rw [evalCNF_cons, Bool.and_eq_true] at ha
      have hv : a v = !s := (evalClause_unit a v (!s)).mp ha.1
      by_cases hwv : w = v
      · subst hwv; simp [hv]
      · rcases List.mem_cons.mp hw with h | h
        · exact absurd h hwv
        · simp only [hwv, ite_false]
          exact hacc a ha.2 w h
    obtain ⟨a, ha, hagree⟩ :=
      fixVars_spec O hO vs _ _ (v :: dn) hsat' hacc'
    rw [evalCNF_cons, Bool.and_eq_true] at ha
    refine ⟨a, ha.2, fun w hw => hagree w ?_⟩
    rcases hw with h | h
    · exact Or.inl (List.mem_cons_of_mem _ h)
    · rcases List.mem_cons.mp h with h | h
      · exact Or.inl (by simp [h])
      · exact Or.inr h

/-- The search procedure: one call to decide satisfiability, then one call per variable. -/
def findWitness (n : Nat) (f : CNF) : Query (Option Assignment) :=
  .ask f fun s =>
    if s then (fixVars (List.range n) f (fun _ => false)).map some
    else .done none

/-- **Query bound.** For every oracle, correct or not, at most `n + 1` calls are made. -/
theorem findWitness_calls_le (O : CNF → Bool) (n : Nat) (f : CNF) :
    (findWitness n f).calls O ≤ n + 1 := by
  simp only [findWitness, Query.calls]
  cases O f <;> simp [Query.calls, Query.calls_map, fixVars_calls]

/-- **Witness extraction.** With a correct oracle, a satisfiable formula over variables
`0, …, n-1` yields a satisfying assignment. -/
theorem findWitness_sat (O : CNF → Bool) (hO : Correct O) {n : Nat} {f : CNF}
    (hf : VarsBelow n f) (hsat : Satisfiable f) :
    ∃ a, (findWitness n f).run O = some a ∧ evalCNF a f = true := by
  have hOf : O f = true := (hO f).mpr hsat
  obtain ⟨a, ha, hagree⟩ :=
    fixVars_spec O hO (List.range n) f (fun _ => false) [] hsat
      (fun _ _ w hw => by cases hw)
  refine ⟨(fixVars (List.range n) f (fun _ => false)).run O, ?_, ?_⟩
  · simp [findWitness, Query.run, hOf, Query.run_map]
  · rw [← ha]
    exact evalCNF_congr hf
      (fun v hv => (hagree v (Or.inr (List.mem_range.mpr hv))).symm)

/-- With a correct oracle, an unsatisfiable formula is reported as such. -/
theorem findWitness_unsat (O : CNF → Bool) (hO : Correct O) (n : Nat) {f : CNF}
    (h : ¬ Satisfiable f) : (findWitness n f).run O = none := by
  have hOf : O f = false := by
    cases hc : O f with
    | false => rfl
    | true => exact absurd ((hO f).mp hc) h
  simp [findWitness, Query.run, hOf]

/-- Search with a final check of the candidate assignment. -/
def findVerified (n : Nat) (f : CNF) : Query (Option Assignment) :=
  (findWitness n f).map fun r => r.filter fun a => evalCNF a f

/-- **Unconditional soundness.** Whatever the oracle does, a returned assignment
satisfies the formula. An incorrect oracle can cause failure, never a false witness. -/
theorem findVerified_sound (O : CNF → Bool) (n : Nat) (f : CNF) (a : Assignment)
    (h : (findVerified n f).run O = some a) : evalCNF a f = true := by
  rw [findVerified, Query.run_map] at h
  exact (Option.filter_eq_some_iff.mp h).2

theorem findVerified_calls_le (O : CNF → Bool) (n : Nat) (f : CNF) :
    (findVerified n f).calls O ≤ n + 1 := by
  rw [findVerified, Query.calls_map]
  exact findWitness_calls_le O n f

theorem findVerified_sat (O : CNF → Bool) (hO : Correct O) {n : Nat} {f : CNF}
    (hf : VarsBelow n f) (hsat : Satisfiable f) :
    ∃ a, (findVerified n f).run O = some a ∧ evalCNF a f = true := by
  obtain ⟨a, hrun, ha⟩ := findWitness_sat O hO hf hsat
  refine ⟨a, ?_, ha⟩
  rw [findVerified, Query.run_map, hrun]
  simp [Option.filter, ha]

/-! ## 4. A correct oracle exists: exhaustive search (exponential time) -/

/-- All `2^n` assignments to variables `0, …, n-1` (other variables set to `false`). -/
def assignments : Nat → List Assignment
  | 0 => [fun _ => false]
  | n + 1 =>
    (assignments n).flatMap fun a =>
      [fun x => if x = n then false else a x,
       fun x => if x = n then true else a x]

theorem assignments_length : ∀ n, (assignments n).length = 2 ^ n
  | 0 => rfl
  | n + 1 => by
    have ih := assignments_length n
    simp only [assignments, List.length_flatMap, List.length_cons, List.length_nil]
    have hconst : ∀ (l : List Assignment),
        (l.map fun _ => 0 + 1 + 1).sum = 2 * l.length := by
      intro l
      induction l with
      | nil => rfl
      | cons x xs ihx => simp only [List.map_cons, List.sum_cons, List.length_cons, ihx]; omega
    rw [hconst, ih, Nat.pow_succ]; omega

theorem assignments_complete (a : Assignment) :
    ∀ n, ∃ b ∈ assignments n, ∀ v, v < n → b v = a v
  | 0 => ⟨fun _ => false, by simp [assignments], fun v h => absurd h (Nat.not_lt_zero v)⟩
  | n + 1 => by
    obtain ⟨b, hb, hagree⟩ := assignments_complete a n
    refine ⟨fun x => if x = n then a n else b x, ?_, ?_⟩
    · simp only [assignments, List.mem_flatMap]
      refine ⟨b, hb, ?_⟩
      cases a n <;> simp
    · intro v hv
      by_cases h : v = n
      · simp [h]
      · simp only [h, ite_false]
        exact hagree v (by omega)

def clauseBound (c : Clause) : Nat := c.foldr (fun l m => max (l.var + 1) m) 0
def bound (f : CNF) : Nat := f.foldr (fun c m => max (clauseBound c) m) 0

theorem lt_clauseBound : ∀ (c : Clause) (l : Lit), l ∈ c → l.var < clauseBound c
  | [], _, h => by cases h
  | l' :: c, l, h => by
    simp only [clauseBound, List.foldr_cons]
    rcases List.mem_cons.mp h with h | h
    · subst h; omega
    · have ih := lt_clauseBound c l h
      simp only [clauseBound] at ih
      omega

theorem varsBelow_bound : ∀ f : CNF, VarsBelow (bound f) f
  | [], _, h => by cases h
  | c' :: f, c, h => by
    intro l hl
    simp only [bound, List.foldr_cons]
    rcases List.mem_cons.mp h with h | h
    · subst h
      have := lt_clauseBound c l hl
      omega
    · have ih := varsBelow_bound f c h l hl
      simp only [bound] at ih
      omega

/-- Exhaustive search over all assignments to the variables that occur. -/
def bruteOracle (f : CNF) : Bool :=
  (assignments (bound f)).any fun a => evalCNF a f

/-- The exhaustive oracle is correct, so the hypothesis `Correct O` is satisfiable. -/
theorem bruteOracle_correct : Correct bruteOracle := by
  intro f
  constructor
  · intro h
    obtain ⟨a, _, ha⟩ := List.any_eq_true.mp h
    exact ⟨a, ha⟩
  · intro ⟨a, ha⟩
    obtain ⟨b, hb, hagree⟩ := assignments_complete a (bound f)
    refine List.any_eq_true.mpr ⟨b, hb, ?_⟩
    rw [← ha]
    exact evalCNF_congr (varsBelow_bound f) hagree

/-- End-to-end instance: exhaustive search plus self-reduction finds witnesses. -/
theorem brute_search_finds {f : CNF} (hsat : Satisfiable f) :
    ∃ a, (findVerified (bound f) f).run bruteOracle = some a ∧ evalCNF a f = true :=
  findVerified_sat bruteOracle bruteOracle_correct (varsBelow_bound f) hsat

/-! ## 5. Finite black-box testing cannot certify an oracle -/

theorem length_le_sum_of_mem :
    ∀ (ts : List CNF) (t : CNF), t ∈ ts → t.length ≤ (ts.map List.length).sum
  | [], _, h => by cases h
  | t' :: ts, t, h => by
    simp only [List.map_cons, List.sum_cons]
    rcases List.mem_cons.mp h with h | h
    · subst h; omega
    · have := length_le_sum_of_mem ts t h
      omega

/-- **Finite-test limitation.** For any finite list of test formulas there is an oracle
that agrees with a correct one on every test and is nevertheless incorrect. -/
theorem finite_tests_insufficient (O : CNF → Bool) (hO : Correct O) (tests : List CNF) :
    ∃ O' : CNF → Bool, (∀ t ∈ tests, O' t = O t) ∧ ¬ Correct O' := by
  let f0 : CNF := List.replicate ((tests.map List.length).sum + 1) []
  refine ⟨fun f => if f = f0 then !(O f) else O f, ?_, ?_⟩
  · intro t ht
    have hne : t ≠ f0 := by
      intro h
      have hlen := length_le_sum_of_mem tests t ht
      rw [h] at hlen
      simp only [f0, List.length_replicate] at hlen
      omega
    simp [hne]
  · intro hC
    have h1 := hC f0
    have h2 := hO f0
    simp only [ite_true] at h1
    cases h : O f0 with
    | true =>
      rw [h] at h1
      have := h1.mpr (h2.mp h)
      cases this
    | false =>
      rw [h] at h1
      have := h2.mpr (h1.mp rfl)
      rw [h] at this
      cases this

/-! ## 6. Universal (Levin) search in an abstract step-counting model -/

section Universal

variable {X W : Type}

/-- `prog i x t` is the output of the `i`-th candidate procedure on input `x`
when it is allowed `t` steps (`none` if it has not halted with an output). -/
abbrev Programs (X W : Type) := Nat → X → Nat → Option W

/-- More fuel never changes an output already produced. -/
def Monotone (prog : Programs X W) : Prop :=
  ∀ i x t w, prog i x t = some w → ∀ t', t ≤ t' → prog i x t' = some w

/-- Phase `k`: run program `i` for `2^(k-i)` steps, for `i = 0, …, k`, and return
the first output that passes the verifier. -/
def phase (prog : Programs X W) (V : X → W → Bool) (x : X) (k : Nat) : Option W :=
  (List.range (k + 1)).findSome? fun i => (prog i x (2 ^ (k - i))).filter (V x)

/-- Universal search restricted to phases `0, …, K-1`. -/
def usearch (prog : Programs X W) (V : X → W → Bool) (x : X) (K : Nat) : Option W :=
  (List.range K).findSome? (phase prog V x)

theorem phase_sound (prog : Programs X W) (V : X → W → Bool) (x : X) (k : Nat) (w : W)
    (h : phase prog V x k = some w) : V x w = true := by
  obtain ⟨i, _, hi⟩ := List.exists_of_findSome?_eq_some h
  exact (Option.filter_eq_some_iff.mp hi).2

/-- **Soundness of universal search**, with no assumption on the programs. -/
theorem usearch_sound (prog : Programs X W) (V : X → W → Bool) (x : X) (K : Nat) (w : W)
    (h : usearch prog V x K = some w) : V x w = true := by
  obtain ⟨k, _, hk⟩ := List.exists_of_findSome?_eq_some h
  exact phase_sound prog V x k w hk

theorem phase_complete (prog : Programs X W) (V : X → W → Bool) (hmono : Monotone prog)
    {x : X} {i t k : Nat} {w : W} (h : prog i x t = some w) (hv : V x w = true)
    (hik : i ≤ k) (ht : t ≤ 2 ^ (k - i)) : (phase prog V x k).isSome = true := by
  rw [phase, List.findSome?_isSome_iff]
  refine ⟨i, List.mem_range.mpr (by omega), ?_⟩
  rw [hmono i x t w h _ ht]
  simp [Option.filter, hv]

/-- **Completeness.** If program `i` outputs a valid witness within `t ≤ 2^L` steps,
universal search succeeds by phase `i + L`. -/
theorem usearch_complete (prog : Programs X W) (V : X → W → Bool) (hmono : Monotone prog)
    {x : X} {i t L : Nat} {w : W} (h : prog i x t = some w) (hv : V x w = true)
    (ht : t ≤ 2 ^ L) : (usearch prog V x (i + L + 1)).isSome = true := by
  rw [usearch, List.findSome?_isSome_iff]
  refine ⟨i + L, List.mem_range.mpr (by omega), ?_⟩
  exact phase_complete prog V hmono h hv (by omega) (by simpa using ht)

end Universal

/-- Sum of the budgets `2^(m-i)` for `i = 0, …, n-1`. -/
def budgetSum (m n : Nat) : Nat := ((List.range n).map fun i => 2 ^ (m - i)).sum

theorem budgetSum_succ (m n : Nat) : budgetSum m (n + 1) = budgetSum m n + 2 ^ (m - n) := by
  simp [budgetSum, List.range_succ]

theorem budgetSum_shift : ∀ n m, n ≤ m + 1 → budgetSum (m + 1) n = 2 * budgetSum m n
  | 0, _, _ => by simp [budgetSum]
  | n + 1, m, h => by
    rw [budgetSum_succ, budgetSum_succ, budgetSum_shift n m (by omega)]
    have hexp : m + 1 - n = (m - n) + 1 := by omega
    rw [hexp, Nat.pow_succ]
    omega

/-- Steps simulated in phase `k`: exactly the fuel handed out by `phase`. -/
def phaseWork (k : Nat) : Nat := budgetSum k (k + 1)

theorem phaseWork_succ (k : Nat) : phaseWork (k + 1) = 2 * phaseWork k + 1 := by
  unfold phaseWork
  rw [budgetSum_succ, budgetSum_shift (k + 1) k (by omega)]
  simp

theorem phaseWork_eq : ∀ k, phaseWork k + 1 = 2 ^ (k + 1)
  | 0 => by simp [phaseWork, budgetSum]
  | k + 1 => by
    have ih := phaseWork_eq k
    rw [phaseWork_succ, Nat.pow_succ]
    omega

/-- Steps simulated in phases `0, …, k` together. -/
def totalWork : Nat → Nat
  | 0 => phaseWork 0
  | k + 1 => totalWork k + phaseWork (k + 1)

theorem totalWork_eq : ∀ k, totalWork k + k + 3 = 2 ^ (k + 2)
  | 0 => by simp [totalWork, phaseWork, budgetSum]
  | k + 1 => by
    have ih := totalWork_eq k
    have hp := phaseWork_eq (k + 1)
    simp only [totalWork]
    have hpow : 2 ^ (k + 1 + 2) = 2 * 2 ^ (k + 2) := by
      rw [Nat.pow_succ, Nat.mul_comm]
    have hpow' : 2 ^ (k + 1 + 1) = 2 ^ (k + 2) := rfl
    rw [hpow]
    rw [hpow'] at hp
    omega

theorem totalWork_lt (k : Nat) : totalWork k < 2 ^ (k + 2) := by
  have := totalWork_eq k
  omega

/-- Arithmetic core of Levin's bound: for `t ≥ 1` there is `L` with `t ≤ 2^L` such that
all phases up to `i + L` together simulate fewer than `2^(i+3) * t` steps. -/
theorem levin_arith (i t : Nat) (ht : 0 < t) :
    ∃ L, t ≤ 2 ^ L ∧ totalWork (i + L) < 2 ^ (i + 3) * t := by
  refine ⟨t.log2 + 1, Nat.le_of_lt Nat.lt_log2_self, ?_⟩
  have h1 : totalWork (i + (t.log2 + 1)) < 2 ^ (i + (t.log2 + 1) + 2) := totalWork_lt _
  have h2 : 2 ^ t.log2 ≤ t := Nat.log2_self_le (by omega)
  have h3 : 2 ^ (i + (t.log2 + 1) + 2) = 2 ^ (i + 3) * 2 ^ t.log2 := by
    rw [← Nat.pow_add]
    congr 1
    omega
  rw [h3] at h1
  exact Nat.lt_of_lt_of_le h1 (Nat.mul_le_mul_left _ h2)

/-- **Levin's overhead bound (abstract step model).** If the `i`-th program outputs a valid
witness for `x` within `t ≥ 1` steps, then universal search succeeds within its first
`K + 1` phases, and those phases simulate fewer than `2^(i+3) * t` program steps in total. -/
theorem usearch_optimal {X W : Type} (prog : Programs X W) (V : X → W → Bool)
    (hmono : Monotone prog) {x : X} {i t : Nat} {w : W}
    (h : prog i x t = some w) (hv : V x w = true) (ht : 0 < t) :
    ∃ K, (usearch prog V x (K + 1)).isSome = true ∧ totalWork K < 2 ^ (i + 3) * t := by
  obtain ⟨L, hL, hwork⟩ := levin_arith i t ht
  exact ⟨i + L, usearch_complete prog V hmono h hv hL, hwork⟩

/-! ## 7. Executable checks -/

/-- (x0 ∨ x1) ∧ (¬x0 ∨ x2) ∧ (¬x1 ∨ ¬x2) -/
def example1 : CNF :=
  [[⟨0, false⟩, ⟨1, false⟩], [⟨0, true⟩, ⟨2, false⟩], [⟨1, true⟩, ⟨2, true⟩]]

/-- x0 ∧ ¬x0 -/
def example2 : CNF := [[⟨0, false⟩], [⟨0, true⟩]]

#eval ((findVerified 3 example1).run bruteOracle).map fun a => (List.range 3).map a
#eval (findVerified 3 example1).calls bruteOracle
#eval ((findVerified 1 example2).run bruteOracle).map fun a => (List.range 1).map a
#eval (List.range 6).map totalWork

/-! ## 8. Axiom audit -/

#print axioms findWitness_calls_le
#print axioms findWitness_sat
#print axioms findVerified_sound
#print axioms bruteOracle_correct
#print axioms brute_search_finds
#print axioms finite_tests_insufficient
#print axioms usearch_sound
#print axioms usearch_optimal

end ThresholdIdealism
