//! Bounded request-time checker for the published census editions.
//!
//! Every function recomputes its answer from the arguments alone. Nothing here
//! reads a stored count, witness or verdict. Supported sizes are fixed: orders
//! 4..=8 for labelled C4-free graphs and dimensions 2..=4 for the cube, so the
//! work per call has a fixed ceiling. The engine crate cross-checks this code
//! against its two independent enumerations.
#![cfg_attr(target_arch = "wasm32", no_std)]

/// Why a submitted witness is not a graph of the required kind.
#[derive(Debug, PartialEq, Eq, Clone, Copy)]
pub enum Fault {
    /// Order or dimension outside the supported range.
    Size = 1,
    /// A row or mask uses a bit beyond the graph.
    Range = 2,
    /// A vertex is adjacent to itself.
    Loop = 3,
    /// Row i lists j but row j does not list i.
    Asymmetric = 4,
    /// Two vertices share two neighbours, which closes a four-cycle.
    FourCycle = 5,
}

/// Smallest and largest supported graph order.
pub const ORDERS: core::ops::RangeInclusive<usize> = 4..=8;
/// Smallest and largest supported cube dimension.
pub const DIMENSIONS: core::ops::RangeInclusive<usize> = 2..=4;

/// Check adjacency rows of a labelled simple graph. Bit j of row i is edge ij.
/// Returns the minimum degree when the graph is simple and has no four-cycle.
pub fn check_rows(rows: &[u8]) -> Result<u32, Fault> {
    let n = rows.len();
    if !ORDERS.contains(&n) {
        return Err(Fault::Size);
    }
    for (i, &row) in rows.iter().enumerate() {
        if (row as usize) >> n != 0 {
            return Err(Fault::Range);
        }
        if row >> i & 1 != 0 {
            return Err(Fault::Loop);
        }
        for (j, &other) in rows.iter().enumerate() {
            if row >> j & 1 != other >> i & 1 {
                return Err(Fault::Asymmetric);
            }
        }
    }
    // A four-cycle a-x-b-y exists exactly when a and b share two neighbours.
    for a in 0..n {
        for b in 0..a {
            if (rows[a] & rows[b]).count_ones() > 1 {
                return Err(Fault::FourCycle);
            }
        }
    }
    Ok(rows.iter().map(|r| r.count_ones()).min().unwrap_or(0))
}

/// Add vertex k with neighbour set `set`, then try every larger set.
/// A set is allowed when it meets each earlier neighbourhood in at most one
/// vertex. Two would close a four-cycle through k. Subsets of allowed sets are
/// allowed, so growing one vertex at a time from the empty set reaches them all.
fn insert(n: usize, k: usize, set: u8, from: usize, g: &mut [u8; 8], out: &mut [u64; 9]) {
    if k == n {
        let d = g[..n].iter().map(|r| r.count_ones()).min().unwrap_or(0);
        out[d as usize] += 1;
        return;
    }
    for (i, r) in g[..k].iter_mut().enumerate() {
        *r |= (set >> i & 1) << k;
    }
    g[k] = set;
    insert(n, k + 1, 0, 0, g, out);
    g[k] = 0;
    for r in &mut g[..k] {
        *r &= !(1 << k);
    }
    for v in from..k {
        let larger = set | 1 << v;
        if g[..k].iter().all(|r| (r & larger).count_ones() < 2) {
            insert(n, k, larger, v + 1, g, out);
        }
    }
}

/// Count every labelled C4-free graph of order n by minimum degree.
/// Entry d of the result is the number of such graphs with minimum degree d.
pub fn census(n: usize) -> Result<[u64; 9], Fault> {
    if !ORDERS.contains(&n) {
        return Err(Fault::Size);
    }
    let mut out = [0; 9];
    insert(n, 0, 0, 0, &mut [0; 8], &mut out);
    Ok(out)
}

/// Edge number e of the labelled cube: pairs x < y that differ in one bit,
/// in increasing lexicographic order. This is the published edge_order.
fn cube_edges(d: usize) -> ([(u8, u8); 32], usize) {
    let mut edges = [(0, 0); 32];
    let mut len = 0;
    for x in 0..1u8 << d {
        for y in x + 1..1 << d {
            if (x ^ y).count_ones() == 1 {
                edges[len] = (x, y);
                len += 1;
            }
        }
    }
    (edges, len)
}

