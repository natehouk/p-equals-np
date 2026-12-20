// Q_d has at most 32 edges and 24 square faces for 2 <= d <= 4.
use serde_json::{Value, json};
type Edge = (usize, usize);

fn faces(d: usize, edges: &[Edge]) -> Vec<u32> {
    let mut out = vec![];
    for x in 0..1 << d {
        for i in 0..d {
            for j in i + 1..d {
                let a = 1 << i;
                let b = 1 << j;
                if x & (a | b) != 0 {
                    continue;
                }
                let mut mask = 0;
                for edge in [
                    (x, x + a),
                    (x, x + b),
                    (x + a, x + a + b),
                    (x + b, x + a + b),
                ] {
                    mask |= 1 << edges.binary_search(&edge).unwrap();
                }
                out.push(mask);
            }
        }
    }
    out
}

// Equality in the incidence bound requires exactly one deletion on every face.
fn covers(faces: &[u32], removed: u32, out: &mut Vec<u32>) {
    let Some(&next) = faces.iter().find(|&&f| f & removed == 0) else {
        out.push(removed);
        return;
    };
    let mut choices = next;
    while choices != 0 {
        let bit = choices.isolate_lowest_one();
        choices ^= bit;
        if faces.iter().all(|f| f & bit == 0 || f & removed == 0) {
            covers(faces, removed | bit, out)
        }
    }
}

// Independently test every deletion set of the required size, without face data.
fn audit(edges: &[Edge], n: usize) -> (u64, Vec<u32>) {
    let mut adj = [0u16; 16];
    for (x, row) in adj.iter_mut().enumerate().take(n) {
        for y in 0..n {
            if (x ^ y).count_ones() == 1 {
                *row |= 1 << y
            }
        }
    }
    let mut seen = 0;
    let mut valid = vec![];
    let mut mask = (1u64 << (edges.len() / 4)) - 1;
    while mask < 1u64 << edges.len() {
        seen += 1;
        let mut rows = adj;
        let mut bits = mask;
        while bits != 0 {
            let (x, y) = edges[bits.trailing_zeros() as usize];
            rows[x] &= !(1 << y);
            rows[y] &= !(1 << x);
            bits &= bits - 1;
        }
        if (0..n).all(|x| (0..x).all(|y| (rows[x] & rows[y]).count_ones() < 2)) {
            valid.push(mask as u32);
        }
        // Next integer with the same population count.
        let low = mask.isolate_lowest_one();
        let ripple = mask + low;
        mask = ripple | (((ripple ^ mask) >> 2) / low);
    }
    (seen, valid)
}
fn solve(d: usize) -> Value {
    assert!((2..=4).contains(&d));
    let n = 1usize << d;
    let edges: Vec<_> = (0..n)
        .flat_map(|x| {
            (x + 1..n)
                .filter(move |&y| (x ^ y).count_ones() == 1)
                .map(move |y| (x, y))
        })
        .collect();
    assert_eq!(edges.len(), n * d / 2);
    let fs = faces(d, &edges);
    assert_eq!(fs.len(), edges.len() * (d - 1) / 4);
    let mut solutions = vec![];
    covers(&fs, 0, &mut solutions);
    solutions.sort_unstable();
    let (checked, verified) = audit(&edges, n);
    assert_eq!(checked, [4, 220, 10518300][d - 2]);
    assert!(!solutions.is_empty());
    assert_eq!(solutions, verified);
    json!({"dimension":d,"host_edges":edges.len(),"faces":fs.len(),"maximum":edges.len()*3/4,
 "checked":checked,"count":solutions.len(),"edge_order":edges,"deleted_masks":solutions})
}
pub fn rows() -> Value {
    Value::Array((2..=4).map(solve).collect())
}
#[test]
fn cube_three() {
    let row = solve(3);
    assert_eq!(row["maximum"], 9);
    assert_eq!(row["checked"], 220);
}
#[test]
#[should_panic]
fn too_large() {
    solve(5);
}
pub fn paper(data: &Value, date: &str) -> String {
    let mut table = String::new();
    for r in data.as_array().unwrap() {
        table += &format!(
            "<tr><th scope=\"row\">{}</th><td>{}</td><td>{}</td><td>{}</td><td>{}</td></tr>\n",
            r["dimension"], r["host_edges"], r["checked"], r["maximum"], r["count"]
        );
    }
    include_str!("cube.html")
        .replace("{ROWS}", &table)
        .replace("{DATE}", date)
        .replace("{GRAPH}", crate::source::GRAPH)
        .replace("{STATUS}", crate::source::STATUS)
}
