// The idea feed for Streuwerk (contract: streuwerk's docs/idea-feed.md,
// version 1). One item a week, "Kalkar diese Woche", from Monday 06:00:
//
//   GET  /feed/items                 the week's item, unless acknowledged
//   POST /feed/items/{id}/picked     {ref, revision}: acknowledged
//   POST /feed/items/{id}/published  not offered (405)
//
// Every request needs `Authorization: Bearer <STREUWERK_FEED_KEY>`, a
// secret of the function. Acknowledged items are kept in
// kompakt_feed_picks (supabase/migrations/20261125090000_kompakt_feed.sql).

import { db } from "./community.ts";
import { eventLine, weekAt, weekEvents, type WeekEvent, weekTitle } from "./week.ts";

type Reply = { status: number; body: unknown };

const failure = (status: number, code: string, message: string): Reply => ({
  status,
  body: { error: { code, message } },
});

async function digest(text: string): Promise<Uint8Array> {
  return new Uint8Array(
    await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)),
  );
}

/** Compares the hashes, so the time taken says nothing about the key. */
async function authorized(request: Request): Promise<boolean | null> {
  const key = Deno.env.get("STREUWERK_FEED_KEY");
  if (!key) return null;
  const given = request.headers.get("authorization")?.match(/^Bearer (.+)$/)?.[1] ?? "";
  const [a, b] = await Promise.all([digest(given), digest(key)]);
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

async function items(events: () => Promise<WeekEvent[]>): Promise<Reply> {
  const week = weekAt(new Date());
  const { data, error } = await db.from("kompakt_feed_picks")
    .select("item_id").eq("item_id", week.id).maybeSingle();
  if (error) throw error;
  const list = data ? [] : weekEvents(await events(), week);
  return {
    status: 200,
    body: {
      format: "idea-feed",
      version: 1,
      source: { name: "Kalkar Kompakt", url: "https://kalkar-it.de/kompakt/" },
      // A week without events is no post; it comes once there are some.
      items: list.length
        ? [{
          id: week.id,
          revision: 1,
          title: weekTitle(week),
          url: "https://kalkar-it.de/kompakt/app/#/termine",
          message: list.map(eventLine).join("\n"),
          notBefore: week.notBefore,
          hashtags: "#kalkar",
          lang: "de",
        }]
        : [],
    },
  };
}

async function picked(request: Request, id: string): Promise<Reply> {
  if (!/^woche-\d{4}-\d{2}$/.test(id)) {
    return failure(404, "not_found", `Kein Eintrag ${id} in diesem Feed.`);
  }
  const body = await request.json().catch(() => null) as Record<string, unknown> | null;
  const ref = typeof body?.ref === "string" ? body.ref : null;
  const revision = Number.isInteger(body?.revision) ? body!.revision as number : 1;
  const { error } = await db.from("kompakt_feed_picks")
    .upsert({ item_id: id, ref, revision }, { onConflict: "item_id", ignoreDuplicates: true });
  if (error) throw error;
  return { status: 200, body: { ok: true } };
}

/** The answer for a feed route, or null when [path] is none. */
export function feedRoute(
  request: Request,
  path: string,
  events: () => Promise<WeekEvent[]>,
): Promise<Reply> | null {
  if (path !== "/feed" && !path.startsWith("/feed/")) return null;
  return (async () => {
    const ok = await authorized(request);
    if (ok === null) {
      return failure(503, "not_configured", "Der Feed ist nicht eingerichtet (STREUWERK_FEED_KEY fehlt).");
    }
    if (!ok) return failure(401, "unauthorized", "Schlüssel abgelehnt.");
    if (path === "/feed/items") {
      return request.method === "GET"
        ? items(events)
        : failure(405, "method", "Nur GET.");
    }
    const m = path.match(/^\/feed\/items\/([^/]+)\/(picked|published)$/);
    if (m && request.method === "POST") {
      return m[2] === "picked"
        ? picked(request, decodeURIComponent(m[1]))
        : failure(405, "not_offered", "Dieser Feed nimmt keine Veröffentlichungen an.");
    }
    return failure(404, "not_found", `Unbekannter Pfad ${path}.`);
  })();
}
