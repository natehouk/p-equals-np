"""Audit of the scalar inequalities in rigidity.tex. Exact fractions throughout."""
from fractions import Fraction as F
from math import isqrt, comb
from itertools import combinations_with_replacement as multisets
def ok(x,detail):
    if not x:raise ArithmeticError(detail)
def low(x):
    x=F(x)
    return F(isqrt(x.numerator*10**40//x.denominator),10**20)
def high(x):return low(x)+F(1,10**20)
u,t=F(1,8),F(1,3) # squared
sq=[0,0,u,t,F(9,16),1]
def root(x):return high(x) if x in (t,u) else low(x)
def R(s):return sum(sq[int(i)] for i in s)
def H(s):return len(s)*R(s) if len(set(s))==1 else sum(root(sq[int(i)]) for i in s)**2
ok(low(8+8*sq[4])-F(9,4)>1 and low(3)-max(root(t),2*root(u))>1 and 16<20,'branch five')
# Actual sorted arm sizes, dropping ones
cases=set()
for d in range(2,10):
    for arms in multisets(range(1,6),d):
        if sum(arms)!=9:continue
        s=''.join(str(i) for i in reversed(arms) if i>1)
        if d==2:ok(s=='54',s)
        elif d==3 and s!='333':
            ok(sum(root(sq[int(i)]) for i in s)<=1+2*root(u)<low(3),s)
        elif d>=4 and len(s)<=1:ok(R(s)*(d-1)**2<4*d,s)
        elif d>=4:cases.add((d,s))
print("Active cases",sorted(cases))
def bern(f,l,h):
    # Evaluate at four equally spaced parameter values. Invert the Bernstein
    # collocation system rather than using endpoint derivatives.
    v=[f(l+(h-l)*F(j,3)) for j in range(4)]
    a=27*v[1]-8*v[0]-v[3]
    b=27*v[2]-v[0]-8*v[3]
    coeff=(v[0],(2*a-b)/18,(2*b-a)/18,v[3])
    for z in [F(1,7),F(1,2),F(3,4)]:
        ok(f(l+(h-l)*z)==sum(c*comb(3,j)*z**j*(1-z)**(3-j) for j,c in enumerate(coeff)),'cubic')
    return coeff
def pair(W):
    A=4+W
    k=4+W/2
    C=(F('2.5')-F('.354'))*A
    return (17-3*W/2)*(C*C-50*W-F(9,4)*k*k)-25*(C-2*A)**2
ok(root(u)<F('.354') and 16*F('2.146')**2>25*F(9,8),'C')
for i,z in [(0,114),(2,44)]:
    b=bern(pair,F(i),F(i+2))
    print("Pair",i,*b)
    ok(min(b)>z,'pair')
table="""4 43 .896 1.762 10 8.18 .364
4 422 .813 2.124 10 6.18 .165
4 332 .792 2.275 10 5.28 .055
4 3222 .709 2.600 10 3.61 .030
5 42 .688 1.218 12 5.80 .077
5 33 .667 1.334 12 4.72 .032
5 322 .584 1.650 12 2.04 .045
5 2222 .500 2.000 14 3.59 .069"""
used={(4,'52'),(6,'32'),(6,'222'),(7,'22')}
def B(d,p):
    return 15-F(13,4)*d+F(5,24)*d*d+(F(7,2)-F(5,12)*d)*p-p*p/24
def large(d,r,h,A):
    p=A-h
    L=d+r
    z=F(7,2)-F(5,12)*d
    v=2*p/3-L+F(d,3)
    ok(v>0 and z+p/4-L/2+F(d,6)>0,'positive part and derivative')
    return B(d,p)+F(3,8)*v*v-L*(r+(d-2)*h)/2
for row in table.splitlines():
    d,s,*rest=row.split()
    d=int(d)
    used.add((d,s))
    r,h,A,l,m=map(F,rest)
    ok(R(s)<=r and (s=='3222' or H(s)<=h),('caps',s))
    z=F(7,2)-F(5,12)*d
    c=F((d-1)**2,2*d*d)
    q=lambda x:z-A/24+x*(F(1,12)-c)
    ok(min(q(F(0)),q(h))>0 and r>=h/d,'square')
    J=lambda x:B(d,-x)*q(x)-(d+r)*(r-x/d)*(q(x)+c*x)/2
    b=bern(J,F(0),h)
    value=large(d,r,h,A)
    print("row",d,s,"large",value,"qmin",q(h),"Bernstein",*b)
    ok(min(b)>m,("row",s))
    ok(value>l,('large',s))
ok(used==cases,'coverage')
a,b=low(t)+3*low(u),root(t)+3*root(u)
ok(b*b<F('2.684') and B(4,-b*b)>F('.114') and F(11,6)+a*a/12>F('2.056'),'B4')
ok(large(4,F('.709'),F('2.684'),F(10))>3,'large alignment')
r=R('3222')
ok((4+r)*(r-F('2.6')/4)<F('.528')**2 and F(3,4)*b<F('1.23'),'D2')
for x,y in [(F('.5'),F(2)),(F(2),F('10.084'))]:
    slope=F('2.056')-y/24-F('1.23')**2/2
    val=F('.114')-F('.528')**2/2+slope*x-F('.528')*F('1.23')*high(x)
    print("quadratic lower",val)
    ok(val>0 and 2*slope*low(x)>F('.528')*F('1.23'),'quadratic')
cost=(root(t)+2*root(u))**2+(root(t)*(1+t)+3*root(u)*(1+u))/a
ok((root(t)-low(u))*high(1+t)<F('.259') and cost<F('2.85'),'D3')
ok(F('2.056')-F(1,48)>F('2.035'),'linear')
margin=F('.114')-F('.259')**2*F('2.035')/(F('4.07')-F('2.85'))
print("near alignment",margin)
ok(margin>F('.002'),'near alignment')
