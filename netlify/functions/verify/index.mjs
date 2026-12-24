// Request-time verification for the graph census API.
//
// Every answer is recomputed by the WebAssembly checker during the request
// that asked for it. This file holds no counts, witnesses or verdicts, reads
// no published data and caches nothing between requests. The checker is built
// from engine/checker/src/lib.rs. CI rebuilds it and compares the bytes.
import { createHash } from "node:crypto";
import { base64, sha256 } from "./checker.wasm.mjs";

export const API_VERSION = "1.1.0";
export const MAX_QUERY_BYTES = 512;
export const MAX_BODY_BYTES = 1024;
const MAX_SAFE = BigInt(Number.MAX_SAFE_INTEGER);

const bytes = Buffer.from(base64, "base64");
if (createHash("sha256").update(bytes).digest("hex") !== sha256) {
  throw new Error("checker bytes do not match their recorded digest");
}
const wasm = new WebAssembly.Instance(new WebAssembly.Module(bytes), {}).exports;

// Order ceilings per edition. Sizes are part of the contract, not stored results.
const ORDERS = { n6: 6, n7: 7, n8: 8 };
const FAULTS = [, "size", "range", "loop", "asymmetric", "four_cycle"];
const FAULT_TEXT = {
  range: "A row or mask sets a bit beyond the graph.",
  loop: "A vertex is adjacent to itself.",
  asymmetric: "Row i lists j but row j does not list i.",
  four_cycle: "Two vertices share two neighbours, which closes a four-cycle.",
};

class Refusal extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}
const bad = (code, message) => new Refusal(400, code, message);

const HEADERS = {
  "content-type": "application/json; charset=utf-8",
  "cache-control": "no-store",
  "x-api-version": API_VERSION,
  "x-content-type-options": "nosniff",
  "access-control-allow-origin": "*",
  "access-control-expose-headers": "X-API-Version, Deprecation, Sunset, Link, Server-Timing",
};

function reply(status, body, extra = {}) {
  return new Response(JSON.stringify(body) + "\n", { status, headers: { ...HEADERS, ...extra } });
}

function integer(value, name, max) {
  if (typeof value === "string" && /^(0|[1-9][0-9]{0,15})$/.test(value)) value = Number(value);
  if (!Number.isSafeInteger(value) || value < 0 || value > max) {
    throw bad("invalid_" + name.replace(/\W.*/, ""), `${name} must be an integer from 0 to ${max}.`);
  }
  return value;
}

function list(value, name, length, max) {
  if (typeof value === "string") value = value.split(",");
  if (!Array.isArray(value) || value.length !== length) {
    throw bad("invalid_" + name, `${name} must list exactly ${length} integers.`);
  }
  return value.map((entry, i) => integer(entry, `${name}[${i}]`, max));
}

// Read the checker's output slots as exact JavaScript integers.
function out(count) {
  return Array.from({ length: count }, (_, i) => {
    const value = wasm.out(i);
    if (value > MAX_SAFE) throw new Error("count exceeds exact integer range");
    return Number(value);
  });
}

function ordersCensus(size) {
  if (wasm.rows_census(size) !== 0) throw new Error("checker refused a validated order");
  const histogram = out(size);
  return {
    histogram,
    graphs: histogram.reduce((a, b) => a + b, 0),
    largest_minimum_degree: histogram.findLastIndex((count) => count > 0),
  };
}

function cubeCensus(size) {
  if (wasm.cube_mask_census(size) !== 0) throw new Error("checker refused a validated dimension");
  const [host_edges, deleted, count, checked] = out(4);
  return { host_edges, maximum: host_edges - deleted, count, checked };
}

function fault(code) {
  const name = FAULTS[-code];
  if (!name || name === "size") throw new Error("checker refused a validated size");
  return { fault: name, reason: FAULT_TEXT[name] };
}

