//! Generate into a new directory only. The checkout is a trusted input.
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use std::{fs, path::Path};

fn save(dir: &Path, name: &str, value: Value) {
    fs::write(dir.join(name), format!("{value}\n")).unwrap();
}

fn asset(path: &Path) -> Value {
    let bytes = fs::read(path).unwrap();
    json!({"bytes":bytes.len(),"sha256":format!("{:x}",Sha256::digest(bytes))})
}

fn main() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../public/census");
    let archive = Path::new(env!("CARGO_MANIFEST_DIR")).join("archive");
    let out = std::env::args_os().nth(1).expect("new output directory");
    let out = Path::new(&out);
    fs::create_dir(out).unwrap();
    let mut editions = vec![];
    for id in ["cube", "n6", "n7", "n8"] {
        let src = root.join(id);
        if !src.try_exists().unwrap() {
            assert!(matches!(id, "n7" | "n8"));
            continue;
        }
        let dir = out.join(id);
        fs::create_dir(&dir).unwrap();
        let original = archive.join(format!("{id}.json"));
        let data: Value = serde_json::from_slice(&fs::read(&original).unwrap()).unwrap();
        let rows = &data["rows"];
        assert!(engine::verify(id, rows));
        let cube = id == "cube";
        let mut sizes = vec![];
        for row in rows.as_array().unwrap() {
            let size = row[if cube { "dimension" } else { "n" }].as_u64().unwrap() as usize;
            let pages = dir.join(size.to_string());
            fs::create_dir(&pages).unwrap();
            let mut page = Vec::new();
            let mut count = 0usize;
            let mut index = 0;
            let mut flush = |page: &mut Vec<Value>| {
                if !page.is_empty() {
                    save(
                        &pages,
                        &format!("{index}.json"),
                        json!({"edition":id,"size":size,"page":index,"graphs":page}),
                    );
                    index += 1;
                    page.clear();
                }
            };
            let mut emit = |graph| {
                count += 1;
                page.push(graph);
                if page.len() == 512 {
                    flush(&mut page);
                }
            };
            if cube {
                for mask in row["deleted_masks"].as_array().unwrap() {
                    emit(mask.clone());
                }
                assert_eq!(count, row["count"]);
            } else {
                let c = engine::search::enumerate(size, |g| emit(json!(g)));
                assert_eq!(count as u64, c.counts.iter().sum::<u64>());
            }
            flush(&mut page);
            sizes.push(json!({"size":size,"count":count,"pages":index,"row":row}));
        }
        let problems = if cube { json!([86]) } else { json!([85, 552]) };
        // Deploy previews inject a toolbar into HTML responses. Serve exact bytes as text.
        fs::copy(src.join("index.html"), dir.join("paper.txt")).unwrap();
        // The archived original is not public. This copy is the only download.
        fs::copy(&original, dir.join("data.json")).unwrap();
        let download = asset(&original);
        save(
            &dir,
            "metadata.json",
            json!({"edition":id,"problems":problems,"retrieved_unix":data["retrieved_unix"],"sizes":sizes,"encoding":if cube{"deleted_mask"}else{"adjacency_rows"},"paper":asset(&src.join("index.html")),"data":download}),
        );
        save(
            &dir,
            "verification.json",
            json!({"edition":id,"verified":true,"data":download,"rows":rows,"methods":if cube{["face covers","common neighbours"]}else{["vertex insertion","edge decisions"]}}),
        );
        editions.push(json!({"edition":id,"problems":problems}));
    }
    // The contract and the guide are edited in the published tree and copied unchanged.
    // The contract's version names this tree.
    let published = root.join("../api/v1");
    for name in ["openapi.json", "index.html", "api.css", "try.js"] {
        fs::copy(published.join(name), out.join(name)).unwrap();
    }
    let spec: Value = serde_json::from_slice(&fs::read(out.join("openapi.json")).unwrap()).unwrap();
    let version = spec["info"]["version"].as_str().unwrap();
    assert!(version.starts_with("1."));
    save(
        out,
        "version.json",
        json!({"api":spec["info"]["title"],"major":1,"version":version,"openapi":"/api/v1/openapi.json",
 "changelog":"https://github.com/natehouk/p-equals-np/blob/master/interfaces/CHANGELOG.md",
 "policy":"https://github.com/natehouk/p-equals-np/blob/master/interfaces/VERSIONING.md",
 "deprecated":false,"sunset":null}),
    );
    save(
        out,
        "index.json",
        json!({"editions":editions,"page_size":512}),
    );
}
