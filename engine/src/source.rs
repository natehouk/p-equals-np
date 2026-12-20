use serde_json::{Value, json, value::RawValue};
use sha2::{Digest, Sha256};
use std::{
    collections::BTreeSet,
    process::Command,
    time::{Duration, SystemTime, UNIX_EPOCH},
};
pub const GRAPH: &str = "https://raw.githubusercontent.com/graph-theory-AI/graph-conjectures/main/data/erdos_graph.json";
pub const STATUS: &str =
    "https://raw.githubusercontent.com/teorth/erdosproblems/main/data/problems.yaml";
pub fn hash(s: &str) -> String {
    format!("{:x}", Sha256::digest(s))
}
pub fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs()
}
const ROBOTS: &str = "https://raw.githubusercontent.com/robots.txt";
fn get(url: &str, code: &str) -> String {
    assert!(matches!(url, GRAPH | STATUS | ROBOTS), "unsupported URL");
    const HOST: &str = "raw.githubusercontent.com:443:185.199.108.133,185.199.109.133,185.199.110.133,185.199.111.133";
    let r = Command::new("/usr/bin/curl")
        .args([
            "-q",
            "--silent",
            "--show-error",
            "--proto",
            "=https",
            "--noproxy",
            "*",
            "--resolve",
            HOST,
            "--max-filesize",
            "1048576",
            "--connect-timeout",
            "5",
            "--max-time",
            "20",
            "-A",
            "PequalsnpCensus/1 (+https://pequalsnp.org/)",
            "-w",
            "\n%{http_code}\n%header{date}",
            url,
        ])
        .output()
        .unwrap();
    assert!(r.status.success(), "fetch failed");
    decode(String::from_utf8(r.stdout).unwrap(), code)
}
fn decode(raw: String, code: &str) -> String {
    let (raw, date) = raw.rsplit_once('\n').unwrap();
    let (body, status) = raw.rsplit_once('\n').unwrap();
    assert_eq!(status, code, "unexpected response or redirect");
    assert!(date.ends_with(" GMT") && date.len() == 29);
    let time = Command::new("/usr/bin/date")
        .arg(format!("--date={date}"))
        .arg("+%s")
        .output()
        .unwrap();
    let server = String::from_utf8(time.stdout)
        .unwrap()
        .trim()
        .parse::<u64>()
        .unwrap();
    assert!(server.abs_diff(now()) < 900, "stale HTTP response");
    body.into()
}
#[derive(Clone, Copy)]
enum Adapter {
    Degree,
    Star,
}
impl Adapter {
    fn spec(self) -> (u64, &'static str, &'static str) {
        match self {
            Self::Degree => (
                85,
                "6499b3299e2fd0db57d77fe3c0a768d82d0235384bc22c10370fd6a2a54d9298",
                "dc641cbe964d9f60bc40bc74e10c1514d80f2229b4ad9bc1d76f1ed4164fde4a",
            ),
            Self::Star => (
                552,
                "66d71369581f8c27045e5e8c777faffa15a8a3e7264ee38841a5e82e23cb70cb",
                "ec9ef8f841695a71c2fc745e4fc40acf3bee34505be10560d2e922e8593f1ce3",
            ),
        }
    }
}
pub fn discover(graph: &str, status: &str) -> Value {
    let records: Vec<&RawValue> = serde_json::from_str(graph).unwrap();
    let states: Vec<Value> = serde_yaml_ng::from_str(status).unwrap();
    let blocks: Vec<_> = status.split("\n- number: ").collect();
    assert_eq!(blocks.len(), states.len());
    let mut seen = BTreeSet::new();
    let mut matches = vec![];
    for raw in records {
        let p: Value = serde_json::from_str(raw.get()).unwrap();
        let id = p["number"].as_u64().unwrap();
        assert!(seen.insert(id), "duplicate problem");
        for adapter in [Adapter::Degree, Adapter::Star] {
            let (number, statement, review) = adapter.spec();
            if id != number {
                continue;
            }
            assert_eq!(hash(raw.get()), statement, "statement record changed");
            assert_eq!(p["status"], "open");
            let indices: Vec<_> = states
                .iter()
                .enumerate()
                .filter(|(_, r)| r["number"].as_str().unwrap().parse::<u64>().unwrap() == id)
                .collect();
            assert_eq!(indices.len(), 1, "ambiguous status");
            let (i, r) = indices[0];
            assert_eq!(r["status"]["state"], "open");
            assert_eq!(r["informal_status"]["state"], "open");
            assert_eq!(
                hash(blocks[i].split_once('\n').unwrap().1.trim()),
                review,
                "status record changed"
            );
            matches.push((
                id,
                json!({
                    "id":format!("erdos:{id}"),
                    "url":p["url"],
                    "citations":p["citation_keys_full"],
                    "status":r["status"],
                    "statement_record_sha256":statement,
                    "status_body_sha256":review
                }),
            ));
        }
    }
    assert_eq!(matches.len(), 2, "missing supported question");
    matches.sort_by_key(|r| r.0);
    let matches: Vec<_> = matches.into_iter().map(|(_, record)| record).collect();
    json!({"catalog":GRAPH,"registry":STATUS,"records":matches})
}
pub fn fetch() -> (String, String) {
    assert_eq!(
        get(ROBOTS, "404"),
        "404: Not Found",
        "robots policy needs review"
    );
    std::thread::sleep(Duration::from_secs(2));
    let graph = get(GRAPH, "200");
    std::thread::sleep(Duration::from_secs(2));
    (graph, get(STATUS, "200"))
}
#[test]
#[should_panic(expected = "statement record changed")]
fn changed() {
    discover(
        r#"[{"number":85,"status":"open","statement":"changed"}]"#,
        "- number: \"85\"",
    );
}
#[test]
#[should_panic(expected = "duplicate problem")]
fn duplicate() {
    discover(r#"[{"number":1},{"number":1}]"#, "- number: \"1\"");
}
#[test]
#[should_panic(expected = "unsupported URL")]
fn foreign_host() {
    get("https://example.org/", "200");
}
#[test]
#[should_panic(expected = "unexpected response")]
fn redirect() {
    decode("body\n302\n".into(), "200");
}
#[test]
#[should_panic(expected = "stale HTTP")]
fn stale_response() {
    decode("body\n200\nSun, 20 Dec 2020 12:00:00 GMT".into(), "200");
}
