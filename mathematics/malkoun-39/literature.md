# Literature and scope

Joseph Malkoun’s [Finite graphs and configurations of points](https://arxiv.org/abs/2508.13472) develops graph amplitudes and proposes the matrix inequality D as a sufficient condition for the tree real-part conjecture C. His [MathOverflow question 480580](https://mathoverflow.net/questions/480580) gives the two-partition formulation and explains how the discrete and single-part partitions recover Marcus’s permanent inequality. Refuting D alone leaves the geometric question open logically, since configurations impose extra conditions on the Gram vectors.

## Related counterexamples

* The [trureturing proof for Young subgroups](https://the-omega-institute.github.io/trureturing-mdbook/Problems/malkoun-2025-young-subgroup-conjecture-d.html) already refutes D in Lean. Its 45 indices form fifteen copies of a three-index example. The local sum is $9-i$, and the fifteenth power has negative real part. The [39-index calculation](proof.md) shares this phase mechanism. It uses a different seed and joins triples by alternating pair edges. Orthogonality kills every term that uses a joining edge.
* [aiXiv 2611.01600](https://aixiv.online/abs/2611.01600) reports a failure of C on a path with thirteen vertices and claims validity through twelve vertices. That threshold concerns geometric paths.
* [Evidence Press, *Zeros of tree amplitudes and a modulus bound for paths*](https://evidencepress.org/releases/tree-amplitude-zeros-path-modulus-bound/) reports a real part below one on thirteen vertices and a negative real part on fourteen (§6). A lower bound on the modulus can coexist with both. Corollary 4.1 also reports a real rank-two counterexample to D from a tree.

In the tree construction the **edges** index the matrix. At each vertex the incident edges form one part for its vertex color. On a path these are alternating pairs with singleton ends, and the two groups intersect trivially. With normalized edge vectors the diagonal product is one and Malkoun’s identification gives the amplitude as the permutation sum. Thus the reported path examples correspond to orders **12 and 13**, respectively. Their vertex counts cannot be compared directly to 39 matrix indices.

## Assessment

The value of this example is an explicit connected construction with small Gaussian integers and a short, reproducible calculation using Lean Std. The unrestricted refutation, phase accumulation and smaller connected examples all have precedents. No priority, minimality or independent novelty is claimed. This review checks the linked accounts and distinguishes their statements from the local replay. The other proofs and computational certificates were not independently reproduced here.
