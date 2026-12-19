# Verification report · 19 December 2026

These independent AI-generated checks describe the scope of Verify.lean and verify.py. See [the general audit](GENERAL.md) for subsequent proofs. They do not constitute peer review, establish priority or certify the dissertation as a whole.

## Definition and conventions

I read the supplied setting, witness construction in branches, two-center example in planar, unary energy calculation in small, path recurrences and audit appendix. I checked the definition against [Malkoun v3, equations (9)–(13)](https://arxiv.org/pdf/2508.13472v3), the [Evidence Press release](https://evidencepress.org/releases/tree-amplitude-zeros-path-modulus-bound/) and the [tagged candidate TeX, §§2–5](https://github.com/ipitchford/tree-amplitude-zeros-path-modulus-bound/blob/v0.1.0-candidate/manuscript.tex). I used the tagged source for the linked paper. The candidate already describes a ten-vertex three-fork zero and a path modulus bound. This audit makes no claim to either result.

Orient each edge black to white. Malkoun sums all permutations at each vertex before contracting pairs of half-edges. With conjugate-linear first argument, the alternating contraction of u and Jv is ⟨v,u⟩. Thus the product of Gram entries with black image first and white image second is the conjugate of this contraction. Swapping the colors interchanges the conventions. Real data are unaffected. Every edge occurs once on each side in every tuple, so using unnormalized spinors contributes exactly the product of squared norms as denominator. No factorial division occurs.

## Independent finite evidence

Python constructs the graph from endpoint pairs, checks connectivity on m+1 vertices for m edges, colors it, forms its Gram matrix and iterates a Cartesian product of permutations of edge **indices**. Each product contains one factor per edge. A pair of equal leaf spinors still supplies two distinguishable slots. Bitwise XOR multiplies the four basis monomials after the common radical factors have been squared. Both totals must have vanishing nonconstant coefficients. The verifier uses no message simplification for these examples.

| Witness | Tuples | Nonzero | Numerator | Diagonal product | Quotient |
|---|---:|---:|---:|---:|---:|
| Three forks | 1296 | 1296 | 0 | 16777216 | 0 |
| Two centers | 576 | 576 | 831168 | 1690000 | 3996/8125 |
| Caterpillar | 7776 | 1956 | 0 | 275365888 | 0 |
| Altered leaf | 7776 | 904 | 4956585984 | 275365888 | 18 |

All four agree with [Appendix A](thesis/audit.tex). Changing the final positive-side leaf to Jc preserves the denominator and destroys the zero. A zero spinor and a disconnected edge list are rejected. The denominator for the caterpillar can also be checked by hand. There are five factors per side with squared norm 10 ∓ 6√2, one of those multiplied by four, and the central leaf contributes one. The result is 16 × 28⁵.

## Paths

The Python implementation compares the alternating J-spinor message with the rotating-frame scalar recurrence. It conjugates the terminal coefficient at odd indices to obtain A. The direct sum with vertex zero black then gives the conjugate of A. All eight real parts match the eight-digit appendix table. For 3, 4, 8, 11 and 13 turns, explicit adjacent swaps reproduce the complex value after this conjugation, with maximum discrepancy below 5 × 10⁻¹³ on this run.

One precision detail did not reproduce verbatim. At δ = 0.01 and 276 turns, the binary64 scalar recurrence differed from the message by 2.137 × 10⁻¹² in real part. This exceeds the appendix's reported 2 × 10⁻¹² for its separate run. Evaluating the scalar recurrence using 50-digit Decimal arithmetic and Taylor sine and cosine at the same floating-point inputs reduced this real discrepancy to 6.8 × 10⁻¹⁶. The checks require complex errors below 5 × 10⁻¹² for binary64 and 2 × 10⁻¹² for the higher-precision comparison. The printed illustration survives. This is numerical evidence, with no interval enclosure or claim of optimal length.

## Formal scope and correspondence

The slot orders below specify the entire real Gram sum in Verify.lean. Degree-one vertices have only the identity permutation.

* For the caterpillar, label the center (e, c−, c+). On each side label the inner vertex (c, Jc, a), the outer vertex (a, c, w), and set a = c + √3 Jc. The last slot w is c except for the altered positive side. The two edges called c at the outer vertex have their own distinct leaf endpoints. The five factors of arm are the center link, inner pendant, inner–outer link and two outer pendants. The remaining factor is the central leaf. All products use real dot products so transposing the endpoints changes nothing.
* For the two centers, the first slots are joined. Each of the other two slots leads to a bivalent vertex with ordered slots (incoming, pendant). The sign for the second half reverses the second coordinate of every spinor there. The function bend supplies both edge factors on a length-two arm.
* A local permutation is its ordered tuple of images in Fin 3 or Fin 2. The local lemmas check membership iff images are distinct, coverage of every target and no repetition in the list. The product lemma proves membership and absence of duplication under Cartesian product. The resulting nested sums iterate exactly these independent choices. No equivalence classes of equal spinors are collapsed. Restricting a block-preserving permutation to each disjoint incidence block, or taking the union of those restrictions, gives the correspondence to the global permutation pair on paper. Lean works directly with the numbered local slots. There is no separate formal graph parser or global group isomorphism.
* Even for the zero, the defining expression sums actual permutation products. To reduce kernel memory the proof pulls the first two factors independent of the right-side choice out of the innermost sum. This follows by induction from distributivity in the four integer coordinates. The Python verifier instead visits every tuple explicitly.

## Four-vertex correction

An earlier version compared incoming messages before the degree-two centroid update. The raw path spinors (1,−4), (1,0), (1,1) give products 34, 17, 2 and −3 (in some order). The normalized sum is 50/34 = 25/17 < 3/2. With the cut attempted at the first interior vertex the left leaf has (p,q) = (1,0) in its own frame and the right arm has (r,s) = (3/2,1/2) in the middle-edge frame. Thus that earlier comparison fails. This is a regression against the intermediate bound. The modulus here still exceeds one.

To compare energies, first perform the unary update across that vertex. In the middle-edge frame the updated left message is (18/17,−4/17), and the right message is (3/2,1/2). Their pairing is 25/17. In general, once both messages refer to the **same edge**, reverse triangle and Cauchy–Schwarz give the lower bound pr−qs. For p≥q≥0 and r≥s≥0 it is nonnegative, and its square exceeds the product of the two energies by (ps−qr)². The unary energy inequality is needed to relate the updated energy to the old one. [Chapter 3](thesis/small.tex) now records this regression and applies the common-edge comparison after updating.

## Proof boundary and replay

Verify.lean uses the [Lean decision procedure](https://lean-lang.org/doc/reference/latest/Tactic-Proofs/Tactic-Reference/) with kernel reduction. The local slot enumerations, exact sums for both 12-vertex cases, their common nonzero diagonal value and the 10-vertex two-center numerator and denominator are checked in Lean. The four-vertex regression is also checked. The three-fork row and counts of nonzero terms were checked in Python only.

The evaluation lemmas send the four integer coordinates into any commutative ring with chosen u² = 2 and v² = 3 and prove that constants, addition and multiplication are preserved. This suffices for the division-free computation. Specialization to positive real roots, the real inner product, nonzero integer denominators in the reals and the final normalized quotients are mathematical interpretations outside the file. No construction of an abstract number field or proof of independence of the four basis elements is needed to deduce vanishing from the zero tuple.

The general lemmas check the constant-matrix recurrence under the off-diagonal product hypothesis, and the unary energy matrix entries, trace and determinant under hH = s(1−s). They do not prove the passage from spinors to the transfer matrix, the Hermitian spectral bounds, or a spatial path theorem. The common-cut comparison concerns real ordered ring arithmetic after reduction to nonnegative scalar data. Its geometric use still requires the message and energy arguments above.

The audit excludes any formal derivation from Malkoun's tensor symmetrization, existence of distinct spatial realizations, universal lower bounds, smallest orders, equality classifications, asymptotics, and the rest of the draft. The related 39-index example is independent. The finite computations cannot certify any of those further claims.

The Lean 4.36.0 runs print only propext, Classical.choice and Quot.sound, or a subset, for the audited theorems. The diagonal check has no axiom dependencies. See axioms.txt for each declaration. The replay compares the full output with that record. No compiled evaluator or external arithmetic table is trusted.
