mod search;
mod source;
use serde_json::{Value, json};
use std::{env, fs, io::Write, path::Path, process::Command};

const START: u64 = 1797724800;
const WEEK: u64 = 604800;
fn limit(t: u64) -> usize {
    assert!(
        (START..START + 4 * WEEK).contains(&t),
        "review window expired or clock invalid"
    );
    6 + ((t - START) / WEEK).min(2) as usize
}
fn rows(n: usize) -> Value {
    assert!((6..=8).contains(&n));
    let mut result = vec![];
    for k in 4..=n {
        let c = search::census(k);
        assert!(c.best <= 2, "expand the reviewed table");
        result.push(json!({"n":k,"histogram":&c.counts[..k],"witness":&c.witness[..k],"f":c.best+1,"first_forced_star_limit":k-c.best-1,"coverage":1u64<<(k*(k-1)/2)}));
    }
    Value::Array(result)
}
fn title(n: usize) -> String {
    format!("Four-cycles and stars on 4 to {n} vertices")
}
fn paper(n: usize, t: u64, data: &Value) -> String {
    let mut table = String::new();
    let mut numbers = vec![];
    for row in data.as_array().unwrap() {
        let h = &row["histogram"];
        table += &format!(
            "<tr><th scope=\"row\">{}</th><td>{}</td><td>{}</td><td>{}</td><td>{}</td></tr>\n",
            row["n"], h[0], h[1], h[2], row["f"]
        );
        while numbers.len() < row["first_forced_star_limit"].as_u64().unwrap() as usize {
            let m = numbers.len() + 1;
            assert_eq!(row["n"], [4, 4, 6, 7, 8][m - 1]);
            numbers.push(format!("R({m}) = {}", row["n"]));
        }
    }
    let date = Command::new("/usr/bin/date")
        .args(["-u", "-d", &format!("@{t}"), "+%FT%TZ"])
        .output()
        .unwrap();
    assert!(date.status.success());
    include_str!("paper.html")
        .replace("{TITLE}", &title(n))
        .replace("{DATE}", String::from_utf8(date.stdout).unwrap().trim())
        .replace("{N}", &n.to_string())
        .replace("{ROWS}", &table)
        .replace("{RAMSEY}", &format!("We obtain {}.", numbers.join(", ")))
        .replace("{GRAPH}", source::GRAPH)
        .replace("{STATUS}", source::STATUS)
}
fn index(orders: &[usize]) -> String {
    let mut html = String::from(
        "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><title>Graph census</title><link rel=\"stylesheet\" href=\"/styles.css\"><link rel=\"stylesheet\" href=\"/census.css\"></head><body><main class=\"census\"><nav aria-label=\"Research\"><a href=\"/\">Home</a><a href=\"/#research\">Other mathematics research</a></nav><h1>Graph census</h1><p>Computational notes on Erdős problems 85 and 552. Each edition includes a downloadable paper, labelled graph counts and witnesses. The questions remain beyond the scope of these finite checks.</p><ol>\n",
    );
    for &n in orders.iter().rev() {
        html += &format!("<li><a href=\"n{n}/\">{}</a></li>\n", title(n))
    }
    html + "</ol></main></body></html>\n"
}
fn regular(p: &Path) -> String {
    let m = fs::symlink_metadata(p).unwrap();
    assert!(m.is_file() && m.len() < 65536);
    fs::read_to_string(p).unwrap()
}
fn directory(p: &Path) {
    assert!(fs::symlink_metadata(p).unwrap().is_dir())
}
fn exists(p: &Path) -> bool {
    match fs::symlink_metadata(p) {
        Ok(_) => true,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => false,
        Err(e) => panic!("{e}"),
    }
}
fn write(p: &Path, s: &str) {
    let mut f = fs::File::create_new(p).unwrap();
    f.write_all(s.as_bytes()).unwrap();
    f.sync_all().unwrap()
}
fn publish(root: &Path, t: u64, sources: Value, dry: bool) {
    let n = limit(t);
    let data = rows(n);
    let mut orders = vec![];
    let idx = root.join("index.html");
    if exists(root) {
        directory(root)
    }
    let mut pending = None;
    for k in 6..=8 {
        let dir = root.join(format!("n{k}"));
        let file = dir.join("data.json");
        let old = exists(&dir);
        if !old && k != n {
            continue;
        }
        assert!(k <= n, "refusing regression");
        let stamp = if old {
            directory(&dir);
            let v: Value = serde_json::from_str(&regular(&file)).unwrap();
            let s = v["retrieved_unix"].as_u64().unwrap();
            assert!(s <= t && limit(s) == k);
            s
        } else {
            t
        };
        let subset = &data.as_array().unwrap()[..k - 3];
        let body = paper(k, stamp, &json!(subset));
        let manifest = serde_json::to_string_pretty(
            &json!({"sources":sources,"retrieved_unix":stamp,"rows":subset}),
        )
        .unwrap()
            + "\n";
        if old {
            assert_eq!(regular(&file), manifest, "archive mismatch");
            assert_eq!(regular(&dir.join("index.html")), body, "paper mismatch");
            orders.push(k);
        } else {
            pending = Some((dir, body, manifest))
        }
    }
    let current = if exists(&idx) {
        regular(&idx)
    } else {
        String::new()
    };
    if pending.is_some() {
        assert!(current == index(&orders) || (orders.is_empty() && current.is_empty()));
        orders.push(n)
    }
    let next = index(&orders);
    if current == next {
        println!("Verified through {n}. No changes.");
        return;
    }
    // Recover an interrupted run after the immutable directory rename.
    assert!(current.is_empty() || current == index(&orders[..orders.len() - 1]));
    println!(
        "{} edition n{n}",
        if dry { "Would publish" } else { "Publishing" }
    );
    if dry {
        return;
    }
    if !exists(root) {
        fs::create_dir(root).unwrap()
    }
    let stage = root.join(format!(".stage-{}", std::process::id()));
    fs::create_dir(&stage).unwrap();
    if let Some((dir, body, manifest)) = pending {
        let tmp = stage.join("edition");
        fs::create_dir(&tmp).unwrap();
        write(&tmp.join("data.json"), &manifest);
        write(&tmp.join("index.html"), &body);
        fs::rename(tmp, dir).unwrap();
    }
    let tmp = stage.join("index");
    write(&tmp, &next);
    fs::rename(tmp, idx).unwrap();
    fs::remove_dir(stage).unwrap()
}
fn main() {
    let args: Vec<_> = env::args().skip(1).collect();
    match args.as_slice() {
        [cmd, n] if cmd == "reproduce" => println!(
            "{}",
            serde_json::to_string_pretty(&rows(n.parse().unwrap())).unwrap()
        ),
        [cmd] if cmd == "run" || cmd == "--dry-run" => {
            let public = Path::new(env!("CARGO_MANIFEST_DIR"))
                .parent()
                .unwrap()
                .join("public");
            directory(&public);
            limit(source::now());
            let sources = source::fetch();
            publish(
                &public.join("census"),
                source::now(),
                sources,
                cmd == "--dry-run",
            )
        }
        _ => panic!("expected run | --dry-run | reproduce 6..8"),
    }
}
#[test]
#[should_panic]
fn stale() {
    limit(START + 4 * WEEK);
}
#[test]
fn pipeline() {
    let dir = env::temp_dir().join(format!("census-test-{}", std::process::id()));
    assert!(!exists(&dir));
    publish(&dir, START, Value::Null, true);
    assert!(!exists(&dir));
    publish(&dir, START, Value::Null, false);
    publish(&dir, START + 1, Value::Null, false);
    let file = dir.join("n6/data.json");
    fs::write(file, "{}").unwrap();
    assert!(std::panic::catch_unwind(|| publish(&dir, START + 1, Value::Null, false)).is_err());
    fs::remove_dir_all(dir).unwrap()
}
