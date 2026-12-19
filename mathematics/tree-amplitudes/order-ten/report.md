# Integer checks for ten-vertex rigidity

One exhaustive integer calculation checks the finite test in [Appendix B](../thesis/rigidity.tex). It does not certify the surrounding analytic argument. The scalar check uses the corrected strict lower bound .069 for degree five with four equal active caps. The minimum Bernstein coefficient is exactly 7/100.

## High-degree certificate

Write each active bivariate factor as twice $(u_0+u_1X)(\bar v_0+\bar v_1Y)$. Multiplying all active factors and the two leaf products gives coefficient equality exactly at $a+p=b+q$, with factorial weight $(a+p)!(d-a-p)!$. The result is $Q^T H\bar Q$ with the draft's row indices. Testing $H+H^*$ on $\bar Q$ therefore suffices. The polynomial $Q$ is nonzero since each ordinary factor is nonzero. Transposition changes the complex value in the direct controls but preserves the positive-definiteness criterion. The physical conclusion concerns the normalized permanent. Nonzero child factors suffice for zero exclusion even when their phases are arbitrary.

Writing $b=n/250$, the cap comparisons use $j(500n)^2>(250^2-n^2)^2$ for $(n,j)=(67,3),(43,8)$. Common rotation can fix both axes of the first frame because they are orthogonal with nonzero lengths. The formula for each remaining frame is obtained by applying $R_z R_y R_z$ to the third and first axes, respectively. It covers the poles as well. Each entry is separately real affine in each cosine-sine pair. The product and Hermitian symmetrization retain that property because each free pair belongs to just one slot. It is the **matrix** that is interpolated, not the determinants. Each polygon was verified by checking that every oriented edge supports all vertices and the full centered disk. The simultaneous sign change is a bijection from positive to negative $s$ vertices with equal matrices. The checker visits both signs for that comparison. Conjugation by the first or third Pauli matrix also permutes the entire set of free-slot matrices, checking the opposite choices of the fixed signed axes. Exchanging equal free slots leaves the coefficient product unchanged.

The first slot uses denominator $250^2-n^2$, every free slot uses $112(250^2-43^2)$. These positive scales clear both Euler products and the rational lengths. check.py computes the upper triangle of the scaled $H+H^*$ directly from $C_{pq}+\overline{C_{qp}}$. Its Hermitian Bareiss step replaces entry $jh$ by $(M_{ii}M_{jh}-\overline{M_{ij}}M_{ih})/\Delta_{\rm prev}$ with initial divisor one. This is the bordered-minor identity, or follows by induction from Schur complements. Each successive pivot equals the next leading determinant. All divisions have zero remainder and every pivot was real and strictly positive.

|Degree|Active|Order|Matrices|Leading minors|Positive scale of matrix|
|---|---|---|---:|---:|---:|
|6|2|5|576|2880|394063618032|
|7|2|6|576|3456|411996905712|
|6|3|4|166176|664704|2798658724773913344|
|Total|||167328|671040||

**Exact minima.** The accompanying results.txt records all 15 minima by degree, active count and leading order, with the first minimizing zero-based frame tuple, the integer determinant and its exact rational value after dividing by the matrix scale raised to the order. The smallest first-order values before rescaling were 291405041310720, 1810414496901120 and 486304682560438334976 in table order. These are vertex minima of leading minors, with no claimed lower bound for the physical modulus.

## Reproduction and controls

Run `bash replay.sh` from the parent directory to regenerate the three records in isolation. [check.py](check.py) produces [results.txt](results.txt). [tests.py](tests.py) requires one witness per degree, active count, cap numerator and leading order. It recomputes the 15 determinants by bit expansion and the Leibniz formula, then checks each unscaled fraction using the denominators above. Only the exhaustive calculation establishes minimality. The tests reject duplicate and missing witnesses and altered fractions. They also compare direct complex permanents and exercise six mathematical negative controls. See [tests.txt](tests.txt). [corners.py](corners.py) checks the scalar bounds with exact fractions and produces [corners.txt](corners.txt).
