#!/usr/bin/env node
// Local preview and verification service. Serves public/ and runs the same
// verification function that Netlify hosts, with the API rules from netlify.toml.
// Usage: node interfaces/serve.mjs [port]   (binds 127.0.0.1, port 0 picks a free one)
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize, sep } from "node:path";
import { fileURLToPath } from "node:url";
import verify, { API_VERSION } from "../netlify/functions/verify/index.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "public");
const types = {
  ".html": "text/html; charset=utf-8", ".json": "application/json", ".txt": "text/plain; charset=utf-8",
  ".css": "text/css; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".svg": "image/svg+xml",
  ".png": "image/png", ".ico": "image/x-icon", ".woff2": "font/woff2", ".xml": "application/xml",
};
const api = {
  "X-API-Version": API_VERSION,
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Expose-Headers": "X-API-Version, Deprecation, Sunset, Link",
};

async function file(pathname) {
  if (pathname === "/api/v1/version") pathname = "/api/v1/version.json";
  if (pathname.endsWith("/")) pathname += "index.html";
  const path = normalize(join(root, decodeURIComponent(pathname)));
  if (!path.startsWith(root + sep)) return null;
  try {
    return { body: await readFile(path), type: types[extname(path)] ?? "application/octet-stream" };
  } catch {
    return null;
  }
}

const server = createServer(async (req, res) => {
  try {
    const url = new URL(req.url, "http://127.0.0.1");
    if (url.pathname.startsWith("/api/v1/verify/")) {
      const chunks = [];
      let size = 0;
      for await (const chunk of req) {
        size += chunk.length;
        if (size > 65536) {
          const refusal = JSON.stringify({ api_version: api["X-API-Version"], error: { code: "body_too_large", message: "The body is limited to 1024 bytes." } });
          return res.writeHead(413, { ...api, "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", Connection: "close" }).end(refusal);
        }
        chunks.push(chunk);
      }
      const body = ["GET", "HEAD"].includes(req.method) ? undefined : Buffer.concat(chunks);
      const answer = await verify(new Request(url, { method: req.method, headers: req.headers, body }));
      res.writeHead(answer.status, Object.fromEntries(answer.headers));
      return res.end(Buffer.from(await answer.arrayBuffer()));
    }
    const versioned = url.pathname.startsWith("/api/") || /^\/census\/[^/]+\/data\.json$/.test(url.pathname);
    const headers = { "X-Content-Type-Options": "nosniff", ...(versioned ? api : {}) };
    if (req.method !== "GET" && req.method !== "HEAD") return res.writeHead(405, { ...headers, Allow: "GET, HEAD" }).end();
    const found = await file(url.pathname);
    const { body, type } = found ?? (await file("/404.html"));
    res.writeHead(found ? 200 : 404, { ...headers, "Content-Type": type, "Content-Length": body.length });
    res.end(req.method === "HEAD" ? undefined : body);
  } catch {
    res.writeHead(400).end();
  }
});

server.listen(Number(process.argv[2] ?? 8000), "127.0.0.1", () => {
  console.log(`http://127.0.0.1:${server.address().port}`);
});
