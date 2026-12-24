// Runs against `node interfaces/serve.mjs`: the checked-in static tree plus the
// same verification function that is hosted. No network beyond 127.0.0.1.
import assert from "node:assert/strict";
import { spawn, type ChildProcess } from "node:child_process";
import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";
import {
  API_MAJOR,
  API_VERSION,
  ArgumentError,
  CensusClient,
  CensusError,
  ChecksumError,
  DEFAULT_ORIGIN,
  HttpError,
  ResponseError,
  TimeoutError,
  VersionError,
} from "../src/index.ts";

const repo = new URL("../../../", import.meta.url);
let server: ChildProcess;
let client: CensusClient;

before(async () => {
  server = spawn(process.execPath, [fileURLToPath(new URL("interfaces/serve.mjs", repo)), "0"], { stdio: ["ignore", "pipe", "inherit"] });
  const origin = await new Promise<string>((resolve, reject) => {
    server.stdout!.once("data", (line: Buffer) => resolve(line.toString().trim()));
    server.once("exit", () => reject(new Error("preview server exited")));
  });
  client = new CensusClient({ origin });
});

after(() => {
  server.kill();
});

/** A client whose fetch answers from a table instead of the network. */
function fake(answer: (url: string) => Response | Promise<Response>, options = {}) {
  return new CensusClient({ fetch: async (input) => answer(String(input)), ...options });
}

test("pins major version 1 and the canonical origin", async () => {
  assert.equal(API_MAJOR, 1);
  assert.equal(DEFAULT_ORIGIN, "https://pequalsnp.org");
  assert.equal(new CensusClient().origin, "https://pequalsnp.org");
  const spec = JSON.parse(await readFile(new URL("public/api/openapi.json", repo), "utf8"));
  assert.equal(spec.info.version, API_VERSION);
  const version = await client.version();
  assert.equal(version.version, API_VERSION);
  assert.equal(version.major, 1);
  assert.equal(version.deprecated, false);
  assert.equal(client.lastApiVersion, API_VERSION);
  const seen: string[] = [];
  await fake((url) => {
    seen.push(url);
    return Response.json({ editions: [], page_size: 512 });
  }).editions();
  assert.deepEqual(seen, ["https://pequalsnp.org/api/v1/index.json"]);
});

test("editions, metadata and paginated graphs", async () => {
  const index = await client.editions();
  assert.deepEqual(index.editions.map((e) => e.edition), ["cube", "n6"]);
  for (const { edition } of index.editions) {
    const metadata = await client.metadata(edition);
    assert.equal(metadata.edition, edition);
    for (const entry of metadata.sizes) {
      let pages = 0;
      let count = 0;
      for await (const page of client.pages(edition, entry.size)) {
        assert.equal(page.page, pages++);
        count += page.graphs.length;
      }
      assert.equal(pages, entry.pages);
      assert.equal(count, entry.count);
    }
  }
  const cube = await client.metadata("cube");
  const masks: number[] = [];
  for await (const mask of client.allGraphs("cube", 4)) masks.push(mask);
  assert.deepEqual(masks, cube.sizes.at(-1)!.row.deleted_masks);
  const n6 = await client.metadata("n6");
  const six = n6.sizes.at(-1)!;
  assert.equal(six.count, 7984);
  const last = await client.graphs("n6", 6, six.pages - 1);
  assert.equal(last.graphs.length, 7984 - 512 * (six.pages - 1));
  assert.equal(last.graphs[0]!.length, 6);
  const record = await client.storedVerification("n6");
  assert.deepEqual(record.rows, n6.sizes.map((s) => s.row));
});

test("downloads are checked against the metadata digest", async () => {
  for (const edition of ["cube", "n6"] as const) {
    const metadata = await client.metadata(edition);
    for (const asset of ["paper", "data"] as const) {
      const bytes = await client.download(edition, asset);
      assert.equal(bytes.length, metadata[asset].bytes);
      assert.equal(createHash("sha256").update(bytes).digest("hex"), metadata[asset].sha256);
    }
    const local = await readFile(new URL(`public/census/${edition}/data.json`, repo));
    assert.deepEqual(Buffer.from(await client.download(edition, "data")), local);
  }
  const tampered = new CensusClient({
    origin: client.origin,
    fetch: async (input, init) => (String(input).endsWith("/data.json") ? new Response("{}") : fetch(input, init)),
  });
  await assert.rejects(tampered.download("n6", "data"), (error: unknown) => {
    assert.ok(error instanceof ChecksumError);
    assert.equal(error.actual.bytes, 2);
    assert.match(error.expected.sha256, /^[a-f0-9]{64}$/);
    return true;
  });
});

