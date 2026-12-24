# Finite graph census

The published papers are under `public/census`. Their data is served only at
`/api/v1/{edition}/data.json`. The original files, with the first retrieval
time and source record, are archived unserved in `engine/archive`.
Netlify publishes `public` unchanged. The [OpenAPI document](../public/api/v1/openapi.json)
and the data resources are static files. One Netlify Function recomputes
verification requests. The API is public and read-only: there are no
credentials, accounts or write operations. Run examples from the checkout root.

The API is at major version 1 under `/api/v1`. Read the
[versioning policy](VERSIONING.md) and the [changelog](CHANGELOG.md).
Every response carries `X-API-Version`, and `/api/v1/version` reports the
version. Clients here use the `/api/v1` paths and pin major version 1.

## Preview and REST

Run `node interfaces/serve.mjs 8000` (Node 20 or later, no packages). It serves
`public` on 127.0.0.1 and runs the same verification function that is hosted.
Visit [the guide](http://127.0.0.1:8000/api/v1/) or use another shell.

```sh
base=http://127.0.0.1:8000
curl -fsS "$base/api/v1/index.json"
curl -fsS "$base/api/v1/version"
curl -fsS "$base/api/v1/n6/metadata.json"
curl -fsS "$base/api/v1/n6/6/15.json"
curl -fsS "$base/api/v1/cube/verification.json"
curl -fsS "$base/api/v1/cube/data.json"
curl -fsS "$base/api/v1/cube/paper.txt"
curl -fsS "$base/api/v1/verify/witness?edition=n6&size=6&witness=24,40,48,3,5,6"
curl -fsS "$base/api/v1/verify/count?edition=cube&size=4&maximum=24&count=8"
```

After deployment use https://pequalsnp.org as the base. Follow the index to
discover published editions. Missing paths return 404. Query strings do not
select static data. The guide is at `/api/v1/` and the contract at
`/api/v1/openapi.json`. There is no unversioned entry point: `/api/` returns
404. The published editions are `cube` and `n6`. The contract also names `n7`
and `n8`, whose static resources return 404 until they are published. There
are no unversioned API paths. The metadata lists sizes, page counts, retrieval time, raw paper
and data byte lengths and SHA-256 digests. The paper.txt download preserves exact HTML source as plain text because Netlify previews inject markup into HTML responses. Page numbers start at zero and end
before `pages`. Each page holds at most 512 graphs in deterministic order.

* **n6 and later n editions** cover Erdős 85 and 552. Size means order.
  Graphs include every labelled simple C4-free graph, in vertex insertion order.
  Vertex labels start at zero. Bit j (least significant bit first) in row i
  means edge ij. Histogram bucket d counts graphs of minimum degree d.
  The witness attains the largest such d, f minus one. Coverage includes
  pruned assignments. The forced star limit is n minus d minus one at this optimum.
* **cube** covers Erdős 86. Size means dimension d. The vertices are integers
  from zero through 2^d minus one. Graphs are all maximum C4-free subgraphs of
  the labelled cube in increasing deletion mask order. Bit i removes edge i
  in the row's zero-based edge_order. The entire solution list is also in
  deleted_masks. The checked field counts candidate masks in the independent audit.

## Verification on request

There are two kinds of verification and they are labelled differently.

* `GET /api/v1/{edition}/verification.json` is a **stored** audit record. The
  exporter wrote it after two offline enumerations agreed. Serving it runs no
  computation.
* `GET` or `POST /api/v1/verify/witness` and `/api/v1/verify/count`
  **recompute during the request**. The function holds no counts, witnesses
  or verdicts and reads no published data. Its result has `computed: true`,
  the fresh numbers under `recomputed`, the verdict under `verified` and the
  SHA-256 of the checker that ran. Responses are sent with
  `Cache-Control: no-store`.

For n6, n7 and n8 a witness is the adjacency rows of a graph of the given
order. The checker tests that it is a simple graph with no four-cycle, then
enumerates every labelled C4-free graph of that order. `verified` is true when
the witness is valid and its minimum degree equals the largest one found.
A count claim is the histogram by minimum degree and is compared with the
fresh enumeration. For cube a witness is one deletion mask. The checker tests
that the remaining graph has no four-cycle, then tries every deletion set in
increasing size. `verified` is true when the witness keeps the largest number
of edges. A count claim gives `maximum` and `count`.

Bounds: orders 4 to the edition ceiling (6, 7 or 8), cube dimensions 2 to 4,
query strings up to 512 bytes and JSON bodies up to 1024 bytes. Anything else
gets a 4xx response with an `error.code` and no verdict. The largest requests
enumerate 4,599,908 graphs (order 8) or test 15,033,173 deletion sets
(dimension 4). Each took between 0.5 and 2.5 seconds in Node 24 on a busy
four-core machine. A valid witness that is not optimal, a wrong count and a
graph with a four-cycle all return 200 with `verified: false`.

The checker is the dependency-free crate [engine/checker](../engine/checker/src/lib.rs),
compiled to WebAssembly by `engine/checker/build.sh` with a pinned toolchain.
CI rebuilds it and fails unless the bytes equal the committed module. The
engine's test suite cross-checks it: every graph the engine emits for orders
4 to 8 passes the checker with the same minimum degree, both sides count the
same histograms, and the published cube rows match the exhaustive search.
The verification editions n7 and n8 work now because nothing is looked up.
Their static pages appear only after those editions are published.

## TypeScript

[interfaces/typescript](typescript/README.md) is a typed client for the whole
API: editions, metadata, paginated graphs, stored records, recomputed checks
and checksum-checked downloads, with typed errors. It is not published to npm.

## Python, notebooks and Sage

The client needs only Python 3.10+ and the checkout. Use the repository root as
the notebook working directory. Supply a trusted origin to read a preview or
the deployed site. The default is offline. Reads stop at 64 KiB with an
eight-second socket timeout and redirects disabled.

```python
from interfaces.census import Client

c = Client()
print(c.editions())
print(c.metadata("n6")["sizes"][-1]["count"])  # 7984
rows = c.graphs("n6", 6, 1)["graphs"][0]
edges = [(i, j) for i, r in enumerate(rows) for j in range(i) if r & (1 << j)]
print(c.verify("n6")["methods"])
paper = c.download("cube", "paper")  # checksum-checked bytes
# In a Sage Python kernel
from sage.all import Graph

g = Graph([list(range(len(rows))), edges], format="vertices_and_edges")
```

`verify(edition, candidate)` optionally compares your complete parsed rows array.
It checks exact canonical counts and witnesses against the stored audit
record and the original JSON. That record is a build-time result.
Checksums detect inconsistent bytes. For evidence independent of the host,
regenerate from a trusted checkout.

`check_witness` and `check_count` ask the origin to recompute during the
request, so they need one. `version()` reads the version resource.

```python
online = Client("https://pequalsnp.org")  # or a local `node interfaces/serve.mjs`
print(online.check_witness("n6", 6, [24, 40, 48, 3, 5, 6])["verified"])  # True
print(online.check_count("cube", 4, maximum=24, count=8)["recomputed"])
```

## Rust and Lean

Add `engine = { path = "/absolute/path/to/p-equals-np/engine" }` to Cargo
dependencies. Use release mode. Validate inputs before calling enumeration
(order 4 through 8) or rows (edition ceiling 6 through 8). Invalid sizes and
internal audit disagreement panic. `verify` returns false for unsupported IDs.

```rust
fn main() {
    let mut total = 0;
    let census = engine::search::enumerate(6, |rows| {
        assert_eq!(rows.len(), 6);
        total += 1;
    });
    assert_eq!(total, 7984);
    assert_eq!(census.counts[2], 520);
    assert!(engine::verify("cube", &engine::cube::rows()));
}
```

The callback streams borrowed adjacency rows. Discard its results if enumeration
fails. Verification recomputes vertex insertion and edge decisions, or cube
face covers and an independent common-neighbour test. For Lean 4 use
`python3 -B interfaces/census.py verify n6 | lean --run interfaces/Read.lean`.
The example parses JSON as data and extracts the rows. It supplies no proof.

## CLI, TUI and MCP

```sh
python3 -B interfaces/census.py editions
python3 -B interfaces/census.py metadata cube
python3 -B interfaces/census.py graphs cube 4 0
python3 -B interfaces/census.py paper n6
python3 -B interfaces/census.py data cube
python3 -B interfaces/census.py version
python3 -B interfaces/census.py --online check-witness n6 6 24,40,48,3,5,6
python3 -B interfaces/census.py --online check-count cube 4 --maximum 24 --count 8
python3 -B interfaces/census.py tui
```

Use `--online` before the command after deployment, or `--origin URL` for a
trusted preview. The two check commands always need one of them. Errors exit nonzero in
batch mode. In the terminal browser enter `n6`, then `n6 6 15`, Enter for
more, b to return and q to quit.

Install `python -m pip install -r interfaces/requirements.txt` in a Python
3.13 virtual environment for MCP and tests. Configure a local stdio client
with that environment's absolute Python executable and arguments
`["-B", "/absolute/path/to/interfaces/server.py"]`. Tools are `editions()`,
`version()`, `metadata(edition)`, `graphs(edition,size,page=0)`,
`verify(edition)` and `download(edition,asset)` for paper or data. Treat HTML
as inert text. These read only local snapshots. `check_witness(edition,size,witness)`
and `check_count(edition,size,histogram|maximum,count)` are the only tools that
use the network: they ask https://pequalsnp.org, or the operator's
`CENSUS_ORIGIN` environment variable, to recompute during the request. The
server accepts no URLs, shell commands or filesystem paths from the model.
There is no hosted MCP service.

## Regeneration and deployment

Keep the [weekly process](../engine/README.md) unchanged. After it adds a
reviewed n7 or n8, generate into a new directory, inspect the diff and include
the updated v1 tree in the same PR. Check storage and hosting file limits
before publishing larger editions. New families need reviewed engine adapters,
contract and client updates. CI rejects stale exports.

```sh
cargo run --manifest-path engine/Cargo.toml --release --locked --example export -- /absolute/new/v1
diff -r public/api/v1 /absolute/new/v1
engine/checker/build.sh /absolute/new/checker.wasm.mjs
cmp netlify/functions/verify/checker.wasm.mjs /absolute/new/checker.wasm.mjs
python -B interfaces/test_api.py -v
```

The contract, the guide and its two assets (`openapi.json`, `index.html`,
`api.css` and `try.js`) are edited by hand in `public/api/v1`. The exporter
copies them unchanged into the new tree, and writes `version.json` and the
versioned copies of the data downloads. To release a change, edit `info.version` in
`public/api/v1/openapi.json`, then set the same number in `netlify.toml`,
`netlify/functions/verify/index.mjs`, `engine/checker/Cargo.toml`,
`interfaces/typescript` and the changelog. The tests fail when they differ.

CI runs offline replay, the checker rebuild, OpenAPI validation, HTTP, CLI, TUI
and MCP integration, the TypeScript client and a scan for a misspelled site
domain. The Netlify routing rules (the `/api/v1/version` rewrite and the
header rules) are only read as configuration in CI. On a Netlify deploy
preview repeat the curl checks with its origin, check `X-API-Version` and the
verification operations, and run `Client(origin).download("n6", "paper")` to
detect HTML transformations.