/// Whether deleting the masked edges leaves no two vertices with two common
/// neighbours. This is the direct definition and uses nothing about cubes.
fn cube_free(d: usize, edges: &[(u8, u8)], mask: u64) -> bool {
    let n = 1usize << d;
    let mut rows = [0u16; 16];
    for (e, &(x, y)) in edges.iter().enumerate() {
        if mask >> e & 1 == 0 {
            rows[x as usize] |= 1 << y;
            rows[y as usize] |= 1 << x;
        }
    }
    for a in 0..n {
        for b in 0..a {
            if (rows[a] & rows[b]).count_ones() > 1 {
                return false;
            }
        }
    }
    true
}

/// Edge sets of every four-cycle a-x-b-y of the whole cube, found by listing
/// each pair a < b with each pair of common neighbours x < y. A subgraph has a
/// four-cycle exactly when one of these keeps all four edges. Each cycle
/// is met twice, once per diagonal, and stored once.
fn cube_cycles(d: usize, edges: &[(u8, u8)]) -> ([u64; 24], usize) {
    let n = 1u8 << d;
    let edge = |p: u8, q: u8| {
        let key = (p.min(q), p.max(q));
        edges.iter().position(|&e| e == key)
    };
    let mut cycles = [0; 24];
    let mut len = 0;
    for a in 0..n {
        for b in a + 1..n {
            for x in 0..n {
                for y in x + 1..n {
                    if let (Some(e), Some(f), Some(g), Some(h)) =
                        (edge(a, x), edge(x, b), edge(b, y), edge(y, a))
                    {
                        let cycle = 1 << e | 1 << f | 1 << g | 1 << h;
                        if !cycles[..len].contains(&cycle) {
                            cycles[len] = cycle;
                            len += 1;
                        }
                    }
                }
            }
        }
    }
    (cycles, len)
}

/// Check a deletion mask on the cube of dimension d. Bit e removes edge e.
/// Returns the number of edges kept when the remaining graph has no four-cycle.
pub fn cube_check(d: usize, mask: u32) -> Result<u32, Fault> {
    if !DIMENSIONS.contains(&d) {
        return Err(Fault::Size);
    }
    let (edges, len) = cube_edges(d);
    if (mask as u64) >> len != 0 {
        return Err(Fault::Range);
    }
    if !cube_free(d, &edges[..len], mask as u64) {
        return Err(Fault::FourCycle);
    }
    Ok(len as u32 - mask.count_ones())
}

/// Result of the exhaustive cube search.
#[derive(Debug, PartialEq, Eq, Clone, Copy)]
pub struct Cube {
    /// Edges of the labelled cube.
    pub host_edges: u32,
    /// Fewest deletions that leave no four-cycle.
    pub deleted: u32,
    /// Number of deletion sets of that size that leave no four-cycle.
    pub count: u64,
    /// Deletion sets tested, including every smaller set.
    pub checked: u64,
}

/// Try every deletion set in increasing size until one leaves no four-cycle,
/// then count all sets of that size. No bound on the answer is assumed.
pub fn cube_census(d: usize) -> Result<Cube, Fault> {
    if !DIMENSIONS.contains(&d) {
        return Err(Fault::Size);
    }
    let (edges, len) = cube_edges(d);
    let edges = &edges[..len];
    let (cycles, cycle_count) = cube_cycles(d, edges);
    let cycles = &cycles[..cycle_count];
    let mut checked = 0;
    for deleted in 0..=len as u32 {
        let mut count = 0;
        let mut mask = (1u64 << deleted) - 1;
        while mask < 1 << len {
            checked += 1;
            count += cycles.iter().all(|c| c & mask != 0) as u64;
            if mask == 0 {
                break;
            }
            // Next integer with the same number of set bits.
            let low = mask.isolate_lowest_one();
            let ripple = mask + low;
            mask = ripple | (((ripple ^ mask) >> 2) / low);
        }
        if count > 0 {
            return Ok(Cube {
                host_edges: len as u32,
                deleted,
                count,
                checked,
            });
        }
    }
    unreachable!("deleting every edge leaves no four-cycle")
}

/// WebAssembly interface. Plain integers only, no allocator and no imports.
/// Negative results are the negated `Fault` code.
#[cfg(target_arch = "wasm32")]
mod abi {
    use super::*;
    use core::sync::atomic::{AtomicU64, Ordering::Relaxed};

    static OUT: [AtomicU64; 9] = [const { AtomicU64::new(0) }; 9];

    #[panic_handler]
    fn panic(_: &core::panic::PanicInfo) -> ! {
        core::arch::wasm32::unreachable()
    }

    fn code<T: Into<i64>>(result: Result<T, Fault>) -> i32 {
        match result {
            Ok(value) => value.into() as i32,
            Err(fault) => -(fault as i32),
        }
    }

