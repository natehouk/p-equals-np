/**
 * Typed read-only client for the pequalsnp.org finite graph census API.
 *
 * The client speaks major version 1 only: every request path starts with
 * `/api/v1/` and a response whose `X-API-Version` names another major is
 * refused. The API is public and read-only. It has no authentication,
 * no write operations and no webhooks, so this client has none either.
 */

/** Major version this client is pinned to. */
export const API_MAJOR = 1;
/** Version of the contract this client was written against. */
export const API_VERSION = "1.1.0";
/** The only canonical origin. */
export const DEFAULT_ORIGIN = "https://pequalsnp.org";
/** Graphs per page, fixed by the contract. */
export const PAGE_SIZE = 512;

export const EDITIONS = ["cube", "n6", "n7", "n8"] as const;
/** `cube` covers Erdős 86. `n6`, `n7`, `n8` cover Erdős 85 and 552 up to that order. */
export type Edition = (typeof EDITIONS)[number];
export type OrderEdition = Exclude<Edition, "cube">;

/** Byte length and SHA-256 digest of a download. */
export interface Asset {
  bytes: number;
  sha256: string;
}

/** Summary row for labelled C4-free graphs of order `n`. */
export interface OrderRow {
  n: number;
  /** Entry d counts graphs of minimum degree d. */
  histogram: number[];
  coverage: number;
  /** Adjacency rows of a graph attaining minimum degree `f - 1`. */
  witness: number[];
  f: number;
  first_forced_star_limit: number;
}

/** Summary row for maximum C4-free subgraphs of the cube of this dimension. */
export interface CubeRow {
  dimension: number;
  checked: number;
  count: number;
  /** Every solution. Bit i removes edge i of `edge_order`. */
  deleted_masks: number[];
  edge_order: [number, number][];
  faces: number;
  host_edges: number;
  maximum: number;
}

export type Row = OrderRow | CubeRow;
export type RowOf<E extends Edition> = E extends "cube" ? CubeRow : OrderRow;
/** Adjacency rows for order editions, one deletion mask for the cube. */
export type GraphOf<E extends Edition> = E extends "cube" ? number : number[];

export interface EditionEntry {
  edition: Edition;
  problems: number[];
}

export interface EditionIndex {
  editions: EditionEntry[];
  page_size: number;
}

export interface SizeEntry<E extends Edition = Edition> {
  size: number;
  count: number;
  pages: number;
  row: RowOf<E>;
}

export interface Metadata<E extends Edition = Edition> {
  edition: E;
  problems: number[];
  retrieved_unix: number;
  encoding: "deleted_mask" | "adjacency_rows";
  paper: Asset;
  data: Asset;
  sizes: SizeEntry<E>[];
}

export interface GraphPage<E extends Edition = Edition> {
  edition: E;
  size: number;
  page: number;
  graphs: GraphOf<E>[];
}

/** Stored audit record written when the edition was exported. Not recomputed on request. */
export interface StoredVerification<E extends Edition = Edition> {
  edition: E;
  verified: true;
  data: Asset;
  rows: RowOf<E>[];
  methods: string[];
}

export interface Version {
  api: string;
  major: number;
  version: string;
  openapi: string;
  changelog: string;
  policy: string;
  deprecated: boolean;
  sunset: string | null;
}

/** Fresh enumeration of every labelled C4-free graph of one order. */
export interface OrderCensus {
  histogram: number[];
  graphs: number;
  largest_minimum_degree: number;
}

/** Fresh exhaustive search over deletion sets of one cube. */
export interface CubeCensus {
  host_edges: number;
  maximum: number;
  count: number;
  checked: number;
}

export type CensusOf<E extends Edition> = E extends "cube" ? CubeCensus : OrderCensus;
export type Fault = "range" | "loop" | "asymmetric" | "four_cycle";

interface Recomputed<E extends Edition> {
  api_version: string;
  edition: E;
  size: number;
  /** Always true: the result was computed during the request. */
  computed: true;
  checker: { version: string; sha256: string };
  recomputed: CensusOf<E>;
  /** The verdict. */
  verified: boolean;
}

export interface WitnessResult<E extends Edition = Edition> extends Recomputed<E> {
  kind: "witness";
  claim: { witness: GraphOf<E> };
  /** The witness is a graph of the required kind with no four-cycle. */
  valid: boolean;
  fault?: Fault;
  reason?: string;
  minimum_degree?: number;
  kept_edges?: number;
}

export type CountClaim<E extends Edition> = E extends "cube"
  ? { maximum: number; count: number }
  : { histogram: number[] };

