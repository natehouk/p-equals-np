# Changelog for the graph census API

Versions follow the [versioning policy](VERSIONING.md). Dates are UTC.

## 1.1.0 (2026-12-23)

Additive. No existing path, field or meaning changed.

* Added `GET` and `POST /api/v1/verify/witness` and `/api/v1/verify/count`.
  They recompute a witness or count check during the request with a
  WebAssembly build of `engine/checker`. Sizes are limited to orders 4 to 8
  and cube dimensions 2 to 4. Other requests get a 4xx response with a reason.
* Added `GET /api/v1/version` and `/api/v1/version.json`.
* Added the `X-API-Version` response header and cross-origin read access
  (`Access-Control-Allow-Origin: *`) on API responses.
* Added `/api/v1/{edition}/data.json`. `/census/{edition}/data.json` stays
  as an alias with the same bytes.
* Added `/api/v1/openapi.json`. `/api/openapi.json` stays with the same bytes.
* Added a TypeScript client. The Python client, command line and MCP server
  gained `version`, `check_witness` and `check_count` and now read the data
  download from its versioned path.

## 1.0.0 (2026-12-23)

* First release: edition index, metadata, graph pages, stored audit records,
  paper text and the OpenAPI 3.1 contract for the `cube` and `n6` editions.