export function verify(kind, input) {
  const allowed = new Set(["edition", "size", ...(kind === "witness" ? ["witness"] : ["histogram", "count", "maximum"])]);
  for (const key of Object.keys(input)) {
    if (!allowed.has(key)) throw bad("unknown_parameter", `Unknown parameter ${JSON.stringify(key).slice(0, 40)}.`);
  }
  const { edition } = input;
  const cube = edition === "cube";
  if (typeof edition !== "string" || (!cube && !Object.hasOwn(ORDERS, edition))) {
    throw bad("invalid_edition", "edition must be one of cube, n6, n7, n8.");
  }
  const [low, high] = cube ? [2, 4] : [4, ORDERS[edition]];
  const size = typeof input.size === "string" && /^[0-9]{1,3}$/.test(input.size) ? Number(input.size) : input.size;
  if (!Number.isSafeInteger(size) || size < low || size > high) {
    throw bad("invalid_size", `size must be an integer from ${low} to ${high} for ${edition}.`);
  }
  const base = { api_version: API_VERSION, kind, edition, size, computed: true, checker: { version: API_VERSION, sha256 } };

  if (kind === "witness" && cube) {
    const witness = integer(input.witness, "witness", 2 ** 32 - 1);
    const kept = wasm.cube_mask_check(size, witness);
    const recomputed = cubeCensus(size);
    const result = kept < 0 ? { valid: false, ...fault(kept) } : { valid: true, kept_edges: kept };
    return { ...base, claim: { witness }, ...result, recomputed, verified: kept === recomputed.maximum };
  }
  if (kind === "witness") {
    const witness = list(input.witness, "witness", size, 255);
    const packed = witness.reduce((acc, row, i) => acc | (BigInt(row) << BigInt(8 * i)), 0n);
    const degree = wasm.rows_check(size, packed);
    const recomputed = ordersCensus(size);
    const result = degree < 0 ? { valid: false, ...fault(degree) } : { valid: true, minimum_degree: degree };
    return { ...base, claim: { witness }, ...result, recomputed, verified: degree === recomputed.largest_minimum_degree };
  }
  if (cube) {
    if (input.histogram !== undefined) throw bad("unknown_parameter", "cube counts take count and maximum, not histogram.");
    const claim = { maximum: integer(input.maximum, "maximum", 32), count: integer(input.count, "count", 2 ** 32) };
    const recomputed = cubeCensus(size);
    return { ...base, claim, recomputed, verified: claim.maximum === recomputed.maximum && claim.count === recomputed.count };
  }
  if (input.count !== undefined || input.maximum !== undefined) {
    throw bad("unknown_parameter", `${edition} counts take histogram, not count or maximum.`);
  }
  const claim = { histogram: list(input.histogram, "histogram", size, Number.MAX_SAFE_INTEGER) };
  const recomputed = ordersCensus(size);
  return { ...base, claim, recomputed, verified: claim.histogram.every((count, d) => count === recomputed.histogram[d]) };
}

async function parameters(request, url) {
  if (url.search.length > MAX_QUERY_BYTES) throw new Refusal(414, "query_too_long", `The query string is limited to ${MAX_QUERY_BYTES} bytes.`);
  if (request.method === "GET") {
    // No prototype, so a parameter named __proto__ stays an own key and is refused as unknown.
    const input = Object.create(null);
    for (const [key, value] of url.searchParams) {
      if (Object.hasOwn(input, key)) throw bad("duplicate_parameter", `Parameter ${JSON.stringify(key).slice(0, 40)} is repeated.`);
      input[key] = value;
    }
    return input;
  }
  if (!/^application\/json\s*(;|$)/i.test(request.headers.get("content-type") ?? "")) {
    throw new Refusal(415, "unsupported_media_type", "POST bodies must be application/json.");
  }
  const declared = Number(request.headers.get("content-length") ?? 0);
  if (declared > MAX_BODY_BYTES) throw new Refusal(413, "body_too_large", `The body is limited to ${MAX_BODY_BYTES} bytes.`);
  const body = new Uint8Array(await request.arrayBuffer());
  if (body.length > MAX_BODY_BYTES) throw new Refusal(413, "body_too_large", `The body is limited to ${MAX_BODY_BYTES} bytes.`);
  let input;
  try {
    input = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(body));
  } catch {
    throw bad("invalid_json", "The body is not valid JSON.");
  }
  if (input === null || typeof input !== "object" || Array.isArray(input)) throw bad("invalid_json", "The body must be a JSON object.");
  return input;
}

export default async function handler(request) {
  try {
    const url = new URL(request.url);
    const kind = { "/api/v1/verify/witness": "witness", "/api/v1/verify/count": "count" }[url.pathname];
    if (!kind) throw new Refusal(404, "not_found", "Use /api/v1/verify/witness or /api/v1/verify/count.");
    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: { ...HEADERS, allow: "GET, POST, OPTIONS", "access-control-allow-methods": "GET, POST, OPTIONS", "access-control-allow-headers": "content-type", "access-control-max-age": "86400" },
      });
    }
    if (request.method !== "GET" && request.method !== "POST") {
      return reply(405, { api_version: API_VERSION, error: { code: "method_not_allowed", message: "Use GET or POST." } }, { allow: "GET, POST, OPTIONS" });
    }
    const input = await parameters(request, url);
    const started = performance.now();
    const result = verify(kind, input);
    return reply(200, result, { "server-timing": `compute;dur=${(performance.now() - started).toFixed(1)}` });
  } catch (error) {
    if (error instanceof Refusal) {
      return reply(error.status, { api_version: API_VERSION, error: { code: error.code, message: error.message } });
    }
    // Never report a verdict when the computation did not finish.
    return reply(500, { api_version: API_VERSION, error: { code: "internal_error", message: "The verification did not complete." } });
  }
}

export const config = { path: "/api/v1/verify/*" };
