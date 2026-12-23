//! Offline finite graph census. Orders 4..=8 only. Internal audit disagreement panics.
pub mod cube;
pub mod search;
use serde_json::{Value, json};
pub fn rows(n: usize) -> Value {
    assert!((6..=8).contains(&n));
    let mut result = vec![];
    for k in 4..=n {
        let c = search::census(k);
        assert!(c.best <= 2, "expand the reviewed table");
        result.push(json!({"n":k,"histogram":&c.counts[..k],"witness":&c.witness[..k],"f":c.best+1,"first_forced_star_limit":k-c.best-1,"coverage":1u64<<(k*(k-1)/2)}));
    }
    Value::Array(result)
}

/// Exact comparison includes the canonical witness and all counts.
pub fn verify(edition: &str, candidate: &Value) -> bool {
    match edition {
        "cube" => cube::rows() == *candidate,
        "n6" | "n7" | "n8" => rows((edition.as_bytes()[1] - b'0') as usize) == *candidate,
        _ => false,
    }
}

#[test]
fn rejects_changes() {
    let mut data = rows(6);
    assert!(verify("n6", &data));
    data[0]["witness"][0] = json!(0);
    assert!(!verify("n6", &data));
    data = rows(6);
    data[1]["histogram"][0] = json!(1);
    assert!(!verify("n6", &data));
}
