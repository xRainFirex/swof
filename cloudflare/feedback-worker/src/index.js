// SWOF feedback relay: the game POSTs bug reports and messages here, and this
// Worker forwards them to Discord. The Discord webhook URLs live only in this
// Worker's secrets (BUGS_WEBHOOK, MESSAGES_WEBHOOK), never in the game, so
// nobody can pull them out of an APK or exe.
//
// Request: POST / with JSON
//   { "kind": "bug" | "message", "text": "...", "name": "...", "info": { ... } }
// and the header X-SWOF-Key matching the APP_KEY variable (wrangler.toml).
// Responses: 200 {"ok":true}, or 4xx/5xx {"ok":false,"error":"..."}.

const MAX_TEXT = 1500;
const MAX_NAME = 40;
const MAX_INFO = 900;
// Best-effort per-IP limit (per Worker instance): this many sends per window.
const LIMIT = 5;
const WINDOW_MS = 10 * 60 * 1000;
const recent = new Map();

function reply(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function limited(ip) {
  const now = Date.now();
  const times = (recent.get(ip) || []).filter((t) => now - t < WINDOW_MS);
  if (times.length >= LIMIT) {
    recent.set(ip, times);
    return true;
  }
  times.push(now);
  recent.set(ip, times);
  return false;
}

// Keep Discord markdown and mentions from doing anything surprising.
function clean(s, max) {
  return String(s ?? "")
    .replace(/[\u0000-\u0008\u000b-\u001f]/g, "")
    .replace(/@/g, "@​")
    .slice(0, max)
    .trim();
}

// The browser version of the game is on another site (itch.io), so its requests
// need these headers, and the browser asks first with OPTIONS. Open to any site:
// there are no cookies or logins here, only the headers checked below.
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, X-SWOF-Key, X-SWOF-Cloud, X-SWOF-Meta",
  "Access-Control-Expose-Headers": "X-SWOF-Meta",
  "Access-Control-Max-Age": "86400",
};

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS });
    }
    const res = await handle(request, env);
    for (const [k, v] of Object.entries(CORS)) res.headers.set(k, v);
    return res;
  },
};

async function handle(request, env) {
  if (request.method !== "POST") {
    return reply(405, { ok: false, error: "POST only" });
  }
  if (env.APP_KEY && request.headers.get("X-SWOF-Key") !== env.APP_KEY) {
    return reply(403, { ok: false, error: "bad key" });
  }
  const ip = request.headers.get("CF-Connecting-IP") || "unknown";
  if (limited(ip)) {
    return reply(429, { ok: false, error: "too many messages - try again later" });
  }
  let data;
  try {
    data = await request.json();
  } catch {
    return reply(400, { ok: false, error: "bad JSON" });
  }
  const kind = data.kind === "bug" ? "bug" : data.kind === "message" ? "message" : null;
  const text = clean(data.text, MAX_TEXT);
  if (!kind || text.length < 3) {
    return reply(400, { ok: false, error: "nothing to send" });
  }
  const name = clean(data.name, MAX_NAME) || "Anonymous";
  const hook = kind === "bug" ? env.BUGS_WEBHOOK : env.MESSAGES_WEBHOOK;
  if (!hook) {
    return reply(500, { ok: false, error: "webhook not configured" });
  }

  const fields = [];
  if (data.info && typeof data.info === "object") {
    const lines = Object.entries(data.info)
      .slice(0, 15)
      .map(([k, v]) => `**${clean(k, 30)}**: ${clean(v, 120)}`)
      .join("\n");
    if (lines) fields.push({ name: "Game info", value: lines.slice(0, MAX_INFO) });
  }
  const payload = {
    username: kind === "bug" ? "SWOF Bug Reports" : "SWOF Messages",
    allowed_mentions: { parse: [] },
    embeds: [
      {
        title: kind === "bug" ? `Bug report from ${name}` : `Message from ${name}`,
        description: text,
        color: kind === "bug" ? 0xe02020 : 0x30b8f0,
        fields,
        timestamp: new Date().toISOString(),
      },
    ],
  };
  const res = await fetch(hook, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (!res.ok) {
    return reply(502, { ok: false, error: `discord said ${res.status}` });
  }
  return reply(200, { ok: true });
}
