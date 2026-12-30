// Pure parsers for the sources the function reads. No Deno or Node APIs,
// so the same file runs in the Edge Function and in the Node tests.

/** A council meeting in the app's seed format; times are Kalkar's wall clock. */
export type CouncilEvent = {
  title: string;
  kind: "council";
  start: string;
  place?: string;
  url?: string;
};

/** An issue of the Amtsblatt. */
export type GazetteIssue = { title: string; date: string; url: string };

/** `YYYY-MM-DD` of [now] in Kalkar. */
export function berlinDate(now: Date): string {
  return new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Berlin" })
    .format(now);
}

function unescapeIcs(value: string): string {
  return value
    .replace(/\\n/gi, " ")
    .replace(/\\([,;\\])/g, "$1")
    .trim();
}

/**
 * The meetings from the council portal's iCal feed that start today or
 * later, earliest first. Start times stay in Europe/Berlin, as the feed
 * gives them; the end times are placeholders and are left out.
 */
export function parseCouncilIcs(ics: string, now: Date): CouncilEvent[] {
  const today = berlinDate(now);
  const unfolded = ics.replace(/\r\n/g, "\n").replace(/\n[ \t]/g, "");
  const events: CouncilEvent[] = [];
  for (const block of unfolded.split("BEGIN:VEVENT").slice(1)) {
    const body = block.split("END:VEVENT")[0];
    const field = (name: string) =>
      body.match(new RegExp(`^${name}(?:;[^:\\n]*)?:(.*)$`, "m"))?.[1];
    const start = field("DTSTART")?.match(
      /^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2}))?/,
    );
    const title = field("SUMMARY");
    if (!start || !title) continue;
    const [, y, mo, d, h = "00", mi = "00", s = "00"] = start;
    if (`${y}-${mo}-${d}` < today) continue;
    const description = unescapeIcs(field("DESCRIPTION") ?? "");
    const location = unescapeIcs(field("LOCATION") ?? "")
      .replace(/\s+/g, " ")
      .replace(/\s+,/g, ",");
    events.push({
      title: unescapeIcs(title),
      kind: "council",
      start: `${y}-${mo}-${d}T${h}:${mi}:${s}`,
      ...(location ? { place: location } : {}),
      ...(description.match(/https?:\/\/\S+/)
        ? { url: description.match(/https?:\/\/\S+/)![0] }
        : {}),
    });
  }
  return events.sort((a, b) => a.start.localeCompare(b.start));
}

