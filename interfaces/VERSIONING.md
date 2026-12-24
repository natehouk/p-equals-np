# Versioning policy for the graph census API

The API is public and read-only. This policy covers the HTTP resources in
[the OpenAPI document](../public/api/v1/openapi.json), the clients in this
directory and the checker that the verification function runs.

## Where the version is

* **Path.** The major version is in the path: `/api/v1/...`. Every operation
  in the contract lives under that prefix.
* **Header.** Every API response carries `X-API-Version` with the full
  version, for example `1.1.0`.
* **Resource.** `GET /api/v1/version` (also `/api/v1/version.json`) returns
  the version, the major, links to this policy and the changelog, and whether
  the major is deprecated.
* **Contract.** `info.version` in the OpenAPI document is the same string.

The version follows semantic versioning. The Rust checker crate and the
TypeScript package carry the same number.

## What may change inside a major version

Additive changes stay in the major and raise the minor version:

* new resources, operations or query parameters that are optional
* new fields in JSON objects
* new editions, sizes and pages
* new values where the contract already says a list may grow

Clients must ignore fields they do not know. Published data is corrected
only by a new edition or a documented fix that raises the patch version.
Checksums in `metadata.json` always match the bytes served.

## What needs a new major version

Removing or renaming a path, field or parameter, changing a type or meaning,
tightening validation so that a formerly accepted request is refused, or
changing the graph encoding. Such a change is published under `/api/v2`.
`/api/v1` is not changed in place.

One exception is on record. On 2026-12-24 the two aliases that predate v1,
`/api/openapi.json` and `/census/{edition}/data.json`, were removed as an
owner-approved 1.1.x correction, and the version stayed 1.1.0. See the
[changelog](CHANGELOG.md). The rule above is unchanged.

## Deprecation

When a successor exists, the old major keeps answering for a deprecation
period of at least six months. During that period every response from the
old major carries:

* `Deprecation`: the date the deprecation took effect
  ([RFC 9745](https://www.rfc-editor.org/rfc/rfc9745))
* `Sunset`: the date after which the old major may stop answering
  ([RFC 8594](https://www.rfc-editor.org/rfc/rfc8594))
* `Link`: the successor with `rel="successor-version"` and this policy with
  `rel="deprecation"`

`/api/v1/version` reports the same dates in `deprecated` and `sunset`.
No major is deprecated today, so none of these headers is sent.

## Clients and unversioned paths

There are no unversioned predecessors: every API path is under `/api/v1`.

Clients in this repository use the versioned paths and pin major version 1.
They refuse a response whose `X-API-Version` names another major.