export interface CountResult<E extends Edition = Edition> extends Recomputed<E> {
  kind: "count";
  claim: CountClaim<E>;
}

/** Base class of every error this client throws. */
export class CensusError extends Error {
  override name = "CensusError";
}

/** An argument was rejected before any request was sent. */
export class ArgumentError extends CensusError {
  override name = "ArgumentError";
}

/** The server answered with a status other than 200. */
export class HttpError extends CensusError {
  override name = "HttpError";
  readonly status: number;
  readonly url: string;
  /** Machine-readable code from the API error body, when one was sent. */
  readonly code: string | undefined;
  constructor(status: number, url: string, code?: string, message?: string) {
    super(message ?? `HTTP ${status} for ${url}`);
    this.status = status;
    this.url = url;
    this.code = code;
  }
}

/** The response was not what the contract describes. */
export class ResponseError extends CensusError {
  override name = "ResponseError";
}

/** The server speaks a different major version. */
export class VersionError extends CensusError {
  override name = "VersionError";
  readonly served: string;
  constructor(served: string) {
    super(`server speaks API version ${served}, this client speaks major ${API_MAJOR}`);
    this.served = served;
  }
}

/** A download did not match the length and digest in the metadata. */
export class ChecksumError extends CensusError {
  override name = "ChecksumError";
  readonly expected: Asset;
  readonly actual: Asset;
  constructor(expected: Asset, actual: Asset) {
    super(`checksum mismatch: expected ${expected.sha256} (${expected.bytes} bytes), got ${actual.sha256} (${actual.bytes} bytes)`);
    this.expected = expected;
    this.actual = actual;
  }
}

/** The request did not finish in time. */
export class TimeoutError extends CensusError {
  override name = "TimeoutError";
}

export interface ClientOptions {
  /** Trusted origin. Defaults to https://pequalsnp.org. */
  origin?: string;
  /** Fetch implementation. Defaults to the global one. */
  fetch?: typeof globalThis.fetch;
  /** Per-request limit in milliseconds. Default 30000. */
  timeoutMs?: number;
  /** Largest accepted response body in bytes. Default 262144. */
  maxBytes?: number;
}

type Json = Record<string, unknown>;

function isEdition(value: unknown): value is Edition {
  return typeof value === "string" && (EDITIONS as readonly string[]).includes(value);
}

function natural(value: unknown, name: string, max = Number.MAX_SAFE_INTEGER): number {
  if (typeof value !== "number" || !Number.isSafeInteger(value) || value < 0 || value > max) {
    throw new ArgumentError(`${name} must be an integer from 0 to ${max}`);
  }
  return value;
}

function naturals(value: unknown, name: string, length: number, max?: number): number[] {
  if (!Array.isArray(value) || value.length !== length) {
    throw new ArgumentError(`${name} must list exactly ${length} integers`);
  }
  return value.map((entry, i) => natural(entry, `${name}[${i}]`, max));
}

function hex(bytes: ArrayBuffer): string {
  return Array.from(new Uint8Array(bytes), (b) => b.toString(16).padStart(2, "0")).join("");
}

export class CensusClient {
  readonly origin: string;
  /** `X-API-Version` of the most recent response, when the server sent one. */
  lastApiVersion: string | undefined;
  readonly #fetch: typeof globalThis.fetch;
  readonly #timeoutMs: number;
  readonly #maxBytes: number;

  constructor(options: ClientOptions = {}) {
    let origin: URL;
    try {
      origin = new URL(options.origin ?? DEFAULT_ORIGIN);
    } catch {
      throw new ArgumentError("origin must be an http or https URL");
    }
    if (origin.protocol !== "https:" && origin.protocol !== "http:") {
      throw new ArgumentError("origin must be an http or https URL");
    }
    this.origin = origin.origin;
    this.#fetch = options.fetch ?? globalThis.fetch.bind(globalThis);
    this.#timeoutMs = options.timeoutMs ?? 30_000;
    this.#maxBytes = options.maxBytes ?? 262_144;
  }

