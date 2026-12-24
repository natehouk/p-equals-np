//! The request-time checker against the engine's two enumerations and the published data.
use serde_json::Value;

fn published(id: &str) -> Vec<Value> {
    let path = format!(
        "{}/../public/census/{id}/data.json",
        env!("CARGO_MANIFEST_DIR")
    );
    let data: Value = serde_json::from_slice(&std::fs::read(path).unwrap()).unwrap();
    data["rows"].as_array().unwrap().clone()
}

fn numbers<T: TryFrom<u64>>(value: &Value) -> Vec<T> {
    let list = value.as_array().unwrap().iter();
    list.map(|x| T::try_from(x.as_u64().unwrap()).ok().unwrap())
        .collect()
}

/// Every graph the engine emits passes the checker with the same minimum degree,
/// and both sides count the same histogram. Use release mode: order 8 has 4,599,908 graphs.
fn orders(range: std::ops::RangeInclusive<usize>) {
    for n in range {
        let mut seen = [0u64; 9];
        let census = engine::search::enumerate(n, |rows| {
            seen[checker::check_rows(rows).unwrap() as usize] += 1;
        });
        assert_eq!(seen, census.counts);
        assert_eq!(checker::census(n), Ok(census.counts));
        assert_eq!(
            checker::check_rows(&census.witness[..n]),
            Ok(census.best as u32)
        );
    }
}

#[test]
fn orders_four_to_eight() {
    orders(4..=8)
}

#[test]
fn published_orders() {
    let rows = published("n6");
    assert!(engine::verify("n6", &Value::Array(rows.clone())));
    for row in rows {
        let n = row["n"].as_u64().unwrap() as usize;
        let histogram: Vec<u64> = numbers(&row["histogram"]);
        let counts = checker::census(n).unwrap();
        assert_eq!(counts[..n], histogram[..]);
        assert!(counts[n..].iter().all(|&c| c == 0));
        let best = counts.iter().rposition(|&c| c > 0).unwrap() as u64;
        assert_eq!(best + 1, row["f"]);
        let witness: Vec<u8> = numbers(&row["witness"]);
        assert_eq!(checker::check_rows(&witness), Ok(best as u32));
    }
}

#[test]
fn published_cubes() {
    let rows = published("cube");
    assert!(engine::verify("cube", &Value::Array(rows.clone())));
    for row in rows {
        let d = row["dimension"].as_u64().unwrap() as usize;
        let edges = row["host_edges"].as_u64().unwrap();
        let maximum = row["maximum"].as_u64().unwrap();
        let found = checker::cube_census(d).unwrap();
        assert_eq!(found.host_edges as u64, edges);
        assert_eq!(edges - found.deleted as u64, maximum);
        assert_eq!(found.count, row["count"].as_u64().unwrap());
        // The engine tests sets of the final size only. The checker also tests every smaller set.
        let mut smaller = 0;
        let mut choose = 1u64;
        for k in 0..found.deleted as u64 {
            smaller += choose;
            choose = choose * (edges - k) / (k + 1);
        }
        assert_eq!(found.checked - smaller, row["checked"].as_u64().unwrap());
        let masks: Vec<u32> = numbers(&row["deleted_masks"]);
        assert_eq!(masks.len() as u64, found.count);
        for mask in masks {
            assert_eq!(checker::cube_check(d, mask), Ok(maximum as u32));
            // Restoring any deleted edge closes a four-cycle.
            for e in (0..edges).filter(|e| mask >> e & 1 == 1) {
                assert_eq!(
                    checker::cube_check(d, mask ^ 1 << e),
                    Err(checker::Fault::FourCycle)
                );
            }
        }
    }
}
