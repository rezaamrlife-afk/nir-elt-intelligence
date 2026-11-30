const UPSTREAM = "https://niron-nir-academy-ai.vercel.app";
const ALLOWED_ORIGINS = new Set([
  "https://rezaamrlife-afk.github.io",
  "https://nir-elt-intelligence-git-featu-2b797f-rezaamrlife-afks-projects.vercel.app",
]);
const ALLOWED_PATHS = new Set(["/api/grok", "/api/vocab", "/api/dictionary"]);
const MAX_BODY_BYTES = 24 * 1024;

function cors(origin) {
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Accept",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
}

export default {
  async fetch(request) {
    const origin = request.headers.get("Origin") || "";
    if (!ALLOWED_ORIGINS.has(origin)) {
      return new Response("Forbidden origin", { status: 403 });
    }

    const url = new URL(request.url);
    if (!ALLOWED_PATHS.has(url.pathname)) {
      return new Response("Not found", { status: 404, headers: cors(origin) });
    }

    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors(origin) });
    }
    if (request.method !== "POST") {
      return new Response("Method not allowed", {
        status: 405,
        headers: { ...cors(origin), "Allow": "POST, OPTIONS" },
      });
    }

    const contentType = request.headers.get("Content-Type") || "";
    if (!contentType.toLowerCase().includes("application/json")) {
      return new Response("Content-Type must be application/json", {
        status: 415,
        headers: cors(origin),
      });
    }

    const declaredLength = Number(request.headers.get("Content-Length") || "0");
    if (declaredLength > MAX_BODY_BYTES) {
      return new Response("Request body too large", { status: 413, headers: cors(origin) });
    }

    const body = await request.arrayBuffer();
    if (body.byteLength > MAX_BODY_BYTES) {
      return new Response("Request body too large", { status: 413, headers: cors(origin) });
    }

    const upstream = await fetch(UPSTREAM + url.pathname, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "Origin": origin,
      },
      body,
      redirect: "manual",
    });

    const headers = new Headers(upstream.headers);
    for (const [key, value] of Object.entries(cors(origin))) headers.set(key, value);
    headers.set("Cache-Control", "no-store");
    headers.delete("content-length");

    return new Response(upstream.body, {
      status: upstream.status,
      statusText: upstream.statusText,
      headers,
    });
  },
};
