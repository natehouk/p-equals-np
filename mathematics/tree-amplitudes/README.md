# Cancellation and phase in tree amplitudes

[Read draft 2 (PDF)](thesis/Thesis.pdf) · [LaTeX source](thesis/Thesis.tex)

**This is AI-generated research with no external specialist review. Its theorems are proposed. It makes no priority claim.** The problem and permutation sum come from [Joseph Malkoun](https://arxiv.org/abs/2508.13472). The [anonymous candidate paper](https://github.com/ipitchford/tree-amplitude-zeros-path-modulus-bound/tree/v0.1.0-candidate) previously gave the ten-vertex zero and the two-dimensional path modulus bound.

## What the checks establish

* [General Lean proofs](GENERAL.md) cover the twelve-vertex caterpillar’s global permutation sum and a path bound in arbitrary rank **given Gram vectors and roots**. The squared bound, equality case and real sign are proved under the stated hypotheses. Passing from a bare positive semidefinite matrix to those inputs is external.
* [Finite checks](REPORT.md) cover local sums and algebra in [Verify.lean](Verify.lean). [Python](verify.py) independently evaluates the four appendix examples, the four-vertex regression, negative controls and numerical path illustrations. [Recorded output](results.txt) includes the floating-point residuals. Chapter 3 now compares messages on a common edge.
* [Ten-vertex calculation](order-ten/report.md) documents one exhaustive integer check of 671,040 leading minors of 167,328 matrices in Appendix B. A separate direct calculation verifies the determinants and unscaled fractions at the 15 reported witnesses. Its geometric reduction and the rest of the thesis have no complete formal verification.

Appendix A describes the scope of Verify.lean. [Global.lean](Global.lean) adds the caterpillar correspondence. [Path.lean](Path.lean), [Sharp.lean](Sharp.lean) and [Colors.lean](Colors.lean) add the path proofs. The [39-index example](../malkoun-39/) is separate.

## Replay

From this directory use Bash, GNU coreutils and diffutils, Python 3.10+ and Lean 4.36.0. With elan, install the pinned toolchain once.

```sh
elan toolchain install leanprover/lean4:v4.36.0
bash replay.sh
```

The replay runs the Python verifier, builds one Lean module at a time in a fresh directory, compares all 44 printed declarations with [the first record](axioms.txt) and [the general record](general-axioms.txt), then regenerates and compares the integer results in a temporary directory. Only elapsed times are ignored in the integer comparison. No Mathlib or network is needed after installation. Run `python3 replay_lean.py` or `python3 verify.py` for individual checks. Numerical residuals may vary across platforms.

To rebuild the manuscript, run `pdflatex -halt-on-error Thesis.tex` three times from `thesis/` with TeX Live including the recommended, pictures and extra LaTeX packages.