function decodeEntities(text: string): string {
  return text
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&#0?39;/g, "'")
    .replace(/&#0?38;/g, "&")
    .replace(/&nbsp;/g, " ")
    .trim();
}

/**
 * The issues on abi.kalkar.de/termine, newest first: each table row has
 * the date in the link's title and the issue's name in the last column.
 */
export function parseGazetteHtml(html: string): GazetteIssue[] {
  const row =
    /title="Amtsblatt vom [^,"]+, (\d{2})\.(\d{2})\.(\d{4})"[\s\S]*?<td class="column-uebersicht"><a href="([^"]+)">([^<]+)<\/a>/g;
  const issues: GazetteIssue[] = [];
  for (const m of html.matchAll(row)) {
    const [, d, mo, y, url, title] = m;
    issues.push({ title: decodeEntities(title), date: `${y}-${mo}-${d}`, url: decodeEntities(url) });
  }
  return issues.sort((a, b) => b.date.localeCompare(a.date));
}

/** A club's event in the app's seed format. */
export type ClubEvent = {
  title: string;
  kind: "event";
  start: string;
  end?: string;
  allDay: boolean;
  place?: string;
  url?: string;
  ortsteile: string[];
};

const berlinWallClock = new Intl.DateTimeFormat("sv-SE", {
  timeZone: "Europe/Berlin",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  second: "2-digit",
  hourCycle: "h23",
});

/** `20261206T170000`, `20261107` or `20261206T160000Z` as Kalkar's wall clock. */
function icsTime(value: string): { at: string; allDay: boolean } | null {
  const m = value.match(/^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?$/);
  if (!m) return null;
  const [, y, mo, d, h, mi, s, utc] = m;
  if (h === undefined) return { at: `${y}-${mo}-${d}`, allDay: true };
  if (!utc) return { at: `${y}-${mo}-${d}T${h}:${mi}:${s}`, allDay: false };
  const local = berlinWallClock
    .format(new Date(Date.UTC(+y, +mo - 1, +d, +h, +mi, +s)))
    .replace(" ", "T");
  return { at: local, allDay: false };
}

/** `Grieth am Rhein, Grieth am Rhein, Deutschland` → `Grieth am Rhein`. */
function cleanPlace(location: string): string {
  const parts = location
    .split(",")
    .map((p) => p.trim())
    .filter((p) => p && p !== "Deutschland" && p !== "Germany");
  return [...new Set(parts)].join(", ");
}

/**
 * The events of a club's iCal feed that start today or later, tagged with
 * the club's Ortsteile. Time zone blocks are skipped; all-day events keep
 * their date.
 */
export function parseClubIcs(
  ics: string,
  ortsteile: string[],
  now: Date,
): ClubEvent[] {
  const today = berlinDate(now);
  const unfolded = ics.replace(/\r\n/g, "\n").replace(/\n[ \t]/g, "");
  const events: ClubEvent[] = [];
  for (const block of unfolded.split("BEGIN:VEVENT").slice(1)) {
    const body = block.split("END:VEVENT")[0];
    const field = (name: string) =>
      body.match(new RegExp(`^${name}(?:;[^:\\n]*)?:(.*)$`, "m"))?.[1]?.trim();
    const start = icsTime(field("DTSTART") ?? "");
    const title = unescapeIcs(field("SUMMARY") ?? "");
    if (!start || !title || start.at.slice(0, 10) < today) continue;
    const end = icsTime(field("DTEND") ?? "");
    const place = cleanPlace(unescapeIcs(field("LOCATION") ?? ""));
    const url = field("URL");
    events.push({
      title,
      kind: "event",
      start: start.at,
      // An all-day DTEND is exclusive; the app wants the last day.
      ...(end && !end.allDay ? { end: end.at } : {}),
      allDay: start.allDay,
      ...(place ? { place } : {}),
      ...(url?.startsWith("http") ? { url } : {}),
      ortsteile,
    });
  }
  return events.sort((a, b) => a.start.localeCompare(b.start));
}

/** A news item of the parishes: title, day and page only, no text. */
export type ParishNews = { title: string; date: string; url: string };

/** The current "Gemeinde aktuell" (weekly bulletin, PDF). */
export type Bulletin = { url: string; date: string };

/**
 * The newest items of the parishes' RSS feed, newest first. Only title,
 * day and link: the texts may name people.
 */
export function parseParishRss(xml: string, limit: number): ParishNews[] {
  const items: ParishNews[] = [];
  for (const block of xml.split("<item>").slice(1)) {
    const title = block.match(/<title>([^<]*)<\/title>/)?.[1];
    const url = block.match(/<link>([^<]*)<\/link>/)?.[1];
    const pub = block.match(/<pubDate>([^<]*)<\/pubDate>/)?.[1];
    const when = pub ? new Date(pub) : null;
    if (!title || !url?.startsWith("https://") || !when || isNaN(+when)) continue;
    items.push({
      title: decodeEntities(title),
      date: berlinDate(when),
      url: decodeEntities(url),
    });
  }
  return items.sort((a, b) => b.date.localeCompare(a.date)).slice(0, limit);
}

/** The link to the current bulletin on the parishes' homepage. */
export function parseBulletin(html: string, base: string): Bulletin | null {
  const m = html.match(
    /href="([^"]*gemakt_(\d{2})\.(\d{2})\.(\d{4})\.pdf)"/,
  );
  if (!m) return null;
  const [, path, d, mo, y] = m;
  return { url: new URL(path, base).toString(), date: `${y}-${mo}-${d}` };
}

/** Kalkar's market square, the centre for distances. */
export const KALKAR = { lat: 51.7393, lon: 6.2925 };

