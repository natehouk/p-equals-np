"""Cross-check dynamically generated witnesses and run negative controls."""
from itertools import product, permutations
from math import factorial
from fractions import Fraction
from functools import reduce
from pathlib import Path
import ast, re
import check as c
ok=c.require
def add(a,b):return (a[0]+b[0],a[1]+b[1])
def mul(a,b):return (a[0]*b[0]-a[1]*b[1],a[0]*b[1]+a[1]*b[0])
def conj(a):return (a[0],-a[1])
def neg(a):return (-a[0],-a[1])
def total(items):return reduce(add,items,(0,0))
def times(items):return reduce(mul,items,(1,0))
def leibniz(M,det=False):
    n=len(M)
    def term(p):
        z=times(M[i][j] for i,j in enumerate(p))
        if det and sum(x>y for i,x in enumerate(p) for y in p[i+1:])%2:return neg(z)
        return z
    return total(term(p) for p in permutations(range(n)))

def reference(d,A):
    # Independent row and column bit selection, no convolution or Hermitian shortcut.
    m=d-len(A)
    H=[[(0,0)]*(m+1) for i in range(m+1)]
    for bits in product(range(4),repeat=len(A)):
        p=sum(i//2 for i in bits)
        q=sum(i%2 for i in bits)
        coeff=times(M[i] for i,M in zip(bits,A))
        for a in range(m+1):
            b=a+p-q
            if 0<=b<=m:
                w=factorial(a+p)*factorial(d-a-p)
                H[a][b]=add(H[a][b],mul((w,0),coeff))
    return H
def sym(H):
    return [[add(x,conj(H[j][i])) for j,x in enumerate(row)] for i,row in enumerate(H)]
def ref_slot(frame):
    # Compute directly with rational Euler coordinates, unlike check.slot.
    from fractions import Fraction as R
    (u,v),(w,s),(g,h)=[[R(a,d),R(b,d)] for (a,b),d in zip(frame,(4,4,7))]
    t=R(43,250)
    l=(1+t*t)/(1-t*t)
    r=2*t/(1-t*t)
    x,y,z=l*s*u,l*s*v,l*w
    i,j,k=r*(u*w*g-v*h),r*(v*w*g+u*h),-r*s*g
    a=((1+z,k),(x+j,i-y),(x-j,i+y),(1-z,-k))
    return tuple(mul((c.scale,0),x) for x in a)
F=c.frames()
B=set(map(c.slot,F))
for a in F:
    M=c.slot(a)
    ok(M==ref_slot(a),"rational frame")
    p,q,r,s=M
    ok((p,neg(q),neg(r),s) in B and (s,r,q,p) in B,"Pauli half-turns")
print("Signed first axes checked by X and Z conjugation. Independent frame formulas agree.")
CASES = {(6, 2, 67), (7, 2, 43), (6, 3, 43)}
EXPECTED = {(d, k, n, j) for d, k, n in CASES for j in range(1, d-k+2)}

def check_witnesses(lines):
    seen = set()
    case = None
    for line in lines:
        if line.startswith("d,k,"):
            case = tuple(map(int, line.split()[2:5]))
            ok(case in CASES, ("unexpected case", case))
            d, k, n = case
            # Clear the first cap denominator, then one Euler frame per free slot.
            scale = (250**2 - n**2) * (4*4*7*(250**2 - 43**2))**(k-1)
            ok(line.endswith(f" scale {scale}"), ("matrix scale", case))
            continue
        if " min " not in line:
            continue
        ok(case is not None, "witness before header")
        match = re.fullmatch(r"(\d+) min (\d+) at (\(.*\)) unscaled (\d+(?:/[1-9]\d*)?)", line)
        ok(match is not None, "malformed witness")
        order, value, frames, unscaled = match.groups()
        j = int(order)
        key = (*case, j)
        ok(key in EXPECTED, ("unexpected witness", key))
        ok(key not in seen, ("duplicate witness", key))
        seen.add(key)
        ids = ast.literal_eval(frames)
        ok(isinstance(ids, tuple) and len(ids) == k-1 and
           all(type(i) is int and 0 <= i < len(F) for i in ids) and
           ids == tuple(sorted(ids)), ("frame indices", key))
        A = [c.first(n)] + [c.slot(F[i]) for i in ids]
        S = sym(reference(d, A))
        C = reduce(c.multiply, A)
        ok(C == reduce(c.multiply, A[::-1]), "order")
        fast = c.hermitian(C, c.layout(d, k))
        ok(all(S[i][i:] == row[i:] for i, row in enumerate(fast)), "assembly")
        det, imag = leibniz([row[:j] for row in S[:j]], True)
        ok(imag == 0 and det == int(value) and det > 0, ("determinant", key))
        ok(Fraction(unscaled) == Fraction(det, scale**j), ("unscaled fraction", key))
    ok(seen == EXPECTED, ("missing witnesses", sorted(EXPECTED - seen)))
    return len(seen)

records = Path("results.txt").read_text().splitlines()
print("Direct Leibniz determinants and exact unscaled fractions", check_witnesses(records))

def reject_record(lines, reason):
    try:
        check_witnesses(lines)
    except ArithmeticError as error:
        if error.args[0][0] != reason:
            raise
        print("rejected", reason)
    else:
        raise ArithmeticError(("accepted", reason))

# Replacing one order with another preserves the count but loses coverage.
i = next(i for i, line in enumerate(records) if line.startswith("5 min "))
reject_record(records[:i] + [records[i-1]] + records[i+1:], "duplicate witness")
reject_record(records[:i] + records[i+1:], "missing witnesses")
altered = records[i].split(" unscaled ")[0] + " unscaled 1/2"
reject_record(records[:i] + [altered] + records[i+1:], "unscaled fraction")

def raw_test(d,k):
    # Multilinear identity allows unnormalized columns. Choose complex vectors
    # to distinguish transposition and conjugation.
    U=[((i+1,2-i),(1-i,i)) for i in range(d)]
    V=[((2-i,i+1),(1+i,2)) for i in range(k)]+U[k:]
    per=leibniz([[total(mul(conj(x),y) for x,y in zip(v,u)) for u in U] for v in V])
    A=[tuple(mul((2,0),mul(x,conj(y))) for x in u for y in v) for u,v in zip(U[:k],V[:k])]
    Q=[(1,0)]
    for x,y in U[k:]:
        Q=[add(mul(x,a),mul(y,b)) for a,b in zip(Q+[(0,0)],[(0,0)]+Q)]
    H=reference(d,A)
    def evaluate(H):
        return total(times((x,Q[i],conj(Q[j]))) for i,row in enumerate(H) for j,x in enumerate(row))
    ok(evaluate(H)==mul((2**k,0),per),"raw permanent")
    ok(evaluate(list(zip(*H)))!=evaluate(H),"transpose failed to change control")
    print("complex permanent",d,k,per,"transpose distinguished")
for d,k in [(6,2),(6,3),(7,2)]:raw_test(d,k)
def reject(name,func):
    try:func()
    except ArithmeticError as e:print("rejected",name,str(e)[:140])
    else:raise ArithmeticError("accepted "+name)
reject("shrunk first cap",lambda:c.cap(66,3))
reject("shrunk second cap",lambda:c.cap(42,8))
reject("inscribed diamond",lambda:c.polygon([(1,0)],1))
reject("imaginary off-diagonal indefinite",lambda:c.minors([[(1,0),(0,2)],[None,(1,0)]]))
reject("singular",lambda:c.minors([[(1,0),(1,0)],[None,(1,0)]]))
reject("inflated first cap",lambda:c.minors(c.hermitian(c.multiply(c.first(230),c.slot(F[0])),c.layout(6,2))))
