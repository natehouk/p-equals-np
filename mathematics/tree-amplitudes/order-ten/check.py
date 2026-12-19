"""Exact high-degree exclusion. Python 3 standard library only."""
from itertools import product, combinations_with_replacement
from math import factorial, comb, prod
from fractions import Fraction
from time import perf_counter

def require(test, detail):
    if not test:
        raise ArithmeticError(detail)

def polygon(base, den):
    points=[]
    for turn in range(4):
        points.extend(base)
        base=[(-v,u) for u,v in base]
    check_hull(points,den)
    return points

def check_hull(points,den):
    # Every edge oriented CCW, all points and the centered disk on its left.
    for (x,y),(u,v) in zip(points,points[1:]+points[:1]):
        a,b=v-y,x-u
        c=a*x+b*y
        require(c>0 and c*c>=den**2*(a*a+b*b),("disk",x,y,u,v))
        require(all(a*g+b*h<=c for g,h in points),("convexity",x,y,u,v))

P=polygon([(4,1),(3,3),(1,4)],4)
T=polygon([(7,3),(3,7)],7)
D=250
def cap(n,inv):
    require(0<n<D and inv*(2*n*D)**2>(D*D-n*n)**2,("cap",n,inv))
cap(67,3)
cap(43,8)
def parameters(n):
    return D*D-n*n,D*D+n*n,2*n*D

def pauli(d,x,y):
    # Flat order (00,01,10,11), each entry an integer (real,imag) pair.
    a,b,c=x
    f,g,h=y
    return ((d+c,h),(a+g,f-b),(a-g,f+b),(d-c,-h))

def first(n):
    d,l,r=parameters(n)
    return pauli(d,(0,0,l),(r,0,0))

scale,l,r=parameters(43)
scale*=4*4*7
def slot(frame):
    (u,v),(w,s),(g,h)=frame
    x=(7*l*s*u,7*l*s*v,28*l*w)
    y=(r*(u*w*g-4*v*h),r*(v*w*g+4*u*h),-4*r*s*g)
    return pauli(scale,x,y)

def mirror(frame):
    (u,v),(w,s),(g,h)=frame
    return ((-u,-v),(w,-s),(-g,-h))
def frames():
    full=list(product(P,P,T))
    positive=[a for a in full if a[1][1]>0]
    negative={a for a in full if a[1][1]<0}
    require({mirror(a) for a in positive}==negative,"signed coverage")
    require(len(positive)==len(negative)==576,"count")
    for a in positive:
        require(slot(a)==slot(mirror(a)),("mirror",a))
    print("Signed frames",len(full),"positive",len(positive),"distinct matrices",len(set(map(slot,full))))
    return positive

def multiply(C,A):
    # Increase the side length of the flattened bivariate coefficient table by one.
    n=int_size[len(C)]
    B=[(0,0)]*((n+1)**2)
    offsets=(0,1,n+1,n+2)
    for i,(a,b) in enumerate(C):
        j=i+i//n
        for offset,(x,y) in zip(offsets,A):
            h=j+offset
            u,v=B[h]
            B[h]=(u+a*x-b*y,v+a*y+b*x)
    return B
int_size={i*i:i for i in range(1,5)}

def layout(d,k):
    # H[a,b]+conj(H[b,a]) uses C[p,q]+conj(C[q,p]).
    f=[factorial(i)*factorial(d-i) for i in range(d+1)]
    return [[[(p*(k+1)+q,q*(k+1)+p,f[a+p])
              for q in range(k+1) if (p:=q+b-a)<=k]
              for b in range(a,d-k+1)] for a in range(d-k+1)]

def hermitian(C,indices):
    M=[]
    for a,row in enumerate(indices):
        entries=[None]*a
        for terms in row:
            x=y=0
            for i,j,w in terms:
                u,v=C[i]
                g,h=C[j]
                x+=(u+g)*w
                y+=(v-h)*w
            entries.append((x,y))
        M.append(entries)
    return M

def minors(M):
    # Fraction-free Hermitian Bareiss on the upper triangle. Each new diagonal
    # pivot is the determinant of the next leading principal block.
    n=len(M)
    prev=1
    result=[]
    for i in range(n):
        row=M[i]
        pivot,im=row[i]
        require(im==0 and pivot>0,("pivot",i+1,pivot,im))
        result.append(pivot)
        for j in range(i+1,n):
            x,y=row[j]
            target=M[j]
            for h in range(j,n):
                a,b=target[h]
                u,v=row[h]
                # subtract conjugate(M[i,j])*M[i,h]
                real,rem=divmod(pivot*a-x*u-y*v,prev)
                imag,err=divmod(pivot*b-x*v+y*u,prev)
                require(rem==err==0,("inexact",i,j,h))
                target[h]=(real,imag)
        prev=pivot
    return result

def check(d,k,n,F):
    start=perf_counter()
    A=first(n)
    B=list(map(slot,F))
    AB=[multiply(A,b) for b in B]
    pairs=((i,) for i in range(len(B))) if k==2 else combinations_with_replacement(range(len(B)),2)
    indices=layout(d,k)
    mins=[None]*len(indices)
    at=[None]*len(indices)
    count=0
    for ids in pairs:
        C=AB[ids[0]] if k==2 else multiply(AB[ids[0]],B[ids[1]])
        try:
            values=minors(hermitian(C,indices))
        except ArithmeticError as e:
            raise ArithmeticError((d,k,n,ids,[F[i] for i in ids],e.args)) from e
        for j,val in enumerate(values):
            if mins[j] is None or val<mins[j]:
                mins[j]=val
                at[j]=ids
        count+=1
    require(count==comb(len(F)+k-2,k-1),"multiset count")
    factor=parameters(n)[0]*scale**(k-1)
    print("d,k,t numerator",d,k,n,"matrices",count,"determinants",count*len(indices),"scale",factor)
    for j,(val,ids) in enumerate(zip(mins,at),1):
        print(j,"min",val,"at",ids,"unscaled",Fraction(val,factor**j))
    print("elapsed seconds",round(perf_counter()-start,3),flush=True)
    return count,count*len(indices)

if __name__=="__main__":
    F=frames()
    runs=[check(d,k,n,F) for d,k,n in [(6,2,67),(7,2,43),(6,3,43)]]
    print("Totals",sum(x for x,y in runs),sum(y for x,y in runs))
