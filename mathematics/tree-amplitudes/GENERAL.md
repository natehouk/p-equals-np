# General verification audit · 19 December 2026

This extends the [finite checks](REPORT.md). It checks the global sum for the caterpillar and proves a sharp arbitrary-rank path result **for supplied Gram data**. It does not certify the full draft. The proofs were developed separately. The references below were compared with draft 2 for publication. Chapter 6 of [the manuscript](thesis/paths.tex) starts with a matrix, so its hypotheses differ from the formal inputs.

## Global permutation sum for the caterpillar

The target is the cross sum in [Chapter 1](thesis/setting.tex), based on [Malkoun, Eq. (13)](https://arxiv.org/pdf/2508.13472v3) and [the candidate paper, Eq. (4.1)](https://github.com/ipitchford/tree-amplitude-zeros-path-modulus-bound/blob/v0.1.0-candidate/manuscript.tex). Use black images first and white images second. Conjugation is immaterial for these real spinors.

In Global.lean a layout assigns each nonsingleton vertex a block of numbered slots. It gives inverse lookups between slots and their edges. Edges outside these blocks each have a separate singleton block. The abstract lemma covers any common slot type within a layout and any set of blocks, with no finiteness hypothesis. For the caterpillar all nonsingleton blocks have size three.

* Tree.Blocks.lift_ok proves that local bijections assemble to a global bijection preserving the block of every edge. lift_inj proves uniqueness. restrict_lift recovers bijections from **any** such global function. The restriction proof uses ordinary classical choice of a slot from an existence proof. No counting argument is needed.
* Tree.Cat.enumeration uses those lemmas and the first audit's local enumeration. It proves that the mapped list of global pairs has no duplicates and contains precisely the pairs of allowed functions on Fin 11. The number of choices is 6 × 36 × 36 = 7,776. Equal spinors never merge slots.
* Tree.Cat.gram_product identifies the product of all eleven global Gram entries with the local summand for every tuple and both leaf states. It uses symmetry of the real dot product where the earlier code reversed endpoints. Tree.Cat.bridge distributes the list sums and proves equality with the old sum. The two sides use the same parenthesization of the eleven factors.
* Tree.Cat.certificate proves the global numerator is zero, or 4,956,585,984 after the leaf change. Both diagonal products equal the nonzero integer tuple 275,365,888. The corresponding normalized values are 0 and 18.

The incidence numbering is explicit. Black triples are (0,1,6), (3,4,5), (8,9,10). White triples are (1,2,3), (6,7,8). All other blocks are singletons. Edge 0 is the central leaf. Edges 1–5 and 6–10 are the two arms in the order center link, inner pendant, inner–outer link, two outer pendants. These match the center and two arms in the [Chapter 2 diagram](thesis/branches.tex). The transcription is external to Lean. This proof targets that witness. The two-center and four-vertex code retain their first-audit scope.

## Path theorem and hypotheses

The main entry point is Tree.Path.global_gram_path in Colors.lean. In ordinary complex notation, supply unit vectors vᵢ with arbitrary real scales rᵢ and define Hᵢⱼ = rᵢrⱼ ⟨vᵢ,vⱼ⟩. For each adjacent pair let s = |⟨vᵢ,vⱼ⟩|² and choose D ≥ 0 satisfying D² = 1 − s + s². Write P for the diagonal product and G for the product of the factors s + D. The proof gives

    (P G)² ≤ |sum over all path permutation pairs of ∏ᵢ H[π(i),τ(i)]|².

The result includes one-edge paths. Edge labels in the path must be distinct for the global enumeration, while their vectors may coincide. The sum uses the newest edge first. The row color fixes that leading edge. Interchanging colors conjugates the sum for Hermitian data.

The proof is independent of dimension. Complex scalars are pairs over a linearly ordered commutative ring, with explicit arithmetic. The Space structure takes an inner product, a two-vector linear combination, Hermitian symmetry, linearity in the second argument and Cauchy–Schwarz. These are standard inner-product properties. No path estimate is a structure field. The root condition is required only on consecutive pairs. Tree.Path.ratio verifies |Hᵢⱼ|² = Hᵢᵢ Hⱼⱼ s. This translates to the manuscript's normalized overlap when the diagonal entries are positive.

### From permutations to a message

Path.lean enumerates a Boolean per junction and proves exactness by length, including no duplicate bit strings. In Colors.lean the predicate blocks describes the two permissible orders at each consecutive pair and the forced order at a trailing singleton. all_pairs proves completeness and uniqueness of the **independent** row and column choices with the leading row fixed. The two colors use alternating junctions. permutation proves the chosen lists are permutations. colors identifies the two projections of each index-pair list. explicit_sum proves equality with the sum of products formed by zipping the global image lists.

For the free terminal slot t, summing the products gives a real scale times ⟨vₜ,m⟩. The proof in expansion proceeds by splitting at the newest bit and transposing the shorter list of index pairs. The transpose conjugates its product. With previous vector a and new vector c, the resulting update is

    m′ = conjugate(⟨a,m⟩) c + conjugate(⟨c,m⟩) a.

Closing the slot gives precisely the product of the original diagonal entries as scale, by weights. This proves the path-specific sum-to-message connection directly. It does not require the general branching recursion.

### Sharp energy estimate

Set x = ⟨a,m⟩, y = ⟨c,m⟩, z = ⟨a,c⟩, M = ⟨m,m⟩, s = |z|² and E = 2|x|² − M. Tree.Path.projection applies Cauchy–Schwarz to c − za and m − xa to obtain a nonnegative remainder

    B = (1−s)(M−|x|²) − |y−conjugate(z)x|².

This accounts for directions outside the active span. The update gives E′ = |x + zy|² − (1−s)|y|². With g = s+D the checked squares identity is

    (1+D)(1−s)(E′−g²E)
      = (1+D)g²B + 2s |(1+D)y − g conjugate(z)x|².

For s < 1 this proves the inequality by sign. At s = 1 the prefactor vanishes. The proof uses B ≥ 0 to force y = conjugate(z)x and obtains D = 1, E′ = 4|x|² ≥ 4E. Tree.Path.energy and induction_bound iterate from the initial unit vector. The terminal squared observation dominates energy by Cauchy–Schwarz. gram_path restores the raw scale.

### Equality, real sign and zero diagonal

Sharp.lean proves each gain is at least one and only a zero overlap permits gain one. For P > 0, equality with P² in the squared modulus holds exactly when every adjacent overlap vanishes. The reverse implication uses the exact message observations. A zero diagonal product forces the unnormalized sum itself to vanish by zero_scale.

For real normalized Gram entries, real_bound proves the signed inequality P G ≤ Re F for P > 0. This proof replaces the draft's continuity argument with an induction on signs. If x is real and x′ is the new leading coefficient, real_step proves

    2 x Re(x′) = E + |x|² + |y|² + s M + B.

Energy stays at least one. All other terms are nonnegative, so a positive leading coefficient remains positive. real_observations establishes reality along the path.

## Limits and replay

Specializing the abstract scalar type to the reals and the vector operations to a concrete complex inner-product space is external. So are factorization of a bare positive semidefinite Hermitian matrix into Gram vectors, normalizing its nonzero vectors, choosing a unit direction for a zero vector in an enlarged space, existence of the nonnegative square roots, and taking square roots of the final squared bound. Thus the formal statement accepts **given Gram vectors and roots**, with no rank cap. It does not start from a matrix PSD predicate. The real case assumes real entries for the supplied normalized Gram vectors.

The general Malkoun tensor identity, spatial placement, smallest orders, cone asymptotics and the full branching theory remain outside these proofs. [Chapter 3](thesis/small.tex) now uses the common-edge update and [Appendix A](thesis/audit.tex) records the numerical discrepancy discussed in REPORT.md. No conclusion here is a peer review or priority determination.

Run `bash replay.sh` as described in README.md. The new dependency record covers 28 named results and the first record covers 16. Their printed dependencies are subsets of propext, Classical.choice and Quot.sound. All five modules build with Lean 4.36.0 alone. The code does not invoke an external evaluator or consume computed proof tables.
