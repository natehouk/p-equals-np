# Threshold Idealism

*Temporal Attractors, Phenomenal Consciousness, and the Limits of Oracle Computation*

Research manuscript for Nathaniel J. Houk, 23 December 2026. Draft for author review; not peer reviewed.

We formulate Threshold Idealism as a metaphysical conjecture and develop a separable empirical research programme for temporal integration in artificial systems. Building on the Houk Threshold and Mathematical Assertion Delay proposals, we distinguish epistemic confidence from mathematical truth, and functional indicators from phenomenal experience. A randomized perturbation experiment estimates an unknown critical parameter and compares threshold models against smooth and architectural alternatives. We give constructive arguments for witness extraction with a SAT decision oracle and for the insufficiency of finite black-box testing. Neither establishes P = NP or resolves the hard problem of consciousness. The proposed experiments have not been conducted.

Read the [manuscript (PDF)](ThresholdIdealism.pdf) or its [LaTeX source](ThresholdIdealism.tex). The [Lean source](ThresholdIdealism.lean) formalizes elementary counterexample logic and supplies an executable finite-tree search. It is intentionally not a formalization of complexity classes.

## Replay

With elan installed, run the following in this directory.

```sh
lean --version
lean ThresholdIdealism.lean
```

The pinned toolchain is Lean 4.36.0. Nothing is imported. The manuscript was prepared without a Lean compiler. The file was checked afterwards and compiles with no errors or warnings. Its two theorems depend on no axioms.
