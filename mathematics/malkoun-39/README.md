# A connected 39-index example for Malkoun's Conjecture D

Nate Houk

The real part is **−228147982434304** against a proposed lower bound of **2541865828329**. The allowed swaps form one path. The matrix has thirteen orthogonal blocks.

Read the [mathematical proof](proof.md) and [literature and novelty assessment](literature.md). The [Lean source](Counterexample.lean) certifies the Gaussian integer Gram identity and the exact sum. The proof explains the separate complex positive semidefiniteness argument.

## Mock defense

[Slides (PDF)](defense/Defense.pdf) · [Slides (PowerPoint)](defense/Defense.pptx) · [Rehearsal and questions (PDF)](defense/Rehearsal.pdf)

The slides use one-based labels. Reference [5] refers to the verification archive whose source, toolchain and axiom output are unpacked here.

**AI disclosure.** AI assisted with the construction, literature comparison, Lean development, presentation, rehearsal materials and publication text.

## Replay

With elan installed, run the following in this directory.

```sh
lean --version
lean Counterexample.lean > replay.txt && diff -u axioms.txt replay.txt
```

The pinned toolchain is Lean 4.37.1. Only Std is imported. The successful run
produces no differences against the [13 axiom lists](axioms.txt). All are among the standard Lean
axioms `propext`, `Classical.choice`, and `Quot.sound`.

## Reading the statements

Indices are zero-based. Functions on natural numbers encode finite arrays
by restriction to 0 through 38. `Z` uses exact integer real and imaginary
parts with the ordinary complex operations. `A` is block diagonal, alternating
the displayed block and its complex conjugate, starting with

    3     1   1+2i
    1     1   1
    1-2i  1   3

`hermitian` proves conjugate symmetry. `psd` supplies an explicit Gram
certificate. In block k the three columns are (1,1,1), (1,0,0), and
(1,s i,s i), where s is 1 for even k and -1 for odd k. Each block uses its
own three coordinates. The definition `gram` spells out their inner products
with conjugation on the first input and zero across different blocks.
This is a self-contained certificate of positive semidefiniteness. The
standard implication over the complex numbers follows by writing the
quadratic form as the squared norm of the linear combination of these
columns. The file does not develop complex analysis or import Mathlib's
Matrix.PosSemidef.

A valid mask independently switches the 38 edges. `move m false` uses
even-numbered edges (0,1), (2,3), ..., (36,37), and `move m true` uses
odd-numbered edges (1,2), (3,4), ..., (37,38). The absent endpoint in each
partition is fixed by definition. `edge`, `bounded`, `square`, and `closure`
verify the transpositions, domain, inverses, and composition. The empty
mask acts as identity. `connected` proves every vertex is reachable
from 0. By `intersection`, any common permutation fixes each vertex.

`total` branches on each successive edge and pads unused bits with false.
`multiplicity` proves that at depth 38 each valid mask occurs once and
every other mask occurs zero times. `pairExists` and `unique` prove the
bijection with pairs of independently selected color permutations.
Thus the single binary sum in `actualSum` enumerates the Cartesian product
of the two groups. `rows` multiplies the 39 entries A[σ(j),τ(j)] in order.
`regroup` identifies this product with the triple-grouped `prod`.

`localValue` handles a triple with no incoming boundary swap. An outgoing
boundary swap gives zero. Otherwise the four weights are 9, 3, 3, 1+2i,
independent of parity. `factor` eliminates the first selected boundary
and evaluates the remaining sum recursively, giving (16+2i)^13.
`value` and `rhs` check the exact totals. `actualSum` proves the strict
reverse inequality with real parts -228147982434304 and 2541865828329.
The right side is the diagonal product because the intersection is trivial.