/** Great-circle distance in km. */
export function distanceKm(
  a: { lat: number; lon: number },
  b: { lat: number; lon: number },
): number {
  const rad = Math.PI / 180;
  const dLat = (b.lat - a.lat) * rad;
  const dLon = (b.lon - a.lon) * rad;
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(a.lat * rad) * Math.cos(b.lat * rad) * Math.sin(dLon / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}

/** Roadworks or a closure on a motorway near Kalkar. */
export type RoadWork = {
  road: string;
  title: string;
  direction?: string;
  kind: "roadworks" | "closure";
  start?: string;
  end?: string;
  planned: boolean;
  blocked: boolean;
  /** `Länge: 1.55 km | Max. 80 km/h`, as the source writes it. */
  details?: string;
  distanceKm: number;
  /** The page that announces it (hand-kept entries). */
  url?: string;
  /** The stretch it covers, `[lat, lon]` pairs (Straßen.NRW). */
  line?: [number, number][];
  /** The roads of the signposted detour, `K43, L362` (Straßen.NRW). */
  detour?: string;
  /** Who reports it, if not the Autobahn GmbH or a hand-kept entry. */
  source?: string;
};

/** `Ende: 23.11.26 um 00:00 Uhr` → `2026-11-23T00:00:00`. */
function autobahnTime(line: string | undefined): string | undefined {
  const m = line?.match(/(\d{2})\.(\d{2})\.(\d{2}) um (\d{2}):(\d{2})/);
  return m ? `20${m[3]}-${m[2]}-${m[1]}T${m[4]}:${m[5]}:00` : undefined;
}

/**
 * The items of one Autobahn API answer (`roadworks` or `closure` of one
 * road) within [radiusKm] of Kalkar that are not over at [now], nearest
 * first. The end only exists in the description text.
 */
export function parseAutobahn(
  json: unknown,
  kind: "roadworks" | "closure",
  now: Date,
  radiusKm: number,
): RoadWork[] {
  const list = (json as Record<string, unknown> | null)?.[kind];
  if (!Array.isArray(list)) return [];
  const nowLocal = berlinWallClock.format(now).replace(" ", "T");
  const works: RoadWork[] = [];
  for (const item of list as Record<string, unknown>[]) {
    const c = item.coordinate as { lat?: unknown; long?: unknown } | undefined;
    const lat = Number(c?.lat);
    const lon = Number(c?.long);
    const title = typeof item.title === "string" ? item.title : "";
    if (!title || !isFinite(lat) || !isFinite(lon)) continue;
    const distance = distanceKm(KALKAR, { lat, lon });
    if (distance > radiusKm) continue;
    const lines = Array.isArray(item.description)
      ? (item.description as unknown[]).filter((l) => typeof l === "string") as string[]
      : [];
    const start = autobahnTime(lines.find((l) => l.startsWith("Beginn:")));
    const end = autobahnTime(lines.find((l) => l.startsWith("Ende:")));
    if (end && end < nowLocal) continue;
    const [road, section] = title.split("|").map((p) => p.trim());
    const direction = typeof item.subtitle === "string"
      ? item.subtitle.trim()
      : "";
    const details = lines.find((l) => l.startsWith("Länge:"));
    works.push({
      road,
      title: section ?? title,
      ...(direction ? { direction } : {}),
      kind,
      ...(start ? { start } : {}),
      ...(end ? { end } : {}),
      planned: item.future === true,
      blocked: item.isBlocked === true || item.isBlocked === "true",
      ...(details ? { details } : {}),
      distanceKm: Math.round(distance),
    });
  }
  return works;
}

/** The text of an XML element, entities resolved. */
function xmlText(text: string): string {
  return text
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&amp;/g, "&")
    .replace(/\s+/g, " ")
    .trim();
}

/** The content of each `<tag …>…</tag>` in [xml], in order. */
function datexAll(xml: string, tag: string): string[] {
  const out: string[] = [];
  const re = new RegExp(`<${tag}(?:\\s[^>]*)?>([\\s\\S]*?)</${tag}>`, "g");
  for (const m of xml.matchAll(re)) out.push(m[1]);
  return out;
}

/**
 * The public comments of a DATEX II record by their type: Straßen.NRW's
 * works feed names it in `commentType2` (roadworksName, roadworksType,
 * routeRecommendation), VIZ.NRW in `commentType` (description,
 * locationDescriptor).
 */
function datexComments(record: string): Map<string, string> {
  const comments = new Map<string, string>();
  for (const c of datexAll(record, "generalPublicComment")) {
    const value = c.match(/<value[^>]*>([^<]*)<\/value>/)?.[1];
    const type = c.match(/<commentType2?>([^<]*)</)?.[1] ?? "";
    if (value && !comments.has(type)) comments.set(type, xmlText(value));
  }
  return comments;
}

/** `lat lon lat lon …` as pairs, rounded to about a metre. */
function posList(text: string): [number, number][] {
  const v = text.trim().split(/\s+/).map(Number);
  const pairs: [number, number][] = [];
  for (let i = 0; i + 1 < v.length; i += 2) {
    if (isFinite(v[i]) && isFinite(v[i + 1])) {
      pairs.push([+v[i].toFixed(5), +v[i + 1].toFixed(5)]);
    }
  }
  return pairs;
}

function nearest(points: [number, number][]): number {
  let best = Infinity;
  for (const [lat, lon] of points) {
    best = Math.min(best, distanceKm(KALKAR, { lat, lon }));
  }
  return best;
}

