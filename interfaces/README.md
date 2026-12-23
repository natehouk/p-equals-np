# Finite graph census

The published papers and their original JSON remain under `public/census`.
Netlify publishes `public` unchanged. The new [OpenAPI document](../public/api/openapi.json)
and GET resources are static files. No credentials, build hook, server process or
client-side script are required. Run examples from the checkout root.

## Preview and REST

Run `python3 -m http.server 8000 --bind 127.0.0.1 --directory public`.
Visit [the guide](http://127.0.0.1:8000/api/) or use another shell.

```sh
base=http://127.0.0.1:8000
curl -fsS "$base/api/v1/index.json"
curl -fsS "$base/api/v1/n6/metadata.json"
curl -fsS "$base/api/v1/n6/6/15.json"
curl -fsS "$base/api/v1/cube/verification.json"
curl -fsS "$base/census/cube/data.json"
curl -fsS "$base/api/v1/cube/paper.txt"
```

After deployment use https://pequalsnp.org as the base. Follow the index to
discover published editions. Missing paths return 404. Query strings do not
select data. The metadata lists sizes, page counts, retrieval time, raw paper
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
It checks exact canonical counts and witnesses against the independent audit
record and the original JSON. The hosted report is a build-time result.
Checksums detect inconsistent bytes. For evidence independent of the host,
regenerate from a trusted checkout.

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
python3 -B interfaces/census.py tui
```

Use `--online` before the command after deployment. Errors exit nonzero in
batch mode. In the terminal browser enter `n6`, then `n6 6 15`, Enter for
more, b to return and q to quit.

Install `python -m pip install -r interfaces/requirements.txt` in a Python
3.13 virtual environment for MCP and tests. Configure a local stdio client
with that environment's absolute Python executable and arguments
`["-B", "/absolute/path/to/interfaces/server.py"]`. Tools are `editions()`,
`metadata(edition)`, `graphs(edition,size,page=0)`, `verify(edition)` and
`download(edition,asset)` for paper or data. Treat HTML as inert text.
The server reads only local snapshots and accepts no URLs, shell commands
or filesystem paths. There is no hosted MCP service.

## Regeneration and deployment

Keep the [weekly process](../engine/README.md) unchanged. After it adds a
reviewed n7 or n8, generate into a new directory, inspect the diff and include
the updated v1 tree in the same PR. Check storage and hosting file limits
before publishing larger editions. New families need reviewed engine adapters,
contract and client updates. CI rejects stale exports.

```sh
cargo run --manifest-path engine/Cargo.toml --release --locked --example export -- /absolute/new/v1
diff -r public/api/v1 /absolute/new/v1
python -B interfaces/test_api.py -v
```

CI runs offline replay, OpenAPI validation, HTTP, CLI, TUI and MCP integration.
On a Netlify deploy preview repeat the curl checks with its origin and run
`Client(origin).download("n6", "paper")` to detect HTML transformations.
