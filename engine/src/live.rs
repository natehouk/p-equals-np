use super::*;
use queue::Task;

fn save_queue(path: &Path, t: u64, mut snapshot: Value, dry: bool) {
    let old = if exists(path) {
        regular(path)
    } else {
        String::new()
    };
    let mut stamp = t;
    if !old.is_empty() {
        let mut prior: Value = serde_json::from_str(&old).unwrap();
        assert_eq!(prior["schema"], 1);
        let s = prior
            .as_object_mut()
            .unwrap()
            .remove("retrieved_unix")
            .unwrap()
            .as_u64()
            .unwrap();
        assert!(s >= START && s <= t);
        if prior == snapshot && (s - START) / WEEK == (t - START) / WEEK {
            stamp = s
        }
    }
    snapshot["retrieved_unix"] = json!(stamp);
    let body = serde_json::to_string_pretty(&snapshot).unwrap() + "\n";
    println!(
        "{} eligible, {} queued",
        snapshot["eligible"],
        snapshot["items"].as_array().unwrap().len()
    );
    if old != body && !dry {
        let stage = stage_dir(path.parent().unwrap());
        let tmp = stage.join("snapshot");
        write(&tmp, &body);
        fs::rename(tmp, path).unwrap();
        fs::remove_dir(stage).unwrap();
    }
}

fn cube_note(dir: &Path, file: &Path, t: u64, candidate: &Value, dry: bool) {
    let old = exists(dir);
    // Data is archived before its paper, so an interruption can leave it alone.
    let saved = exists(file);
    assert!(saved || !old, "archive missing");
    let stamp = if saved {
        let data: Value = serde_json::from_str(&regular(file)).unwrap();
        let s = data["retrieved_unix"].as_u64().unwrap();
        assert!(s >= START && s <= t && s < START + 8 * WEEK);
        s
    } else {
        t
    };
    let rows = cube::rows();
    let html = cube_paper::paper(&rows, &utc(stamp));
    let manifest = serde_json::to_string_pretty(&json!({
    "rows":rows,"retrieved_unix":stamp,"catalog":source::GRAPH,"registry":source::STATUS,
    "source":candidate
    }))
    .unwrap()
        + "\n";
    if saved {
        assert_eq!(regular(file), manifest);
    }
    if old {
        directory(dir);
        assert_eq!(regular(&dir.join("index.html")), html);
    } else if !dry {
        let tmp = stage_dir(dir.parent().unwrap());
        let edition = tmp.join("edition");
        fs::create_dir(&edition).unwrap();
        write(&edition.join("index.html"), &html);
        if !saved {
            save_data(&tmp, file, &manifest);
        }
        fs::rename(edition, dir).unwrap();
        fs::remove_dir(tmp).unwrap();
    }
    println!("Verified Erdős 86 in dimensions 2 through 4");
}

pub fn run(cmd: &str) {
    let engine = Path::new(env!("CARGO_MANIFEST_DIR"));
    let public = engine.parent().unwrap().join("public");
    directory(&public);
    let (graph, status) = source::fetch();
    let t = source::now();
    assert!(t >= START);
    let dry = cmd == "--dry-run";
    let queue = queue::scan(&graph, &status, t < START + 8 * WEEK);
    save_queue(&engine.join("candidates.json"), t, queue.snapshot, dry);
    if cmd == "discover" {
        return;
    }
    let root = public.join("census");
    let archive = engine.join("archive");
    if exists(&root) {
        directory(&root)
    }
    if t < START + 4 * WEEK {
        let sources = source::discover(&graph, &status);
        publish(&root, &archive, t, sources, dry)
    } else {
        println!("Census review expired. Skipping census publication.")
    }
    if let Some(selected) = queue.items.iter().find(|c| c.task != Task::Review) {
        match selected.task {
            Task::Cube => cube_note(
                &root.join("cube"),
                &archive.join("cube.json"),
                t,
                &selected.provenance,
                dry,
            ),
            Task::Review => unreachable!(),
        }
    } else {
        println!("No current reviewed extension. No new note published.")
    }
}

#[test]
fn refresh_after_expiry() {
    let path = env::temp_dir().join(format!("queue-test-{}", std::process::id()));
    assert!(!exists(&path));
    let q = json!({"schema":1,"items":[],"eligible":0});
    let t = START + 10 * WEEK;
    save_queue(&path, t, q.clone(), true);
    assert!(!exists(&path));
    save_queue(&path, t, q.clone(), false);
    let prior = regular(&path);
    save_queue(&path, t + 10, q.clone(), false);
    assert_eq!(prior, regular(&path));
    save_queue(&path, t + WEEK, q, false);
    assert_ne!(prior, regular(&path));
    fs::remove_file(path).unwrap()
}
