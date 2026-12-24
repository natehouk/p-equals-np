mod cube_paper;
use engine::cube;
mod live;
mod queue;
use engine::rows;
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
fn title(n: usize) -> String {
    format!("Four-cycles and stars on 4 to {n} vertices")
}
fn utc(t: u64) -> String {
    let date = Command::new("/usr/bin/date")
        .args(["-u", "-d", &format!("@{t}"), "+%FT%TZ"])
        .output()
        .unwrap();
    assert!(date.status.success());
    String::from_utf8(date.stdout).unwrap().trim().to_owned()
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
    include_str!("paper.html")
        .replace("{TITLE}", &title(n))
        .replace("{DATE}", &utc(t))
        .replace("{SIX}", include_str!("six.html").trim())
        .replace("{N}", &n.to_string())
        .replace("{ROWS}", &table)
        .replace("{RAMSEY}", &format!("We obtain {}.", numbers.join(", ")))
        .replace("{GRAPH}", source::GRAPH)
        .replace("{STATUS}", source::STATUS)
}
fn index(orders: &[usize]) -> String {
    let mut html = String::from(
        "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><title>Graph census</title><link rel=\"canonical\" href=\"https://pequalsnp.org/census/\"><link rel=\"stylesheet\" href=\"/styles.css\"><link rel=\"stylesheet\" href=\"/census.css\"><link rel=\"icon\" href=\"/favicon.ico\" type=\"image/x-icon\"><link rel=\"icon\" href=\"/favicon.svg\" type=\"image/svg+xml\" sizes=\"any\"><link rel=\"apple-touch-icon\" sizes=\"180x180\" href=\"/apple-touch-icon.png\"><meta name=\"description\" content=\"Graph census published alongside Nathaniel J. Houk’s thesis on P versus NP.\"></head><body><main class=\"census\"><nav aria-label=\"Research\"><a href=\"/\">Home</a><a href=\"/#research\">Other mathematics research</a></nav><h1>Graph census</h1><p>Computational notes on Erdős problems 85, 552 and 86. Each edition includes a downloadable paper, labelled graph counts and witnesses. The questions remain beyond the scope of these finite checks.</p><p><a href=\"cube/\">Deleting one edge per square in small hypercubes</a></p><ol>\n",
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
// Never reuse a pre-existing path, even if an interrupted process had our PID.
fn stage_dir(parent: &Path) -> std::path::PathBuf {
    let base = format!(".stage-{}", std::process::id());
    for i in 0..128 {
        let path = if i == 0 {
            parent.join(&base)
        } else {
            parent.join(format!("{base}-{i}"))
        };
        match fs::create_dir(&path) {
            Ok(()) => return path,
            Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => continue,
            Err(e) => panic!("cannot create stage: {e}"),
        }
    }
    panic!("no available stage directory")
}

fn save_data(stage: &Path, file: &Path, manifest: &str) {
    let archive = file.parent().unwrap();
    if !exists(archive) {
        fs::create_dir(archive).unwrap()
    }
    directory(archive);
    let tmp = stage.join("data");
    write(&tmp, manifest);
    fs::rename(tmp, file).unwrap();
}

fn publish(root: &Path, archive: &Path, t: u64, sources: Value, dry: bool) {
    let n = limit(t);
    publish_verified(root, archive, t, sources, dry, &rows(n))
}

// Papers go to the public root. The original data goes to the archive, which is not served.
fn publish_verified(root: &Path, archive: &Path, t: u64, sources: Value, dry: bool, data: &Value) {
    let n = limit(t);
    let mut orders = vec![];
    let idx = root.join("index.html");
    if exists(root) {
        directory(root)
    }
    let mut pending = None;
    for k in 6..=8 {
        let dir = root.join(format!("n{k}"));
        let file = archive.join(format!("n{k}.json"));
        let old = exists(&dir);
        if !old && k != n {
            continue;
        }
        assert!(k <= n, "refusing regression");
        // Data is archived before its paper, so an interruption can leave it alone.
        let saved = exists(&file);
        assert!(saved || !old, "archive missing");
        let stamp = if saved {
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
        if saved {
            assert_eq!(regular(&file), manifest, "archive mismatch");
        }
        if old {
            directory(&dir);
            assert_eq!(regular(&dir.join("index.html")), body, "paper mismatch");
            orders.push(k);
        } else {
            pending = Some((dir, body, (!saved).then_some((file, manifest))))
        }
    }
    // Validate against the archive before adding a new edition. Only one
    // completed rename can be outstanding, including the first publication.
    let current = exists(&idx).then(|| regular(&idx));
    let archived = index(&orders);
    let repair = match current.as_deref() {
        Some(body) if !orders.is_empty() && body == archived => false,
        Some(body) if orders.len() >= 2 && body == index(&orders[..orders.len() - 1]) => true,
        None if orders.len() <= 1 => !orders.is_empty(),
        _ => panic!("index mismatch"),
    };
    if pending.is_some() {
        orders.push(n);
    } else if !repair {
        println!("Verified through {n}. No changes.");
        return;
    }
    let next = index(&orders);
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
    let stage = stage_dir(root);
    // Repair first so another interruption cannot leave the index two behind.
    if repair && pending.is_some() {
        let tmp = stage.join("repair");
        write(&tmp, &archived);
        fs::rename(tmp, &idx).unwrap();
    }
    if let Some((dir, body, manifest)) = pending {
        let tmp = stage.join("edition");
        fs::create_dir(&tmp).unwrap();
        write(&tmp.join("index.html"), &body);
        if let Some((file, manifest)) = manifest {
            save_data(&stage, &file, &manifest);
        }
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
        [cmd] if cmd == "cube" => println!("{}", cube::rows()),
        [cmd, n] if cmd == "reproduce" => println!(
            "{}",
            serde_json::to_string_pretty(&rows(n.parse().unwrap())).unwrap()
        ),
        [cmd] if matches!(cmd.as_str(), "run" | "--dry-run" | "discover") => live::run(cmd),
        _ => panic!("expected run | --dry-run | discover | cube | reproduce 6..8"),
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
    publish(&dir, &dir.join("data"), START, Value::Null, true);
    assert!(!exists(&dir));
    publish(&dir, &dir.join("data"), START, Value::Null, false);
    publish(&dir, &dir.join("data"), START + 1, Value::Null, false);
    // An interruption after archiving leaves data without a paper. The first stamp survives.
    let file = dir.join("data/n6.json");
    let first = regular(&file);
    assert!(!exists(&dir.join("n6/data.json")));
    fs::remove_dir_all(dir.join("n6")).unwrap();
    fs::remove_file(dir.join("index.html")).unwrap();
    publish(&dir, &dir.join("data"), START + 1, Value::Null, false);
    assert_eq!(regular(&file), first);
    assert!(regular(&dir.join("n6/index.html")).contains("href=\"/api/v1/n6/data.json\""));
    fs::write(file, "{}").unwrap();
    assert!(
        std::panic::catch_unwind(|| publish(
            &dir,
            &dir.join("data"),
            START + 1,
            Value::Null,
            false
        ))
        .is_err()
    );
    fs::remove_dir_all(dir).unwrap()
}

#[cfg(test)]
mod recovery {
    use super::*;
    // Exercise filesystem transitions with synthetic rows for the two largest orders.
    fn fixture() -> Value {
        let mut data = rows(6);
        for n in 7..=8 {
            data.as_array_mut().unwrap().push(json!({
                "n":n,"histogram":[0,0,1],"f":3,"first_forced_star_limit":n-3
            }));
        }
        data
    }
    #[test]
    fn across_windows() {
        let data = fixture();
        for k in [6, 7] {
            let root = stage_dir(&env::temp_dir());
            let idx = root.join("index.html");
            let run = |n: u64, dry| {
                publish_verified(
                    &root,
                    &root.join("data"),
                    START + (n - 6) * WEEK,
                    Value::Null,
                    dry,
                    &data,
                )
            };
            run(6, false);
            if k == 6 {
                fs::remove_file(&idx).unwrap()
            } else {
                run(7, false);
                fs::write(&idx, index(&[6])).unwrap();
            }
            run(k + 1, true);
            assert!(!root.join(format!("n{}", k + 1)).exists());
            if k == 6 {
                assert!(!exists(&idx))
            } else {
                assert_eq!(regular(&idx), index(&[6]))
            }
            run(k + 1, false);
            let orders: Vec<_> = (6..=k as usize + 1).collect();
            assert_eq!(regular(&idx), index(&orders));
            run(k + 1, false);
            fs::remove_dir_all(root).unwrap();
        }
    }
    #[test]
    fn reject_invalid_index_and_archive() {
        let root = stage_dir(&env::temp_dir());
        let idx = root.join("index.html");
        let data = fixture();
        let run = |n: u64| {
            publish_verified(
                &root,
                &root.join("data"),
                START + (n - 6) * WEEK,
                Value::Null,
                false,
                &data,
            )
        };
        for k in 6..=8 {
            run(k)
        }
        for bogus in [index(&[6]), index(&[7, 8]), String::new()] {
            fs::write(&idx, &bogus).unwrap();
            assert!(std::panic::catch_unwind(|| run(8)).is_err());
            assert_eq!(regular(&idx), bogus);
        }
        fs::remove_file(&idx).unwrap();
        assert!(std::panic::catch_unwind(|| run(8)).is_err());
        fs::write(&idx, index(&[6, 7])).unwrap();
        fs::write(root.join("n8/index.html"), "changed").unwrap();
        assert!(std::panic::catch_unwind(|| run(8)).is_err());
        assert_eq!(regular(&idx), index(&[6, 7]));
        fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn leave_stale_paths_intact() {
        let root = stage_dir(&env::temp_dir());
        let name = format!(".stage-{}", std::process::id());
        let stale = root.join(&name);
        fs::create_dir(&stale).unwrap();
        write(&stale.join("marker"), "keep");
        let collision = root.join(format!("{name}-1"));
        write(&collision, "other");
        publish(&root, &root.join("data"), START, Value::Null, false);
        assert_eq!(regular(&stale.join("marker")), "keep");
        assert_eq!(regular(&collision), "other");
        assert_eq!(regular(&root.join("index.html")), index(&[6]));
        fs::remove_dir_all(root).unwrap();
    }
}
