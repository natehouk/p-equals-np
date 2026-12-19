"""Direct sums over edge permutations, independent of the Lean grouping."""
from cmath import exp
from fractions import Fraction
from itertools import permutations, product
from math import cos, sin, sqrt, pi, prod


def check(ok, label):
    if not ok:
        raise ValueError(label)


class Ring(tuple):
    """Bit i of a coordinate index indicates a radical factor."""
    def __add__(x, y):
        return Ring(a+b for a, b in zip(x, y, strict=True))

    def __neg__(x):
        return Ring(-a for a in x)

    def __mul__(x, y):
        z = [0]*4
        for i, a in enumerate(x):
            for j, b in enumerate(y):
                z[i ^ j] += a*b*(1, 2, 3, 6)[i & j]
        return Ring(z)

    def conjugate(x):
        return x


def integer(n):
    return Ring((n, 0, 0, 0))


zero, one = integer(0), integer(1)
s3, s6 = Ring((0, 0, 1, 0)), Ring((0, 0, 0, 1))
e = (one, zero)


def J(v):
    return -v[1].conjugate(), v[0].conjugate()


def tilted(v):
    return tuple(x+s3*y for x, y in zip(v, J(v)))


def dot(v, w):
    return v[0].conjugate()*w[0]+v[1].conjugate()*w[1]


def forks():
    for i, v in enumerate([e, (one, s3), (-one, s3)], 1):
        yield 0, i, v
        yield i, i+3, tilted(v)
        yield i, i+6, tilted(v)


def centers():
    yield 0, 1, e
    for i, s in enumerate([1, -1]):
        a = 2+4*i
        yield i, a, (one, integer(5*s))
        yield a, a+1, (one, integer(-s))
        yield i, a+2, (integer(3), integer(-4*s))
        yield a+2, a+3, e


def caterpillar(change):
    yield 0, 1, e
    for i, h in enumerate([-s6+-s3, s6+-s3]):
        a, c = 2+5*i, (one, h)
        yield 0, a, c
        yield a, a+1, tilted(c)
        yield a, a+2, J(c)
        yield a+1, a+3, c
        yield a+1, a+4, J(c) if change and i else c


def terms(edges):
    m = len(edges)
    incident = [[] for _ in range(m+1)]
    for j, (a, b, _) in enumerate(edges):
        check(0 <= a <= m and 0 <= b <= m and a != b, "endpoint")
        incident[a].append(j)
        incident[b].append(j)
    colors, stack = {0: 0}, [0]
    while stack:
        u = stack.pop()
        for j in incident[u]:
            a, b, _ = edges[j]
            v = a+b-u
            if v not in colors:
                colors[v] = 1-colors[u]
                stack.append(v)
    check(len(colors) == m+1, "disconnected")
    gram = [[dot(x, y) for _, _, y in edges] for _, _, x in edges]
    for choices in product(*(permutations(block) for block in incident)):
        images = [[None]*m for _ in range(2)]
        for u, order in enumerate(choices):
            for j, target in zip(incident[u], order, strict=True):
                images[colors[u]][j] = target
        yield [gram[a][b] for a, b in zip(*images)]


def exact(edges):
    edges = list(edges)
    den = prod((dot(x, x) for _, _, x in edges), start=one)
    check(den != zero, "zero diagonal")
    num, nz = zero, 0
    for count, factors in enumerate(terms(edges), 1):
        value = prod(factors, start=one)
        nz += value != zero
        num += value
    check(num == integer(num[0]) and den == integer(den[0]), "radical residue")
    return count, nz, num[0], den[0]



