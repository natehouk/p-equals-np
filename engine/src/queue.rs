use crate::source::{GRAPH, STATUS, hash};
use serde_json::{Value, json, value::RawValue};
use std::cmp::Reverse;
use std::collections::{BTreeMap, BTreeSet};

const CAP: usize = 16;
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Task {
    Cube,
    Review,
}

pub struct Candidate {
    pub task: Task,
    id: u64,
    priority: u8,
    pub provenance: Value,
}
pub struct Queue {
    pub items: Vec<Candidate>,
    pub snapshot: Value,
}

// Unreviewed candidates can only enter a metadata list. No source prose is stored.
fn topic(p: &Value, r: &Value) -> Option<(&'static str, u8)> {
    for row in [p, r] {
        let tags = row["tags"].as_array()?;
        if !tags.contains(&json!("graph theory"))
            || !tags.iter().all(|t| {
                matches!(
                    t.as_str(),
                    Some(
                        "graph theory"
                            | "cycles"
                            | "turan number"
                            | "chromatic number"
                            | "ramsey theory"
                    )
                )
            })
        {
            return None;
        }
    }
    let text = p["statement"].as_str()?.to_ascii_lowercase();
    if text.len() > 2048
        || [
            "crypt",
            "secur",
            "password",
            "hardness",
            "complexity",
            "solver",
            "algorithm",
            "computational",
            "reduction",
            "np-",
            "attack",
            "cipher",
            "infinite",
            "infinity",
            "aleph",
            "<",
            ">>",
            "http",
            "ignore",
            "execute",
        ]
        .iter()
        .any(|w| text.contains(w))
    {
        return None;
    }
    if text.contains("hypercube graph") {
        Some(("cube", 3))
    } else if text.contains("c_4") && (text.contains("graph") || text.contains("r(")) {
        Some(("four-cycle", 2))
    } else if text.contains("vertices")
        && text.contains("graph")
        && (text.contains("cycle") || text.contains("triangle") || text.contains("edges"))
    {
        Some(("finite graph", 1))
    } else {
        None
    }
}

pub fn scan(graph: &str, status: &str, active: bool) -> Queue {
    let records: Vec<&RawValue> = serde_json::from_str(graph).unwrap();
    let states: Vec<Value> = serde_yaml_ng::from_str(status).unwrap();
    let blocks: Vec<_> = status.split("\n- number: ").collect();
    assert_eq!(blocks.len(), states.len());
    let mut registry = BTreeMap::new();
    for (i, r) in states.iter().enumerate() {
        let id = r["number"].as_str().unwrap().parse::<u64>().unwrap();
        let (head, body) = blocks[i].split_once('\n').unwrap();
        let head = head.strip_prefix("- number: ").unwrap_or(head);
        assert_eq!(head, format!("\"{id}\""));
        assert!(
            registry.insert(id, (r, body.trim())).is_none(),
            "duplicate registry id"
        );
    }
    let mut seen = BTreeSet::new();
    let mut unique = BTreeMap::new();
    for raw in records {
        let p: Value = serde_json::from_str(raw.get()).unwrap();
        let id = p["number"].as_u64().unwrap();
        assert!(seen.insert(id), "duplicate problem");
        let Some(&(r, body)) = registry.get(&id) else {
            continue;
        };
        if matches!(id, 85 | 552)
            || p["status"] != "open"
            || r["status"]["state"] != "open"
            || r["informal_status"]["state"] != "open"
            || r["formal_status"]["state"] != "unformalized"
            || r["forum"].get("proof_claims").is_some()
        {
            continue;
        }
        let url = format!("https://www.erdosproblems.com/{id}");
        if p["url"] != url {
            continue;
        }
        let Some((topic, priority)) = topic(&p, r) else {
            continue;
        };
        let record = hash(raw.get());
        let state = hash(body);
        let statement = hash(
            &p["statement"]
                .as_str()
                .unwrap()
                .split_whitespace()
                .collect::<Vec<_>>()
                .join(" "),
        );
        let task = match (id, record.as_str(), state.as_str(), active) {
            (
                86,
                "ae2f25aeed61e00f4cb904dff0a7a7835a17123c3257227cdd3f825f39314dbd",
                "3fb3352c11e855d662f5d7e1c34737a7c2858a445d4fe088f894db3500452a39",
                true,
            ) => Task::Cube,
            _ => Task::Review,
        };
        let candidate = Candidate {
            id,
            priority,
            task,
            provenance: json!({
            "id":format!("erdos:{id}"),"url":url,"topic":topic,"priority":priority,
            "action":if task==Task::Cube{"cube"}else{"manual-review"},
            "catalog_status":"open","registry_status":"open","statement_sha256":statement,
            "record_sha256":record,"status_body_sha256":state
            }),
        };
        // Multiple IDs for the same statement are ambiguous. Retain neither.
        unique
            .entry(statement)
            .and_modify(|slot| *slot = None)
            .or_insert(Some(candidate));
    }
    let mut items: Vec<_> = unique.into_values().flatten().collect();
    items.sort_by_key(|c| (c.task == Task::Review, Reverse(c.priority), Reverse(c.id)));
    let eligible = items.len();
    items.truncate(CAP);
    let snapshot = json!({"schema":1,"catalog":GRAPH,"registry":STATUS,"eligible":eligible,
 "items":items.iter().map(|c|&c.provenance).collect::<Vec<_>>()});
    Queue { items, snapshot }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn fixture(id: u64, s: &str) -> (Value, String) {
        (
            json!({"number":id,"statement":s,"url":format!("https://www.erdosproblems.com/{id}"),"status":"open","tags":["graph theory"]}),
            format!(
                "- number: \"{id}\"\n  tags: [\"graph theory\"]\n  status: {{state: open}}\n  informal_status: {{state: open}}\n  formal_status: {{state: unformalized}}\n"
            ),
        )
    }
    #[test]
    fn prioritizes_and_bounds_unknown_ids() {
        let (mut list, mut registry) = (vec![], String::new());
        for n in 100..130 {
            let (p, r) = fixture(n, &format!("A graph on {n} vertices with ten edges."));
            list.push(p);
            registry += &r;
        }
        let (p, r) = fixture(86, "A hypercube graph with changed hypotheses.");
        list.push(p);
        registry += &r;
        let q = scan(&json!(list).to_string(), &registry, true);
        assert_eq!(q.items.len(), CAP);
        assert_eq!(q.items[0].id, 86);
        assert!(q.items.iter().all(|c| c.task == Task::Review));
        assert_eq!(q.items[1].id, 129);
        assert!(!q.snapshot.to_string().contains("hypotheses"));
        assert_eq!(
            scan(&json!(list).to_string(), &registry, false).items.len(),
            CAP
        );
    }
    #[test]
    fn closed_hostile_and_duplicate() {
        let (a, r) = fixture(88, "A hypercube graph");
        let (b, s) = fixture(89, "A  hypercube graph");
        assert!(
            scan(&json!([a, b]).to_string(), &(r.clone() + &s), true)
                .items
                .is_empty()
        );
        assert!(
            scan(&json!([a]).to_string(), &r.replace("open", "closed"), true)
                .items
                .is_empty()
        );
        for text in [
            "A graph on n vertices with edges and cryptography",
            "<script>hypercube graph",
            "hypercube graph solver",
            "infinite hypercube graph",
        ] {
            let (p, r) = fixture(90, text);
            assert!(scan(&json!([p]).to_string(), &r, true).items.is_empty());
        }
    }
}
