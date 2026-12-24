# TypeScript client for the graph census API

A typed, dependency-free client for the public API at
[pequalsnp.org/api/v1](https://pequalsnp.org/api/v1/). It covers every operation in
the [OpenAPI contract](../../public/api/v1/openapi.json): editions, metadata,
paginated graphs, stored audit records, request-time verification and
checksum-checked downloads.

It runs in Node 20 or later and in browsers. It needs global `fetch`,
`AbortController` and Web Crypto, and nothing else.

## Status

This package is **not published to npm** and `package.json` marks it private.
Use it from a checkout:

```sh
cd interfaces/typescript
npm ci
npm run build        # writes dist/index.js and dist/index.d.ts
```

Then import `dist/index.js`, or add the directory as a `file:` dependency.

## Use

```ts
import { CensusClient, ChecksumError, HttpError } from "@pequalsnp/census";

const census = new CensusClient(); // https://pequalsnp.org, major version 1

const { editions } = await census.editions();
const n6 = await census.metadata("n6");
console.log(n6.sizes.at(-1)?.count); // 7984

// Pagination: one page, every page, or every graph.
const first = await census.graphs("n6", 6, 0); // up to 512 graphs
for await (const page of census.pages("n6", 6)) console.log(page.page, page.graphs.length);
for await (const rows of census.allGraphs("n6", 6)) {
  // rows[i] bit j is edge ij
}

// Stored audit record. Nothing is computed when you read it.
const record = await census.storedVerification("cube");

// Recomputed by the server during this request.
const witness = await census.verifyWitness("n6", 6, [24, 40, 48, 3, 5, 6]);
console.log(witness.verified, witness.minimum_degree, witness.recomputed.graphs);
const count = await census.verifyCount("cube", 4, { maximum: 24, count: 8 });
console.log(count.verified, count.recomputed.checked);

// Downloads are checked against the length and SHA-256 in the metadata.
const paper = await census.download("cube", "paper"); // Uint8Array, exact HTML source
const data = await census.download("cube", "data");
```

Types follow the edition: `metadata("cube")` has cube rows with
`deleted_masks`, `graphs("n6", …)` yields `number[]` adjacency rows and
`graphs("cube", …)` yields `number` masks.

### Options

| Option | Default | Meaning |
| --- | --- | --- |
| `origin` | `https://pequalsnp.org` | Trusted origin. Use a deploy preview or `node interfaces/serve.mjs` for testing. |
| `fetch` | global `fetch` | Replace for tests or proxies. |
| `timeoutMs` | `30000` | Per-request limit. |
| `maxBytes` | `262144` | Largest accepted response body. |

### Errors

Every error extends `CensusError`.

| Class | When |
| --- | --- |
| `ArgumentError` | An argument is out of range. No request is sent. |
| `HttpError` | Status other than 200. Has `status`, `url` and, for verification refusals, the API `code` and message. |
| `ResponseError` | The body is not what the contract describes, or it exceeds `maxBytes`. |
| `VersionError` | `X-API-Version` names a major version other than 1. Has `served`. |
| `ChecksumError` | A download does not match the metadata. Has `expected` and `actual`. |
| `TimeoutError` | No answer within `timeoutMs`. |

## Versioning

The client is pinned to major version 1: every path starts with `/api/v1/`
and a response from another major is refused with `VersionError`.
`lastApiVersion` holds the `X-API-Version` of the most recent response. The
package version equals the API version it was written against. See the
[versioning policy](../VERSIONING.md) and [changelog](../CHANGELOG.md).

## What this API does not have

The API is public and read-only. So this client has:

* **No authentication.** There are no keys, tokens or accounts, and the
  OpenAPI document declares no security scheme. Requests are sent without
  credentials.
* **No idempotency keys.** Every operation is a GET that changes nothing, so
  repeating one is always safe. The client does not retry on its own.
* **No webhooks.** Nothing on the server changes between published editions,
  and there is nothing to subscribe to. Read the edition index to see what
  is published.

## What a check does and does not show

`verifyWitness` and `verifyCount` report what the server computed for that
request. They do not prove anything independently of the server. For that,
run the Rust engine from a trusted checkout as the
[client guide](../README.md) describes. Checksums detect bytes that disagree
with the metadata from the same origin, not a substituted origin.

## Develop

```sh
npm ci
npm run typecheck
npm test             # starts node ../serve.mjs and reads the checked-in data
npm run build
```

Tests need Node 24 because they run TypeScript directly. They use only
127.0.0.1.
