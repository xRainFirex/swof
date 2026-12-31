// SWOF cloud saves: the game uploads and downloads save slots here, kept in
// an R2 bucket. There are no accounts: each player has a random cloud code
// (16 characters, shown in the game as XXXX-XXXX-XXXX-XXXX). The code works
// like a password: the bucket only ever sees its SHA-256 hash, so the files
// are filed under <hash>/slot_<n>.sav and nobody can list other players'.
//
// Every request carries the headers
//   X-SWOF-Key:   matching the APP_KEY variable (wrangler.toml)
//   X-SWOF-Cloud: the player's cloud code
// Routes:
//   GET    /saves          -> {"ok":true,"slots":[{slot,size,uploaded,meta}]}
//   GET    /saves/<slot>   -> the save file (meta in the X-SWOF-Meta header)
//   PUT    /saves/<slot>   -> store the body; X-SWOF-Meta holds the slot's meta
//                             (base64 JSON: club, season, date...)
//   DELETE /saves/<slot>   -> remove it
// Slots are 0-9. Errors: 4xx/5xx {"ok":false,"error":"..."}.

const MAX_BYTES = 24 * 1024 * 1024;
const MAX_META = 2000;
const MAGIC = "SWF1";
// Best-effort per-IP limit (per Worker instance): this many requests per window.
const LIMIT = 60;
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

async function owner(code) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("swof-cloud:" + code));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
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
  if (env.APP_KEY && request.headers.get("X-SWOF-Key") !== env.APP_KEY) {
    return reply(403, { ok: false, error: "bad key" });
  }
  const code = (request.headers.get("X-SWOF-Cloud") || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  if (code.length < 16) {
    return reply(400, { ok: false, error: "bad cloud code" });
  }
  const ip = request.headers.get("CF-Connecting-IP") || "unknown";
  if (limited(ip)) {
    return reply(429, { ok: false, error: "too many requests - try again later" });
  }
  const m = new URL(request.url).pathname.match(/^\/saves(?:\/(\d))?\/?$/);
  if (!m) {
    return reply(404, { ok: false, error: "not found" });
  }
  const prefix = (await owner(code)) + "/";

  if (m[1] === undefined) {
    if (request.method !== "GET") {
      return reply(405, { ok: false, error: "GET only" });
    }
    const listed = await env.SAVES.list({ prefix, include: ["customMetadata"] });
    const slots = listed.objects.map((o) => ({
      slot: Number(o.key.slice(prefix.length).replace(/\D/g, "")),
      size: o.size,
      uploaded: o.uploaded.toISOString(),
      meta: (o.customMetadata && o.customMetadata.meta) || "",
    }));
    return reply(200, { ok: true, slots });
  }

  const key = `${prefix}slot_${m[1]}.sav`;
  switch (request.method) {
    case "GET": {
      const obj = await env.SAVES.get(key);
      if (!obj) {
        return reply(404, { ok: false, error: "nothing in that slot" });
      }
      return new Response(obj.body, {
        headers: {
          "content-type": "application/octet-stream",
          "X-SWOF-Meta": (obj.customMetadata && obj.customMetadata.meta) || "",
        },
      });
    }
    case "PUT": {
      if (Number(request.headers.get("content-length") || 0) > MAX_BYTES) {
        return reply(413, { ok: false, error: "save too big" });
      }
      const body = await request.arrayBuffer();
      if (body.byteLength > MAX_BYTES) {
        return reply(413, { ok: false, error: "save too big" });
      }
      if (new TextDecoder().decode(body.slice(0, 4)) !== MAGIC) {
        return reply(400, { ok: false, error: "not a save file" });
      }
      const meta = (request.headers.get("X-SWOF-Meta") || "").slice(0, MAX_META);
      await env.SAVES.put(key, body, { customMetadata: { meta } });
      return reply(200, { ok: true });
    }
    case "DELETE":
      await env.SAVES.delete(key);
      return reply(200, { ok: true });
  }
  return reply(405, { ok: false, error: "GET, PUT or DELETE" });
}