const DATEX_WORKS = /^(MaintenanceWorks|ConstructionWorks|RoadOrCarriagewayOrLaneManagement)$/;

/**
 * The works and closures of a Straßen.NRW DATEX II v2 situation publication
 * (Mobilithek: works on the lower-order network, or VIZ.NRW's traffic
 * information) within [radiusKm] of Kalkar that are not over at [now],
 * nearest first. One situation is one work; its first works record gives
 * road, times and the stretch (`gmlLineString`), a `roadClosed` record
 * makes it a closure. Motorways are left out, the Autobahn GmbH reports
 * them. [detours] (from [parseDatexDetours]) adds the detour's roads.
 */
export function parseDatexWorks(
  xml: string,
  now: Date,
  radiusKm: number,
  detours: Map<string, string> = new Map(),
): RoadWork[] {
  const nowLocal = berlinWallClock.format(now).replace(" ", "T");
  const works: RoadWork[] = [];
  for (const block of xml.split("<situation ").slice(1)) {
    const id = block.match(/^id="([^"]*)"/)?.[1] ?? "";
    // Cheap test first: the display points lie on the stretch, a stretch
    // longer than the margin is rare.
    const shown: [number, number][] = [];
    for (const m of block.matchAll(/<latitude>([\d.]+)<\/latitude>\s*<longitude>([\d.]+)</g)) {
      shown.push([Number(m[1]), Number(m[2])]);
    }
    if (!shown.length || nearest(shown) > radiusKm + 30) continue;
    const records = [...block.matchAll(
      /<situationRecord [^>]*xsi:type="(\w+)"[^>]*>([\s\S]*?)<\/situationRecord>/g,
    )].filter((m) => DATEX_WORKS.test(m[1]));
    if (!records.length) continue;
    const main = records.find((m) => m[1] !== "RoadOrCarriagewayOrLaneManagement") ?? records[0];
    const body = main[2];
    if (/<validityStatus>suspended</.test(body)) continue;
    const lines = records.flatMap((m) => datexAll(m[2], "posList").map(posList));
    const distance = Math.min(nearest(shown), ...lines.map(nearest));
    if (distance > radiusKm) continue;
    const start = berlinTime(body.match(/<overallStartTime>([^<]*)</)?.[1]);
    const end = berlinTime(body.match(/<overallEndTime>([^<]*)</)?.[1]);
    if (end && end < nowLocal) continue;
    const comments = datexComments(body);
    const overall = block.match(/<overallSituation[\s\S]*?<\/overallSituation>/)?.[0];
    const name = (overall ? datexComments(overall) : comments).get("roadworksName") ??
      comments.get("roadworksName");
    // VIZ.NRW: "A3 Arnheim Richtung Oberhausen zwischen …"
    const place = comments.get("locationDescriptor") ?? comments.get("description");
    const road = body.match(/<roadNumber>([^<]*)</)?.[1]?.trim() ??
      place?.match(/\b([ABLK] ?\d+[a-z]?)\b/)?.[1]?.replace(" ", "") ?? "";
    if (/^A ?\d/.test(road)) continue;
    const title = name ?? place?.replace(road, "").replace(/^[\s,]+/, "") ?? road;
    if (!title) continue;
    const closed = records.some((m) =>
      /<roadOrCarriagewayOrLaneManagementType>(roadClosed|carriagewayClosures)</.test(m[2])
    );
    const details = [
      comments.get("roadworksType"),
      comments.has("routeRecommendation")
        ? `Umleitung: ${comments.get("routeRecommendation")}`
        : undefined,
      overall ? undefined : comments.get("description"),
    ].filter(Boolean).join(". ");
    const line = datexAll(body, "posList").map(posList).find((l) => l.length > 1);
    const detour = detours.get(id);
    works.push({
      road,
      title,
      kind: closed ? "closure" : "roadworks",
      ...(start ? { start } : {}),
      ...(end ? { end } : {}),
      planned: !!start && start > nowLocal,
      blocked: closed,
      ...(details ? { details } : {}),
      distanceKm: Math.round(distance),
      ...(line ? { line } : {}),
      ...(detour ? { detour } : {}),
      source: "Straßen.NRW",
    });
  }
  return works.sort((a, b) => a.distanceKm - b.distanceKm);
}

/**
 * The detours of Straßen.NRW's Umleitungen feed by the situation they
 * bypass: the roads of each signposted route, both directions joined.
 */