test("witnesses and counts are recomputed by the server", async () => {
  const n6 = await client.metadata("n6");
  for (const { size, row, count } of n6.sizes) {
    const witness = await client.verifyWitness("n6", size, row.witness);
    assert.equal(witness.verified, true);
    assert.equal(witness.computed, true);
    assert.equal(witness.minimum_degree, row.f - 1);
    assert.equal(witness.recomputed.graphs, count);
    const counted = await client.verifyCount("n6", size, { histogram: row.histogram });
    assert.equal(counted.verified, true);
    assert.deepEqual(counted.recomputed.histogram, row.histogram);
    const off = await client.verifyCount("n6", size, { histogram: row.histogram.map((c, d) => c + (d === 1 ? 1 : 0)) });
    assert.equal(off.verified, false);
  }
  const cube = await client.metadata("cube");
  for (const { size, row } of cube.sizes) {
    for (const mask of row.deleted_masks) {
      assert.equal((await client.verifyWitness("cube", size, mask)).verified, true);
    }
    const counted = await client.verifyCount("cube", size, { maximum: row.maximum, count: row.count });
    assert.equal(counted.verified, true);
    assert.equal(counted.recomputed.host_edges, row.host_edges);
  }
  const square = await client.verifyWitness("n6", 4, [10, 5, 10, 5]);
  assert.deepEqual([square.verified, square.valid, square.fault], [false, false, "four_cycle"]);
  const empty = await client.verifyWitness("n6", 6, [0, 0, 0, 0, 0, 0]);
  assert.deepEqual([empty.verified, empty.valid, empty.minimum_degree], [false, true, 0]);
  const uncut = await client.verifyWitness("cube", 3, 0);
  assert.deepEqual([uncut.verified, uncut.valid], [false, false]);
});

test("bad arguments fail before any request", async () => {
  const silent = fake(() => assert.fail("no request expected"));
  const calls: Promise<unknown>[] = [
    silent.metadata("n9" as "n6"),
    silent.graphs("n6", 6, -1),
    silent.graphs("n6", 6.5),
    silent.graphs("../x" as "n6", 6),
    silent.verifyWitness("n6", 7, [0, 0, 0, 0, 0, 0, 0]),
    silent.verifyWitness("n6", 6, [0, 0, 0]),
    silent.verifyWitness("n6", 4, [0, 0, 0, 256]),
    silent.verifyWitness("cube", 5, 0),
    silent.verifyWitness("cube", 4, 2 ** 32),
    silent.verifyCount("n6", 4, { histogram: [1, 2, 3] }),
    silent.verifyCount("cube", 3, { maximum: 9 } as { maximum: number; count: number }),
    silent.download("n6", "other" as "data"),
  ];
  for (const call of calls) await assert.rejects(call, ArgumentError);
  assert.throws(() => new CensusClient({ origin: "ftp://pequalsnp.org" }), ArgumentError);
  assert.throws(() => new CensusClient({ origin: "not a url" }), ArgumentError);
  await assert.rejects(async () => {
    for await (const _ of client.pages("n6", 7)) assert.fail("unpublished size");
  }, ArgumentError);
});

test("typed errors for server and transport failures", async () => {
  await assert.rejects(client.graphs("n6", 6, 999), (error: unknown) => {
    assert.ok(error instanceof HttpError && error instanceof CensusError);
    assert.equal(error.status, 404);
    return true;
  });
  await assert.rejects(client.metadata("n8"), HttpError);
  // The server refuses what the client let through: an API error body becomes an HttpError with its code.
  const refused = fake(() => Response.json({ api_version: "1.1.0", error: { code: "invalid_size", message: "size must be an integer from 4 to 6 for n6." } }, { status: 400 }));
  await assert.rejects(refused.verifyWitness("n6", 6, [0, 0, 0, 0, 0, 0]), (error: unknown) => {
    assert.ok(error instanceof HttpError);
    assert.deepEqual([error.status, error.code], [400, "invalid_size"]);
    assert.match(error.message, /4 to 6/);
    return true;
  });
  const next = fake(() => Response.json({}, { headers: { "x-api-version": "2.0.0" } }));
  await assert.rejects(next.editions(), (error: unknown) => error instanceof VersionError && error.served === "2.0.0");
  await assert.rejects(fake(() => new Response("<html>")).editions(), ResponseError);
  await assert.rejects(fake(() => Response.json([1])).editions(), ResponseError);
  await assert.rejects(fake(() => Response.json({ edition: "cube", sizes: [] })).metadata("n6"), ResponseError);
  await assert.rejects(fake(() => Response.json({ edition: "n6", size: 6, page: 1, graphs: [[0]] })).graphs("n6", 6, 0), ResponseError);
  await assert.rejects(fake(() => Response.json({ computed: true, kind: "count", verified: true })).verifyWitness("cube", 2, 1), ResponseError);
  const partial = { computed: true, kind: "witness", edition: "cube", size: 2, verified: true, recomputed: null };
  await assert.rejects(fake(() => Response.json(partial)).verifyWitness("cube", 2, 1), ResponseError);
  await assert.rejects(fake(() => Response.json({ ...partial, recomputed: { host_edges: 4, maximum: 3, count: 4, checked: 5 } })).verifyWitness("cube", 2, 1), ResponseError);
  await assert.rejects(fake(() => new Response("x".repeat(100)), { maxBytes: 10 }).editions(), ResponseError);
  const slow = new CensusClient({
    timeoutMs: 20,
    fetch: (_input, init) => new Promise((_resolve, reject) => init!.signal!.addEventListener("abort", () => reject(new Error("aborted")))),
  });
  await assert.rejects(slow.editions(), TimeoutError);
  await assert.rejects(fake(() => Promise.reject(new TypeError("offline"))).editions(), (error: unknown) => {
    assert.ok(error instanceof CensusError && !(error instanceof HttpError));
    assert.match(error.message, /offline/);
    return true;
  });
});