  async #bytes(path: string, refusals = false): Promise<{ status: number; body: Uint8Array }> {
    const url = `${this.origin}/api/v${API_MAJOR}/${path}`;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), this.#timeoutMs);
    try {
      const response = await this.#fetch(url, {
        method: "GET",
        redirect: "error",
        credentials: "omit",
        signal: controller.signal,
        headers: { accept: "application/json, text/plain" },
      });
      const served = response.headers.get("x-api-version");
      if (served !== null) {
        if (served.split(".")[0] !== String(API_MAJOR)) {
          controller.abort();
          throw new VersionError(served);
        }
        this.lastApiVersion = served;
      }
      if (response.status !== 200 && !(refusals && response.status >= 400 && response.status < 500)) {
        await response.body?.cancel();
        throw new HttpError(response.status, url);
      }
      const chunks: Uint8Array[] = [];
      let length = 0;
      const reader = response.body?.getReader();
      while (reader) {
        const { done, value } = await reader.read();
        if (done) break;
        length += value.length;
        if (length > this.#maxBytes) {
          await reader.cancel();
          throw new ResponseError(`response for ${url} exceeds ${this.#maxBytes} bytes`);
        }
        chunks.push(value);
      }
      const body = new Uint8Array(length);
      let offset = 0;
      for (const chunk of chunks) {
        body.set(chunk, offset);
        offset += chunk.length;
      }
      return { status: response.status, body };
    } catch (error) {
      if (error instanceof CensusError) throw error;
      if (controller.signal.aborted) throw new TimeoutError(`no answer from ${url} within ${this.#timeoutMs} ms`);
      throw new CensusError(`request to ${url} failed: ${error instanceof Error ? error.message : String(error)}`, { cause: error });
    } finally {
      clearTimeout(timer);
    }
  }

  async #json(path: string, refusals = false): Promise<{ status: number; value: Json }> {
    const { status, body } = await this.#bytes(path, refusals);
    let value: unknown;
    try {
      value = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(body));
    } catch {
      throw new ResponseError(`response for ${path} is not JSON`);
    }
    if (value === null || typeof value !== "object" || Array.isArray(value)) {
      throw new ResponseError(`response for ${path} is not a JSON object`);
    }
    return { status, value: value as Json };
  }

  #edition<E extends Edition>(edition: E): E {
    if (!isEdition(edition)) throw new ArgumentError(`edition must be one of ${EDITIONS.join(", ")}`);
    return edition;
  }

  /** Version of the API that is answering. */
  async version(): Promise<Version> {
    const { value } = await this.#json("version.json");
    if (value.major !== API_MAJOR || typeof value.version !== "string") {
      throw new ResponseError("version resource names another major");
    }
    return value as unknown as Version;
  }

  /** Published editions and their Erdős problem numbers. */
  async editions(): Promise<EditionIndex> {
    const { value } = await this.#json("index.json");
    if (!Array.isArray(value.editions) || value.page_size !== PAGE_SIZE) {
      throw new ResponseError("malformed edition index");
    }
    return value as unknown as EditionIndex;
  }

  /** Sizes, counts, page counts, witnesses and download checksums. */
  async metadata<E extends Edition>(edition: E): Promise<Metadata<E>> {
    const { value } = await this.#json(`${this.#edition(edition)}/metadata.json`);
    if (value.edition !== edition || !Array.isArray(value.sizes)) {
      throw new ResponseError("metadata names another edition");
    }
    return value as unknown as Metadata<E>;
  }

  /** One page of at most 512 graphs. Pages start at zero. */
  async graphs<E extends Edition>(edition: E, size: number, page = 0): Promise<GraphPage<E>> {
    this.#edition(edition);
    natural(size, "size", 8);
    natural(page, "page", 524_287);
    const { value } = await this.#json(`${edition}/${size}/${page}.json`);
    const graphs = value.graphs;
    if (value.edition !== edition || value.size !== size || value.page !== page || !Array.isArray(graphs) || graphs.length < 1 || graphs.length > PAGE_SIZE) {
      throw new ResponseError("graph page does not match the request");
    }
    return value as unknown as GraphPage<E>;
  }

  /** Every page of one size in order. Reads the page count from the metadata. */
  async *pages<E extends Edition>(edition: E, size: number): AsyncGenerator<GraphPage<E>, void, void> {
    const entry = (await this.metadata(edition)).sizes.find((s) => s.size === size);
    if (!entry) throw new ArgumentError(`size ${size} is not published for ${edition}`);
    for (let page = 0; page < entry.pages; page++) {
      yield await this.graphs(edition, size, page);
    }
  }

  /** Every graph of one size in the published deterministic order. */
  async *allGraphs<E extends Edition>(edition: E, size: number): AsyncGenerator<GraphOf<E>, void, void> {
    for await (const page of this.pages(edition, size)) {
      yield* page.graphs;
    }
  }

  /** The stored audit record. For a fresh computation use verifyWitness or verifyCount. */
  async storedVerification<E extends Edition>(edition: E): Promise<StoredVerification<E>> {
    const { value } = await this.#json(`${this.#edition(edition)}/verification.json`);
    if (value.edition !== edition || value.verified !== true || !Array.isArray(value.rows)) {
      throw new ResponseError("malformed verification record");
    }
    return value as unknown as StoredVerification<E>;
  }

  async #recompute(kind: "witness" | "count", edition: Edition, size: number, claim: Record<string, number | number[]>): Promise<Json> {
    const query = new URLSearchParams({ edition, size: String(size) });
    for (const [name, value] of Object.entries(claim)) {
      query.set(name, Array.isArray(value) ? value.join(",") : String(value));
    }
    const url = `verify/${kind}?${query}`;
    const { status, value } = await this.#json(url, true);
    if (status !== 200) {
      const error = value.error as { code?: unknown; message?: unknown } | undefined;
      throw new HttpError(status, `${this.origin}/api/v${API_MAJOR}/${url}`, typeof error?.code === "string" ? error.code : undefined, typeof error?.message === "string" ? error.message : undefined);
    }
    if (value.computed !== true || value.kind !== kind || value.edition !== edition || value.size !== size || typeof value.verified !== "boolean") {
      throw new ResponseError("recomputation result does not match the request");
    }
    const { recomputed, claim: echoed, checker } = value as { recomputed?: Json | null; claim?: Json | null; checker?: Json | null };
    const whole = (n: unknown) => Number.isSafeInteger(n) && (n as number) >= 0;
    const census =
      recomputed != null &&
      typeof recomputed === "object" &&
      (edition === "cube"
        ? [recomputed.host_edges, recomputed.maximum, recomputed.count, recomputed.checked].every(whole)
        : Array.isArray(recomputed.histogram) && recomputed.histogram.length === size && recomputed.histogram.every(whole) && whole(recomputed.graphs) && whole(recomputed.largest_minimum_degree));
    if (!census || echoed == null || typeof echoed !== "object" || typeof checker?.version !== "string" || typeof checker?.sha256 !== "string" || (kind === "witness" && typeof value.valid !== "boolean")) {
      throw new ResponseError("recomputation result is incomplete");
    }
    return value;
  }

  #size(edition: Edition, size: number): number {
    this.#edition(edition);
    const [low, high] = edition === "cube" ? [2, 4] : [4, Number(edition.slice(1))];
    if (!Number.isSafeInteger(size) || size < low || size > high) {
      throw new ArgumentError(`size must be an integer from ${low} to ${high} for ${edition}`);
    }
    return size;
  }

  /**
   * Ask the server to check a witness now. For order editions the witness is
   * the adjacency rows; `verified` means it has no four-cycle and attains the
   * largest minimum degree among all labelled C4-free graphs of that order.
   * For the cube it is a deletion mask; `verified` means the remaining graph
   * has no four-cycle and keeps the maximum number of edges.
   */
  async verifyWitness<E extends Edition>(edition: E, size: number, witness: GraphOf<E>): Promise<WitnessResult<E>> {
    this.#size(edition, size);
    const claim = edition === "cube" ? natural(witness, "witness", 2 ** 32 - 1) : naturals(witness, "witness", size, 255);
    return (await this.#recompute("witness", edition, size, { witness: claim })) as unknown as WitnessResult<E>;
  }

  /**
   * Ask the server to recount now and compare. Order editions take the
   * histogram by minimum degree. The cube takes the maximum edge count and
   * the number of maximum C4-free subgraphs.
   */
  async verifyCount<E extends Edition>(edition: E, size: number, claim: CountClaim<E>): Promise<CountResult<E>> {
    this.#size(edition, size);
    const given = claim as { histogram?: unknown; maximum?: unknown; count?: unknown };
    const checked: Record<string, number | number[]> =
      edition === "cube"
        ? { maximum: natural(given.maximum, "maximum", 32), count: natural(given.count, "count", 2 ** 32) }
        : { histogram: naturals(given.histogram, "histogram", size) };
    return (await this.#recompute("count", edition, size, checked)) as unknown as CountResult<E>;
  }

  /**
   * Download the paper (exact HTML source, served as text) or the original
   * data JSON, and check length and SHA-256 against the metadata.
   */
  async download(edition: Edition, asset: "paper" | "data"): Promise<Uint8Array> {
    if (asset !== "paper" && asset !== "data") throw new ArgumentError("asset must be paper or data");
    const expected = (await this.metadata(edition))[asset];
    const { body } = await this.#bytes(`${edition}/${asset === "data" ? "data.json" : "paper.txt"}`);
    const digest = await globalThis.crypto.subtle.digest("SHA-256", body as Uint8Array<ArrayBuffer>);
    const actual = { bytes: body.length, sha256: hex(digest) };
    if (actual.bytes !== expected.bytes || actual.sha256 !== expected.sha256) {
      throw new ChecksumError(expected, actual);
    }
    return body;
  }
}