export function parseDatexDetours(xml: string): Map<string, string> {
  const detours = new Map<string, string[]>();
  for (const block of xml.split("<situation ").slice(1)) {
    const id = block.match(/<relatedSituation id="([^"]*)"/)?.[1];
    if (!id) continue;
    for (const route of datexAll(block, "alternativeRoute")) {
      const roads = datexAll(route, "roadNumber").map(xmlText).join(", ");
      if (!roads) continue;
      const list = detours.get(id) ?? [];
      if (!list.includes(roads)) list.push(roads);
      detours.set(id, list);
    }
  }
  return new Map([...detours].map(([id, list]) => [id, list.join(" / ")]));
}

/**
 * The hand-kept [local] works next to Straßen.NRW's [reported] ones: a
 * hand-kept entry on the same road (Kreis road numbers repeat from Kreis
 * to Kreis, so also about as far from Kalkar) whose time overlaps drops out. The
 * report keeps its stretch and times and takes over the entry's page and
 * Ortsteile; when only the entry knows that the road is closed (the
 * Kreis announced a full closure that the feed lists as works), it takes
 * that too.
 */
export function mergeReportedWorks(
  local: (RoadWork & { ortsteile?: string[] })[],
  reported: RoadWork[],
): (RoadWork & { ortsteile?: string[] })[] {
  const roads = (w: RoadWork) => w.road.split(/,\s*/).map((r) => r.replace(" ", ""));
  const overlaps = (a: RoadWork, b: RoadWork) =>
    (!a.start || !b.end || a.start <= b.end) && (!b.start || !a.end || b.start <= a.end);
  const merged: (RoadWork & { ortsteile?: string[] })[] = reported.map((w) => ({ ...w }));
  const kept = local.filter((entry) => {
    const match = merged.find((w) =>
      roads(w).some((r) => roads(entry).includes(r)) && overlaps(w, entry) &&
      Math.abs(w.distanceKm - entry.distanceKm) <= 3
    );
    if (!match) return true;
    if (entry.url) match.url = entry.url;
    if (entry.ortsteile) match.ortsteile = entry.ortsteile;
    if (entry.kind === "closure" && match.kind !== "closure") {
      Object.assign(match, { kind: "closure", blocked: true });
      if (entry.details) match.details = entry.details;
    }
    return false;
  });
  return [...kept, ...merged];
}

/** Only the PEM blocks of [text]: openssl writes "Bag Attributes" before them. */
export function pemBlocks(text: string): string {
  return (text.match(/-----BEGIN [A-Z ]+-----[\s\S]*?-----END [A-Z ]+-----/g) ?? [])
    .join("\n") + "\n";
}

/** A press release about a road, linked, not copied. */
export type RoadNews = { title: string; date: string; url: string };

/**
 * The items of a WordPress feed about roads in Kalkar (title or text names
 * Kalkar or one of its Ortsteile and a closure or road work), published
 * within [days] of [now], newest first. Tracking parameters are dropped.
 */
export function parseRoadNewsRss(
  xml: string,
  now: Date,
  days: number,
): RoadNews[] {
  const place =
    /Kalkar|Altkalkar|Appeldorn|Grieth|Hanselaer|Hönnepel|Kehrum|Louisendorf|Niedermörmter|Wissel/;
  const road = /Sperrung|gesperrt|Straße|Baustelle|saniert|Umleitung|K\s?\d+/;
  const items: RoadNews[] = [];
  for (const block of xml.split("<item>").slice(1)) {
    const title = block.match(/<title>([^<]*)<\/title>/)?.[1];
    const url = block.match(/<link>([^<]*)<\/link>/)?.[1];
    const pub = block.match(/<pubDate>([^<]*)<\/pubDate>/)?.[1];
    const when = pub ? new Date(pub) : null;
    if (!title || !url?.startsWith("https://") || !when || isNaN(+when)) continue;
    if (+now - +when > days * 86400000) continue;
    const text = block.replace(/<[^>]+>/g, " ");
    if (!place.test(text) || !road.test(text)) continue;
    const link = new URL(decodeEntities(url));
    link.search = "";
    link.hash = "";
    items.push({
      title: decodeEntities(title),
      date: berlinDate(when),
      url: link.toString(),
    });
  }
  return items.sort((a, b) => b.date.localeCompare(a.date));
}

/** A bus leaving a stop; times are Kalkar's wall clock. */
export type Departure = {
  line: string;
  destination: string;
  planned: string;
  /** With real-time data only. */
  estimated?: string;
  platform?: string;
  cancelled: boolean;
};

/** A notice of the transport association: closure, moved stop. */
export type TransitNotice = { title: string; url?: string };

