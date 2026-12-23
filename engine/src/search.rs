// Vertex insertion and an independent edge decision tree.
#[derive(Default, Debug, PartialEq)]
pub struct Census {
    pub counts: [u64; 9],
    pub witness: [u8; 8],
    pub best: usize,
}
fn extend(n: usize, k: usize, g: &mut [u8; 8], out: &mut Census, visit: &mut impl FnMut(&[u8])) {
    if k == n {
        visit(&g[..n]);
        let d = g[..n]
            .iter()
            .map(|x| x.count_ones() as usize)
            .min()
            .unwrap();
        out.counts[d] += 1;
        if d > out.best {
            out.best = d;
            out.witness = *g;
        }
        return;
    }
    for set in 0..1u16 << k {
        let set = set as u8;
        // Two selected neighbours with a common old neighbour close a square.
        if g[..k].iter().any(|r| (r & set).count_ones() > 1) {
            continue;
        }
        g[k] = set;
        for (i, r) in g[..k].iter_mut().enumerate() {
            if set & (1 << i) != 0 {
                *r |= 1 << k
            }
        }
        extend(n, k + 1, g, out, visit);
        for r in &mut g[..k] {
            *r &= !(1 << k)
        }
        g[k] = 0;
    }
}
type Matrix = [[bool; 8]; 8];
fn closes(g: &Matrix, a: usize, b: usize, n: usize) -> bool {
    (0..n).any(|x| g[a][x] && (0..n).any(|y| g[x][y] && g[y][b]))
}
#[derive(Default)]
struct Audit {
    counts: [u64; 9],
    covered: u64,
}
fn branch(n: usize, edges: &[(usize, usize)], g: &mut Matrix, audit: &mut Audit) {
    if let Some((&(a, b), rest)) = edges.split_first() {
        branch(n, rest, g, audit);
        if closes(g, a, b, n) {
            audit.covered += 1 << rest.len();
            return;
        }
        g[a][b] = true;
        g[b][a] = true;
        branch(n, rest, g, audit);
        g[a][b] = false;
        g[b][a] = false;
    } else {
        let mut d = n;
        for row in &g[..n] {
            d = d.min(row.iter().filter(|&&x| x).count())
        }
        audit.counts[d] += 1;
        audit.covered += 1;
    }
}
fn validate(n: usize, c: &Census, a: &Audit) {
    assert_eq!(a.covered, 1 << (n * (n - 1) / 2));
    assert_eq!(a.counts, c.counts);
    assert_eq!(Some(c.best), a.counts.iter().rposition(|&x| x > 0));
    let mut g = [[false; 8]; 8];
    for i in 0..n {
        assert!((c.witness[i] as usize) < 1 << n);
        for j in 0..n {
            let edge = c.witness[i] & (1 << j) != 0;
            assert_eq!(edge, c.witness[j] & (1 << i) != 0);
            if edge && j >= i {
                assert!(i != j && !closes(&g, i, j, n));
                g[i][j] = true;
                g[j][i] = true;
            }
        }
    }
    assert_eq!(
        g[..n]
            .iter()
            .map(|r| r.iter().filter(|&&x| x).count())
            .min(),
        Some(c.best)
    );
}
pub fn enumerate(n: usize, mut visit: impl FnMut(&[u8])) -> Census {
    assert!((4..=8).contains(&n));
    let mut c = Census::default();
    extend(n, 0, &mut [0; 8], &mut c, &mut visit);
    let mut a = Audit::default();
    let edges: Vec<_> = (0..n)
        .flat_map(|i| (i + 1..n).map(move |j| (i, j)))
        .collect();
    branch(n, &edges, &mut [[false; 8]; 8], &mut a);
    validate(n, &c, &a);
    c
}
#[test]
fn small() {
    let c = census(4);
    assert_eq!(c.counts.iter().sum::<u64>(), 54);
    assert_eq!(c.best, 1);
    assert_eq!(census(5).best, 2);
}
#[test]
#[should_panic]
fn corrupt_witness() {
    let mut c = census(4);
    c.witness[0] |= 1;
    validate(
        4,
        &c,
        &Audit {
            counts: c.counts,
            covered: 64,
        },
    )
}
#[test]
#[should_panic]
fn incomplete() {
    let c = census(4);
    validate(
        4,
        &c,
        &Audit {
            counts: c.counts,
            covered: 63,
        },
    )
}

pub fn census(n: usize) -> Census {
    enumerate(n, |_| {})
}
