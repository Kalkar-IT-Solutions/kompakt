// Reports by users (events, closures, clubs, farm shops, and corrections
// of known entries: gone or changed) and their confirmation by others (tables and rules in
// supabase/migrations/20261027060000_kompakt_reports.sql):
//
//   POST /reports              {kind, payload, device}    → {id}
//   GET  /reports/review?device=…&kinds=event,verein       → {report} or {}
//   POST /reports/vote         {id, device, confirms}      → {status}
//   POST /reports/flag         {id, device, reason}        → {status}
//   GET  /community.json                                   → approved items
//   GET  /reports/open-corrections.json                    → corrections still to check
//
// `device` is the app's random id; only its hash is stored. The IP address
// is hashed with a salt of the day, so it limits abuse without following
// anyone. A device sends at most 5 reports a day, an address 10; for flags
// (an entry is inappropriate) it is 10 and 20.

import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { berlinDate, currentCommunity, type ReportKind, validateFlag, validateReport } from "./parse.ts";

export const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

async function sha256(text: string): Promise<string> {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// A secret of its own when set, otherwise the service key, which is secret
// too and never leaves the function.
const SALT = Deno.env.get("KOMPAKT_SALT") ??
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const deviceHash = (device: string) => sha256(`device:${SALT}:${device}`);

function originHash(request: Request): Promise<string> {
  const ip = request.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ??
    "unknown";
  return sha256(`origin:${SALT}:${berlinDate(new Date())}:${ip}`);
}

function validDevice(v: unknown): v is string {
  return typeof v === "string" && /^[0-9a-f-]{32,40}$/i.test(v);
}

type Reply = { status: number; body: unknown; maxAge?: number };

const bad = (error: string): Reply => ({ status: 400, body: { error } });

async function submit(request: Request): Promise<Reply> {
  const body = await request.json().catch(() => null) as Record<string, unknown> | null;
  if (!body || !validDevice(body.device)) return bad("device");
  const checked = validateReport(body.kind, body.payload, berlinDate(new Date()));
  if ("error" in checked) return bad(checked.error);
  const reporter = await deviceHash(body.device);
  const origin = await originHash(request);
  const since = new Date(Date.now() - 86400000).toISOString();
  const [byDevice, byOrigin] = await Promise.all([
    db.from("kompakt_reports").select("id", { count: "exact", head: true })
      .eq("reporter", reporter).gte("created_at", since),
    db.from("kompakt_reports").select("id", { count: "exact", head: true })
      .eq("origin", origin).gte("created_at", since),
  ]);
  if ((byDevice.count ?? 0) >= 5 || (byOrigin.count ?? 0) >= 10) {
    return { status: 429, body: { error: "limit" } };
  }
  const { data, error } = await db.from("kompakt_reports")
    .insert({ kind: checked.kind, payload: checked.payload, reporter, origin })
    .select("id").single();
  if (error) throw error;
  return { status: 201, body: { id: data.id } };
}

async function review(url: URL): Promise<Reply> {
  const device = url.searchParams.get("device");
  if (!validDevice(device)) return bad("device");
  const kinds = (url.searchParams.get("kinds") ?? "")
    .split(",")
    .filter((k): k is ReportKind =>
      ["event", "roadwork", "verein", "hofladen", "correction"].includes(k)
    );
  if (kinds.length === 0) return bad("kinds");
  const { data, error } = await db.rpc("kompakt_next_review", {
    p_voter: await deviceHash(device),
    p_kinds: kinds,
  });
  if (error) throw error;
  const r = (data as { id: string; kind: ReportKind; payload: unknown }[])[0];
  return {
    status: 200,
    body: r ? { report: { id: r.id, kind: r.kind, payload: r.payload } } : {},
  };
}

async function vote(request: Request): Promise<Reply> {
  const body = await request.json().catch(() => null) as Record<string, unknown> | null;
  if (!body || !validDevice(body.device)) return bad("device");
  if (typeof body.id !== "string" || typeof body.confirms !== "boolean") {
    return bad("vote");
  }
  const { data, error } = await db.rpc("kompakt_vote", {
    p_report: body.id,
    p_voter: await deviceHash(body.device),
    p_origin: await originHash(request),
    p_confirms: body.confirms,
  });
  if (error) throw error;
  return { status: 200, body: { status: data } };
}

/** Marks an entry as inappropriate; two flags hold it until it is checked. */
async function flag(request: Request): Promise<Reply> {
  const body = await request.json().catch(() => null) as Record<string, unknown> | null;
  if (!body || !validDevice(body.device)) return bad("device");
  const checked = validateFlag(body.id, body.reason);
  if ("error" in checked) return bad(checked.error);
  const flagger = await deviceHash(body.device);
  const origin = await originHash(request);
  const since = new Date(Date.now() - 86400000).toISOString();
  const [byDevice, byOrigin] = await Promise.all([
    db.from("kompakt_flags").select("report_id", { count: "exact", head: true })
      .eq("flagger", flagger).gte("created_at", since),
    db.from("kompakt_flags").select("report_id", { count: "exact", head: true })
      .eq("origin", origin).gte("created_at", since),
  ]);
  if (byDevice.error) throw byDevice.error;
  if (byOrigin.error) throw byOrigin.error;
  if ((byDevice.count ?? 0) >= 10 || (byOrigin.count ?? 0) >= 20) {
    return { status: 429, body: { error: "limit" } };
  }
  const { data, error } = await db.rpc("kompakt_flag", {
    p_report: checked.id,
    p_flagger: flagger,
    p_origin: origin,
    p_reason: checked.reason,
  });
  if (error) throw error;
  return { status: 200, body: { status: data } };
}

async function community(): Promise<Reply> {
  const { data, error } = await db.from("kompakt_reports")
    .select("id, kind, payload, decided_at")
    .eq("status", "approved")
    .order("decided_at", { ascending: false })
    .limit(500);
  if (error) throw error;
  return {
    status: 200,
    body: {
      fetchedAt: new Date().toISOString(),
      items: currentCommunity(data ?? [], berlinDate(new Date())),
    },
    maxAge: 300,
  };
}

/**
 * Corrections still waiting for votes, so the entry they are about can ask
 * everyone who opens it ("reported closed, is that right?"). Only the
 * target, the change and the note; nothing about the reporter.
 */
async function openCorrections(): Promise<Reply> {
  const { data, error } = await db.from("kompakt_reports")
    .select("id, payload")
    .eq("status", "pending")
    .eq("kind", "correction")
    .order("created_at", { ascending: false })
    .limit(300);
  if (error) throw error;
  return {
    status: 200,
    body: {
      corrections: (data ?? []).map((r) => {
        const p = r.payload as Record<string, unknown>;
        const t = (p.target ?? {}) as Record<string, unknown>;
        return { id: r.id, type: t.type, key: t.key, change: p.change, note: p.note ?? null };
      }),
    },
    maxAge: 60,
  };
}

/** The answer for a community route, or null when [path] is none. */
export function communityRoute(
  request: Request,
  path: string,
): Promise<Reply> | null {
  const url = new URL(request.url);
  if (request.method === "POST" && path === "/reports") return submit(request);
  if (request.method === "POST" && path === "/reports/vote") return vote(request);
  if (request.method === "POST" && path === "/reports/flag") return flag(request);
  if (request.method === "GET" && path === "/reports/review") return review(url);
  if (request.method === "GET" && path === "/community.json") return community();
  if (request.method === "GET" && path === "/reports/open-corrections.json") {
    return openCorrections();
  }
  return null;
}