/** An instant in UTC (`…Z`) as Kalkar's wall clock, `YYYY-MM-DDTHH:MM:SS`. */
function berlinTime(utc: unknown): string | undefined {
  if (typeof utc !== "string") return undefined;
  const at = new Date(utc);
  return isNaN(+at) ? undefined : berlinWallClock.format(at).replace(" ", "T");
}

/**
 * The next [limit] departures of an EFA departure monitor answer
 * (rapidJSON) and the notices attached to them, without duplicates.
 */
export function parseEfaDepartures(
  json: unknown,
  limit: number,
): { departures: Departure[]; notices: TransitNotice[] } {
  const events = (json as Record<string, unknown> | null)?.stopEvents;
  if (!Array.isArray(events)) return { departures: [], notices: [] };
  const departures: Departure[] = [];
  const notices = new Map<string, TransitNotice>();
  for (const e of events as Record<string, any>[]) {
    const planned = berlinTime(e.departureTimePlanned);
    const line = e.transportation?.number ?? e.transportation?.disassembledName;
    const destination = e.transportation?.destination?.name;
    if (!planned || typeof line !== "string" || typeof destination !== "string") {
      continue;
    }
    const estimated = berlinTime(e.departureTimeEstimated);
    const platform = e.location?.properties?.platformName;
    const status: unknown[] = Array.isArray(e.realtimeStatus) ? e.realtimeStatus : [];
    departures.push({
      line,
      destination,
      planned,
      ...(estimated ? { estimated } : {}),
      ...(typeof platform === "string" && platform ? { platform } : {}),
      cancelled: e.isCancelled === true || status.includes("TRIP_CANCELLED"),
    });
    for (const info of Array.isArray(e.infos) ? e.infos : []) {
      const title = info?.title ?? info?.subtitle;
      if (typeof title !== "string" || !title) continue;
      const url = typeof info.url === "string" && /^https?:\/\//.test(info.url)
        ? info.url.replace(/^http:/, "https:")
        : undefined;
      notices.set(info.id ?? title, { title, ...(url ? { url } : {}) });
    }
  }
  return {
    departures: departures.slice(0, limit),
    notices: [...notices.values()],
  };
}

/** A pharmacy on emergency duty, with its distance from Kalkar. */
export type DutyPharmacy = {
  name: string;
  address: string;
  phone?: string;
  /** `YYYY-MM-DD`: on duty from 9:00 that day to 9:00 the next. */
  day: string;
  distanceKm: number;
};

/** The day whose duty runs at [now]: duties change at 9:00 in Kalkar. */
export function dutyDay(now: Date): string {
  const hour = Number(
    new Intl.DateTimeFormat("en-GB", {
      timeZone: "Europe/Berlin",
      hour: "2-digit",
      hourCycle: "h23",
    }).format(now),
  );
  return berlinDate(hour < 9 ? new Date(+now - 12 * 3600000) : now);
}

/**
 * The pharmacies of the Apothekerkammer Nordrhein's XML export
 * (`m=koord`), nearest first.
 */
export function parsePharmacyXml(xml: string): DutyPharmacy[] {
  const pharmacies: DutyPharmacy[] = [];
  for (const block of xml.split("<notdienst>").slice(1)) {
    const field = (name: string) =>
      decodeEntities(
        block.match(new RegExp(`<${name}>([^<]*)</${name}>`))?.[1] ?? "",
      );
    const day = field("datum").match(/^(\d{2})\.(\d{2})\.(\d{4})$/);
    const lat = Number(field("latitude"));
    const lon = Number(field("longitude"));
    const name = field("apotheke");
    if (!day || !name || !isFinite(lat) || !isFinite(lon)) continue;
    const phone = field("telefon");
    pharmacies.push({
      name,
      address: `${field("strasse")}, ${field("plz")} ${field("ort")}`,
      ...(phone ? { phone } : {}),
      day: `${day[3]}-${day[2]}-${day[1]}`,
      distanceKm: Math.round(distanceKm(KALKAR, { lat, lon })),
    });
  }
  return pharmacies.sort((a, b) => a.distanceKm - b.distanceKm);
}

/** The hand-kept [works] that are not over at [now]. */
export function currentWorks(works: RoadWork[], now: Date): RoadWork[] {
  const nowLocal = berlinWallClock.format(now).replace(" ", "T");
  return works.filter((w) => !w.end || w.end >= nowLocal);
}

/** What users may report. */
export type ReportKind = "event" | "roadwork" | "verein" | "hofladen" | "correction";