    /// Value i left by the last census call.
    #[unsafe(no_mangle)]
    pub extern "C" fn out(i: u32) -> u64 {
        OUT.get(i as usize).map_or(0, |v| v.load(Relaxed))
    }

    /// Rows are packed eight bits each, row 0 in the low byte.
    #[unsafe(no_mangle)]
    pub extern "C" fn rows_check(n: u32, packed: u64) -> i32 {
        let rows = packed.to_le_bytes();
        code(match rows.get(..n as usize) {
            Some(_) if n < 8 && packed >> (8 * n) != 0 => Err(Fault::Range),
            Some(rows) => check_rows(rows),
            None => Err(Fault::Size),
        })
    }

    /// Leaves the histogram in out(0..=8).
    #[unsafe(no_mangle)]
    pub extern "C" fn rows_census(n: u32) -> i32 {
        code(census(n as usize).map(|counts| {
            for (slot, count) in OUT.iter().zip(counts) {
                slot.store(count, Relaxed);
            }
            0u32
        }))
    }

    #[unsafe(no_mangle)]
    pub extern "C" fn cube_mask_check(d: u32, mask: u32) -> i32 {
        code(cube_check(d as usize, mask))
    }

    /// Leaves host edges, fewest deletions, count and sets tested in out(0..=3).
    #[unsafe(no_mangle)]
    pub extern "C" fn cube_mask_census(d: u32) -> i32 {
        code(cube_census(d as usize).map(|c| {
            for (slot, value) in
                OUT.iter()
                    .zip([c.host_edges as u64, c.deleted as u64, c.count, c.checked])
            {
                slot.store(value, Relaxed);
            }
            0u32
        }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rows() {
        assert_eq!(check_rows(&[8, 8, 8, 7]), Ok(1));
        assert_eq!(check_rows(&[24, 40, 48, 3, 5, 6]), Ok(2));
        // The four-cycle 0-1-2-3.
        assert_eq!(check_rows(&[10, 5, 10, 5]), Err(Fault::FourCycle));
        assert_eq!(check_rows(&[2, 0, 0, 0]), Err(Fault::Asymmetric));
        assert_eq!(check_rows(&[1, 0, 0, 0]), Err(Fault::Loop));
        assert_eq!(check_rows(&[16, 0, 0, 0]), Err(Fault::Range));
        assert_eq!(check_rows(&[0; 3]), Err(Fault::Size));
        assert_eq!(check_rows(&[0; 9]), Err(Fault::Size));
    }

    #[test]
    fn counts() {
        assert_eq!(census(4).unwrap()[..4], [23, 31, 0, 0]);
        assert_eq!(census(5).unwrap()[..5], [206, 315, 27, 0, 0]);
        assert_eq!(census(3), Err(Fault::Size));
        assert_eq!(census(9), Err(Fault::Size));
    }

    #[test]
    fn cube() {
        assert_eq!(cube_check(2, 1), Ok(3));
        assert_eq!(cube_check(2, 0), Err(Fault::FourCycle));
        assert_eq!(cube_check(2, 16), Err(Fault::Range));
        assert_eq!(cube_check(3, 328), Ok(9));
        assert_eq!(cube_check(3, 329), Ok(8));
        assert_eq!(cube_check(5, 0), Err(Fault::Size));
        let two = cube_census(2).unwrap();
        assert_eq!(
            (two.host_edges, two.deleted, two.count, two.checked),
            (4, 1, 4, 5)
        );
        let three = cube_census(3).unwrap();
        assert_eq!((three.deleted, three.count), (3, 8));
        assert_eq!(three.checked, 1 + 12 + 66 + 220);
        assert_eq!(cube_census(1), Err(Fault::Size));
    }

    /// The cycle list and the common-neighbour definition agree on every
    /// deletion set of the square and the cube, and on a spread of the tesseract.
    #[test]
    fn cycle_list_matches_definition() {
        for d in 2..=4 {
            let (edges, len) = cube_edges(d);
            let edges = &edges[..len];
            let (cycles, count) = cube_cycles(d, edges);
            assert_eq!(count, [1, 6, 24][d - 2]);
            let step = if d == 4 { 104_729 } else { 1 };
            let mut mask = 0u64;
            while mask < 1 << len {
                let listed = cycles[..count].iter().all(|c| c & mask != 0);
                assert_eq!(listed, cube_free(d, edges, mask), "{d} {mask}");
                mask += step;
            }
        }
    }
}
