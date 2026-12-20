# Four-cycle census

From the checkout root, the unattended command is

```sh
./engine/weekly.sh
```

Use `./engine/weekly.sh --dry-run` for the same live checks without publication. Run once weekly in a trusted, single-writer checkout with Rust 2024 (tested with Cargo 1.100.1), Bash, flock, GNU coreutils and /usr/bin/curl 8.14.1 with the system TLS trust store. The wrapper builds locked dependencies, locks the engine directory and bounds the executable to 512 MiB virtual memory, 120 CPU seconds and 240 wall seconds. Build time is separate. There is no scheduler, credential, upload, commit or deploy step. Review the diff under engine/candidates.json and public/census before submitting a PR.

## Live discovery and publication

Run `./engine/weekly.sh discover` to refresh only `engine/candidates.json`. The usual weekly command performs discovery first and then generates or checks the papers. Dry-run writes neither queue nor pages. Discovery continues after the search ceiling and both review deadlines. Source fetch failures leave the old queue as a historical snapshot. A successful discovery can update it even when a subsequent paper check fails. Never use a saved entry to authorize execution.

1. Join the live catalogues on numeric Erdős ID and require the canonical problem URL. Exclude the two original census inputs. Require open catalogue, informal and registry status, unformalized formal status and no recorded proof-claim field. Restrict tags and statement patterns to graph topics. This is a conservative metadata filter, not semantic verification. A duplicate ID aborts the scan. Drop ambiguous whitespace-normalized statements shared by multiple eligible IDs.
2. Keep up to 16 records, prioritizing validated tasks, then cube, four-cycle and other finite graph topics, then higher IDs. The first snapshot found 24 eligible entries. Each entry supplies both source record digests, status, topic and canonical ID. Source URLs and the first retrieval of that snapshot in the UTC week are shared. Changed results refresh immediately. The queue is replaced atomically. No problem prose, markup or remote instructions reach a template or shell.
3. Dispatch the first supported extension from the freshly computed queue. Only the exact reviewed record and status fingerprints for Erdős 86 can select Cube. A changed statement, expired review or different ID cannot select it. Review-only candidates need mathematical review and an adapter before computation. Cube review expires 14 February 2027 UTC independently of the earlier census deadline. After expiry the existing note remains archived. Refresh only after a new status and literature check.
4. The census lives under `public/census/n6/`, then n7 and n8. The initial paper includes a direct classification giving 520 graphs, with its original data and retrieval time unchanged. The separate `public/census/cube/` note has its own HTML and data.json with **all** extremizing deletion masks. The face enumeration and an independent common-neighbour check agree on 4, 8 and 8 labelled solutions in dimensions 2 through 4. The second method tests 10,518,300 masks at the largest size. Run the offline cube command below to regenerate those rows. The site index is `public/census/index.html`.

## Review and search boundaries

* The first window starts 20 December 2026 UTC at order 6. The ceiling advances to 7 on 27 December and 8 on 3 January. Each edition includes all orders from 4. A missed window skips its separate edition. No new edition appears at saturation. Census publication pauses on 17 January 2027 pending fresh literature and status review. Preserve START and past limits when extending the review window.
* source.rs reads Marc Lelarge’s [graph catalogue](https://github.com/graph-theory-AI/graph-conjectures) and the [community status registry](https://github.com/teorth/erdosproblems). The former supplies statements and bibliography keys, the latter an independent status gate. Both draw on Erdős Problems. They may lag the literature. Registry last_update is a transition date, distinct from snapshot time. The paper links the original questions, previous table and recent finite drop report. Only facts, keys, links and digests are retained. The restatements are original. Do not copy upstream datasets into this tree.
* Only three exact HTTPS URLs are reachable with fixed public GitHub addresses, normal TLS validation, no redirect following or proxy, a 1 MiB maximum per response, five-second connect and twenty-second total timeouts and two seconds between requests. A changed robots response (currently 404), stale Date header (15 minutes), parse failure, duplicate or missing mapping, change in either reviewed record or non-open status blocks the affected publication. The digests cover each raw JSON object and the trimmed YAML body following its number line. Formatting changes can require review. Check the original statements, citations, status, usage terms and new literature before changing a fingerprint. Never refresh pins automatically.
* Degree and Star are a paired allowlist. Cube uses a separate reviewed mapping. Unreviewed records cannot initiate computation. To extend, add a reviewed adapter, domain-specific bounded enumeration, independent audit, negative fixtures and a versioned paper template. Keep cryptography, security, general hardness and solver research outside this pipeline. No source text is interpolated into HTML. Only fixed strings, UTC dates and numeric results enter templates. Metadata is serialized as JSON.
* search.rs compares an adjacency-bitset vertex insertion census to an edge inclusion tree on a Boolean matrix. The largest tree accounts for 268,435,456 labelled graphs before pruning. The paper gives the reduction. In data.json, first_forced_star_limit is the largest leaf count forced at that order when the red graph has no square. The first six-vertex edition counts 54, 548 and 7,984 square-free graphs at orders 4, 5 and 6. It recovers R(1)=4, R(2)=4 and R(3)=6.
* main.rs recomputes rather than trusting checkpoints. Existing manifests retain the first successful retrieval time and are checked with their papers byte for byte. New immutable directories are renamed into place before the generated index is atomically replaced. A rerun in the same or a later active window can repair an index missing exactly the latest verified edition. A missing file is accepted only before publication or with one verified edition. Empty files, unexpected contents and larger gaps fail closed. Dry-run checks the same states without writing. The prior index is repaired before the next edition rename so a repeat interruption leaves at most one missing link. Queue, census and cube staging use exclusive directory creation and try up to 128 names on collisions. Existing paths are never reused or removed. Inspect leftover .stage-* directories manually. There is no recursive cleanup in production. Symlinks in managed paths, mismatches and invalid inputs stop the run with nonzero exit. Keep existing templates and source metadata available for replay when introducing a new version.

## Verification

```sh
cd engine
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked
cargo run --release --locked -- reproduce 6
cargo run --release --locked -- reproduce 8
cargo run --release --locked -- cube
```

Reproduction takes an order from 6 to 8, works offline after the build and prints only the rows. Compare with the JSON download. Tests cover coverage gaps, witness corruption, changed statements, duplicates, foreign URLs, redirects, stale responses, review expiry, dry-run, replay and archive corruption. To preview, serve public with `python3 -m http.server --directory public --bind 127.0.0.1` from the root and open /census/. Verify navigation and both downloads on narrow and desktop screens.