/** What a correction can be about, and what it says. */
// `ort`: a place on the map from OpenStreetMap, keyed by its OSM id.
export const CORRECTION_TARGETS = ["event", "roadwork", "verein", "hofladen", "ort"];
export const CORRECTION_CHANGES = ["inactive", "changed"];

export const FARM_KINDS = ["hofladen", "automat", "selbstbedienung", "saisonstand", "hofcafe"];

export const ORTSTEILE = [
  "kalkar", "altkalkar", "appeldorn", "bylerward", "emmericher-eyland",
  "grieth", "hanselaer", "hoennepel", "kehrum", "neulouisendorf",
  "niedermoermter", "wissel", "wisselward",
];

/** The categories of the club list (assets/seed/ortsteile.json). */
export const VEREIN_CATEGORIES = [
  "Sport", "Schützen", "Karneval", "Musik/Chor", "Musik/Tambourcorps",
  "Bruderschaft (kirchlich)", "Gilde (kirchlich)", "Landfrauen",
  "Feuerwehr", "Politik", "Sonstiges",
];

/** Spaces collapsed, control characters dropped. */
function clean(v: unknown): string {
  return typeof v === "string"
    ? v.replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim()
    : "";
}

/**
 * Free text must not carry contact data of private people: no e-mail
 * addresses, phone numbers or links.
 */
function isPlainText(text: string): boolean {
  return !/@|https?:|www\.|\d[\d /-]{5,}\d/i.test(text);
}

