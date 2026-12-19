# Why the real part turns negative

For a partition of a finite set, its Young subgroup consists of all permutations that preserve each part setwise. Given two such groups $G,H$ and a Hermitian positive semidefinite matrix $A$ on the same set, [Malkoun’s Conjecture D](literature.md) predicts

$$
\operatorname{Re} F(A)\ \ge\ |G\cap H|\prod_j A_{jj},
\qquad F(A)=\sum_{\sigma\in G}\sum_{\tau\in H}\prod_j A_{\sigma(j),\tau(j)}.
$$

We give a counterexample. Every group choice has weight one in this sum, with no averaging.

## Two partitions on a path

Label the vertices from 0 to 38. For $G$ take the pairs $\{j,j+1\}$ with even $j$ from 0 to 36 and the singleton 38. For $H$ take the pairs with odd $j$ from 1 to 37 and the singleton 0. Together the pair edges form one connected path. The two parts containing any vertex intersect only at that vertex. A permutation in both groups must therefore fix every vertex.

Each pair can be swapped independently. Reading the 38 edge decisions in order gives exactly one bit string per ordered pair of group elements. Indeed each color acts on disjoint pairs, and the image of the lower endpoint under that color recovers the bit.

## Thirteen orthogonal triples

Split the vertices into consecutive triples starting at $3k$ for $0\le k<13$. Put $s=(-1)^k$ and use the following diagonal block, with zero entries between blocks.

$$
B_s=\begin{pmatrix}
3&1&1+2si\\
1&1&1\\
1-2si&1&3
\end{pmatrix}.
$$

In a separate copy of $\mathbb C^3$ for each triple take the columns
$(1,1,1)^T$, $(1,0,0)^T$, $(1,si,si)^T$. With conjugation on the first input their inner products give exactly $B_s$. Distinct triples are orthogonal. Thus the matrix $V$ of all columns satisfies $A=V^*V$ and for every complex vector $x$,

$$
x^*Ax=\sum_r |(Vx)_r|^2\ge 0.
$$

This last argument over $\mathbb C$ is external to Lean. The [source](Counterexample.lean) proves conjugate symmetry and the entrywise Gram identity over Gaussian integers in its own arithmetic. The usual embedding $a+bi\mapsto a+bi$ into $\mathbb C$ preserves addition, multiplication and conjugation, so the identity applies to the displayed columns.

## Which terms survive?

Suppose a boundary edge $(j,j+1)$ with $j=3k+2$ is swapped. One permutation sends $j$ to $j+1$ and the other sends it to $j$ or $j-1$. These images lie in different blocks, so the factor at $j$ is zero. This applies even when several boundaries are swapped.

When all twelve boundary bits are off, the two internal bits of each triple are free. Using local labels 0, 1, 2, the products are

| Selected edges | Even block | Odd block |
| --- | --- | --- |
| Neither | $3\cdot1\cdot3$ | $3\cdot1\cdot3$ |
| Left only | $1\cdot1\cdot3$ | $1\cdot1\cdot3$ |
| Right only | $3\cdot1\cdot1$ | $3\cdot1\cdot1$ |
| Both | $1\cdot B_{+1}(0,2)\cdot1$ | $1\cdot B_{-1}(2,0)\cdot1$ |

In an even block the left swap belongs to $G$. In an odd block it belongs to $H$, reversing the order of the middle factor’s indices. Conjugating the block cancels this reversal. Both last-row products are $1+2i$, so the same phase accumulates across all triples.

Distributivity over independent choices gives

$$
F(A)=(9+3+3+1+2i)^{13}=-228147982434304+4975889591836672i.
$$

For an integer check start with $(a,b)=(1,0)$ and replace it thirteen times by $(16a-2b,2a+16b)$. The right side is $9^{13}=2541865828329$ since the intersection is trivial. The negative real part contradicts the proposed bound.

Connectivity here describes the partitions. The matrix is block diagonal, and the surviving terms factor. The calculation does not require the matrix to come from a geometric configuration.