def precise(delta, n, omega):
    """50-digit scalar recurrence at the same binary64 input angles."""
    from decimal import Decimal, localcontext

    def trig(x):
        c, s = Decimal(1), x
        u, v = c, s
        for i in range(2, 80, 2):
            u *= -x*x/(i*(i-1))
            v *= -x*x/(i*(i+1))
            c, s = c+u, s+v
        return c, s

    with localcontext() as ctx:
        ctx.prec = 50
        C, S = trig(Decimal(delta)/2)
        x, y = trig(Decimal(omega))
        s = 2*(C*S)**2*(1+x)
        # d = C^4 exp(-iw) - 2 C² S² + S^4 exp(iw)
        r, t = (C**4+S**4)*x-2*(C*S)**2, (S**4-C**4)*y
        a, b, u, v = 1, 1+s, 0, 0
        for _ in range(n):
            a, b, u, v = (b, (1+s)*b+r*(b-a)-t*(v-u),
                          v, (1+s)*v+r*(v-u)+t*(b-a))
        return complex(a, u)


def paths(delta, n, omega, direct=False):
    C, S = cos(delta/2), sin(delta/2)
    xs = [(C, (-1)**j*S*exp(1j*j*omega)) for j in range(n+1)]
    xs = [J(x) if j % 2 else x for j, x in enumerate(xs)]
    message = xs[0]
    for x, y in zip(xs, xs[1:]):
        p, q = dot(message, x), dot(message, y)
        message = tuple(p*b+q*a for a, b in zip(x, y))
    value = dot(xs[-1], message)
    A = value.conjugate() if n % 2 else value
    z = exp(1j*omega)
    s = abs(C*S*(1+z))**2
    d = z.conjugate()*(C*C-S*S*z)**2
    a, b = 1, 1+s
    for _ in range(n):
        a, b = b, (1+s+d)*b-d*a
    ref = precise(delta, n, omega)
    check(abs(A-ref) < 2e-12, "message vs decimal")
    print("turns", n, "real residuals (binary64, decimal)",
          f"{abs(A.real-a.real):.3g}", f"{abs(A.real-ref.real):.3g}")
    check(abs(A-a) < 5e-12, "scalar vs message")
    if direct:
        edges = [(i, i+1, x) for i, x in enumerate(xs)]
        values = [prod(factors) for factors in terms(edges)]
        check(len(values) == 2**n, "swap count")
        check(abs(sum(values)-A.conjugate()) < 1e-12, "direct vs recurrence")
        print("swaps", n, len(values), "error", f"{abs(sum(values)-A.conjugate()):.3g}")
    return A.real


def main():
    # The unpropagated left leaf gives p=1,q=0. The bend on the
    # right gives r=3/2,s=1/2 relative to (1,0).
    path = [(0, 1, (one, integer(-4))), (1, 2, e), (2, 3, (one, one))]
    four = exact(path)
    check(four == (4, 4, 50, 34) and Fraction(*four[2:]) < Fraction(3, 2),
          "four-vertex regression")
    print("path4", *four, "ratio", Fraction(*four[2:]), "< 3/2")
    for name, edges, target in [
        ("forks", forks(), (1296, 1296, 0, 16777216)),
        ("centers", centers(), (576, 576, 831168, 1690000)),
        ("caterpillar", caterpillar(False), (7776, 1956, 0, 275365888)),
        ("altered", caterpillar(True), (7776, 904, 4956585984, 275365888))
    ]:
        result = exact(edges)
        check(result == target, name)
        print(name, *result, "ratio", Fraction(*result[2:]))
    for bad, why in [([(0, 1, (zero, zero))], "zero diagonal"),
                     ([(0, 1, e)]*2, "disconnected")]:
        try:
            exact(bad)
        except ValueError as exc:
            check(str(exc) == why, "wrong error")
            print("rejected", why)
        else:
            raise RuntimeError("missed invalid input")
    for delta, n, m, x, y in [
        (.1, 20, 32, .98035531, -.12010179),
        (.05, 28, 58, .99945607, -.01366573),
        (.02, 49, 140, .99974531, -.02724364),
        (.01, 76, 276, .99993724, -.01458928)
    ]:
        u = paths(delta, n, 2*pi/n)
        v = paths(delta, m, 4*delta/sqrt(3))
        print(f"{delta:.2f} {n} {u:.8f} {m} {v:.8f}")
        check(round(u, 8) == x and round(v, 8) == y, "table")
    for n in (3, 4, 8, 11, 13):
        paths(.3, n, 2*pi/n, True)


if __name__ == "__main__":
    main()