function addDays(day: string, days: number): string {
  const d = new Date(`${day}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

function validDay(v: unknown): string | null {
  if (typeof v !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(v)) return null;
  return new Date(`${v}T12:00:00Z`).toISOString().slice(0, 10) === v ? v : null;
}

function httpsUrl(v: unknown): string | null {
  const s = clean(v);
  if (!s) return null;
  try {
    const u = new URL(s);
    return u.protocol === "https:" && s.length <= 300 ? u.toString() : null;
  } catch {
    return null;
  }
}

/**
 * The checked, trimmed payload of a report sent at [today]
 * (`YYYY-MM-DD`), or the reason it is refused.
 */
export function validateReport(
  kind: unknown,
  payload: unknown,
  today: string,
): { kind: ReportKind; payload: Record<string, unknown> } | { error: string } {
  const p = (payload ?? {}) as Record<string, unknown>;
  const ortsteil = clean(p.ortsteil);
  if (ortsteil && !ORTSTEILE.includes(ortsteil)) return { error: "ortsteil" };
  const url = p.url ? httpsUrl(p.url) : null;
  if (p.url && !url) return { error: "url" };
  const text = (name: string, min: number, max: number) => {
    const v = clean(p[name]);
    return v.length >= min && v.length <= max && (!v || isPlainText(v))
      ? v
      : null;
  };
  switch (kind) {
    case "event": {
      const title = text("title", 3, 80);
      const place = text("place", 0, 80);
      const date = validDay(p.date);
      const time = clean(p.time);
      if (title === null) return { error: "title" };
      if (place === null) return { error: "place" };
      if (!date || date < today || date > addDays(today, 365)) {
        return { error: "date" };
      }
      if (time && !/^([01]\d|2[0-3]):[0-5]\d$/.test(time)) {
        return { error: "time" };
      }
      return {
        kind,
        payload: {
          title, date,
          ...(time ? { time } : {}),
          ...(place ? { place } : {}),
          ...(ortsteil ? { ortsteil } : {}),
          ...(url ? { url } : {}),
        },
      };
    }
    case "roadwork": {
      const place = text("place", 3, 80);
      const note = text("note", 0, 140);
      const until = p.until ? validDay(p.until) : null;
      if (place === null) return { error: "place" };
      if (note === null) return { error: "note" };
      if (p.until && (!until || until < today || until > addDays(today, 730))) {
        return { error: "until" };
      }
      return {
        kind,
        payload: {
          place,
          closed: p.closed === true,
          ...(until ? { until } : {}),
          ...(note ? { note } : {}),
          ...(ortsteil ? { ortsteil } : {}),
        },
      };
    }
    case "verein": {
      const name = text("name", 3, 100);
      const category = clean(p.category);
      if (name === null) return { error: "name" };
      if (!VEREIN_CATEGORIES.includes(category)) return { error: "category" };
      return {
        kind,
        payload: {
          name, category,
          ...(ortsteil ? { ortsteil } : {}),
          ...(url ? { url } : {}),
        },
      };
    }
    case "hofladen": {
      const name = text("name", 3, 80);
      const farmKind = clean(p.kind) || "hofladen";
      // Hours and addresses carry digits; only mail and links are refused.
      const loose = (n: string, max: number) => {
        const v = clean(p[n]);
        return v.length <= max && !/@|https?:|www\./i.test(v) ? v : null;
      };
      const hoursText = loose("hoursText", 100);
      const address = loose("address", 100);
      const products = Array.isArray(p.products)
        ? p.products.map(clean).filter((x) => x && x.length <= 30 && isPlainText(x)).slice(0, 12)
        : [];
      if (name === null) return { error: "name" };
      if (!FARM_KINDS.includes(farmKind)) return { error: "kind" };
      if (products.length === 0) return { error: "products" };
      if (hoursText === null) return { error: "hoursText" };
      if (address === null) return { error: "address" };
      return {
        kind,
        payload: {
          name, kind: farmKind, products,
          ...(hoursText ? { hoursText } : {}),
          ...(address ? { address } : {}),
          ...(ortsteil ? { ortsteil } : {}),
          ...(url ? { url } : {}),
        },
      };
    }
    case "correction": {
      // A known entry is gone or wrong: its type, the app's key for it,
      // its name for the people who check, and what changed.
      const target = (p.target ?? {}) as Record<string, unknown>;
      const type = clean(target.type);
      const key = clean(target.key);
      const name = clean(target.name);
      const change = clean(p.change);
      const note = clean(p.note);
      if (!CORRECTION_TARGETS.includes(type)) return { error: "target" };
      if (!key || key.length > 200 || !name || name.length > 120) {
        return { error: "target" };
      }
      if (!CORRECTION_CHANGES.includes(change)) return { error: "change" };
      if (note.length > 140 || /@|https?:|www\./i.test(note)) {
        return { error: "note" };
      }
      if (change === "changed" && note.length < 3) return { error: "note" };
      return {
        kind,
        payload: {
          target: { type, key, name },
          change,
          ...(note ? { note } : {}),
        },
      };
    }
    default:
      return { error: "kind" };
  }
}

/** Why an entry is inappropriate, as the app offers it. */
export const FLAG_REASONS = ["offensive", "spam", "personal", "other"];

/** The checked flag of an entry, or the field that is refused. */
export function validateFlag(
  id: unknown,
  reason: unknown,
): { id: string; reason: string } | { error: string } {
  if (
    typeof id !== "string" ||
    !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(id)
  ) return { error: "id" };
  if (typeof reason !== "string" || !FLAG_REASONS.includes(reason)) {
    return { error: "reason" };
  }
  return { id, reason };
}

/** A confirmed report as the app shows it. */
export type CommunityItem = {
  id: string;
  kind: ReportKind;
  payload: Record<string, unknown>;
  approvedAt: string;
};

/**
 * The approved reports still worth showing at [today]: events from today,
 * closures until their end (without one, for 60 days), all clubs.
 */
export function currentCommunity(
  rows: { id: string; kind: ReportKind; payload: Record<string, unknown>; decided_at: string }[],
  today: string,
): CommunityItem[] {
  return rows
    .filter((r) => {
      const p = r.payload;
      if (r.kind === "event") return typeof p.date === "string" && p.date >= today;
      if (r.kind === "roadwork") {
        return typeof p.until === "string"
          ? p.until >= today
          : r.decided_at.slice(0, 10) >= addDays(today, -60);
      }
      return true;
    })
    .map((r) => ({ id: r.id, kind: r.kind, payload: r.payload, approvedAt: r.decided_at }));
}

/** When "Wetter am Niederrhein" was last updated and will be next. */
export type NiederrheinStamp = { lastUpdate?: string; nextUpdate?: string };

/**
 * The update times on wetter-niederrhein.de (Hubert Reyers). Only these
 * two facts are read; the forecast text is his and stays on his page.
 */
export function parseNiederrheinStamp(html: string): NiederrheinStamp {
  const text = decodeEntities(html.replace(/&auml;/g, "ä").replace(/<[^>]+>/g, " "))
    .replace(/\s+/g, " ");
  const at = (label: string) => {
    const m = text.match(
      new RegExp(`${label} Aktualisierung : \\S+ (\\d{2})\\.(\\d{2})\\.(\\d{4}) / (\\d{1,2}):(\\d{2})`),
    );
    return m
      ? `${m[3]}-${m[2]}-${m[1]}T${m[4].padStart(2, "0")}:${m[5]}:00`
      : undefined;
  };
  const lastUpdate = at("Letzte");
  const nextUpdate = at("Nächste");
  return {
    ...(lastUpdate ? { lastUpdate } : {}),
    ...(nextUpdate ? { nextUpdate } : {}),
  };
}
