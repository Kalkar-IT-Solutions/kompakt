// Kalkar Kompakt's small backend, as one Edge Function in the knx-monitor
// project (no tables; the secrets MOBILITHEK_CERT and MOBILITHEK_KEY hold the
// client certificate for Straßen.NRW's feeds):
//
//   /nina/dashboard/051540000000.json  NINA warnings, Kreis Kleve (CORS)
//   /dwd/pollen.json                   DWD pollen index (CORS)
//   /council.json                      council meetings from ris.kalkar.de
//   /gazette.json                      Amtsblatt issues from abi.kalkar.de
//   /club-events.json                  club calendars with an iCal feed
//   /parish-news.json                  news and bulletin of the Catholic parishes
//   /partners.json                     ad slots "Partner vor Ort" (partners.ts)
//   /roads.json                        works and closures near Kalkar, Kreis road news
//   /departures/<stop>.json            next buses of one Kalkar stop (VRR EFA)
//   /pharmacies.json                   pharmacies on duty nearest Kalkar (AKNR)
//   /reports, /community.json          reports by users (community.ts)
//   /wetter-niederrhein.json           update times of wetter-niederrhein.de
//   /feed/items, /feed/items/{id}/…    idea feed for Streuwerk (feed.ts)
//
// NINA and DWD send no CORS header, so the web build reads them through
// here; the two others turn town pages into JSON for every platform. Each
// answer is kept a while in the isolate, so the sources are not asked on
// every app start.

import { sectigoDvE36 } from "./certs.ts";
import { PARTNERS } from "./partners.ts";
import { LOCAL_WORKS } from "./roads.ts";
import { communityRoute } from "./community.ts";
import { feedRoute } from "./feed.ts";
import type { WeekEvent } from "./week.ts";
import {
  currentWorks,
  dutyDay,
  KALKAR,
  mergeReportedWorks,
  parseAutobahn,
  parseBulletin,
  parseClubIcs,
  parseCouncilIcs,
  parseDatexDetours,
  parseDatexWorks,
  parseEfaDepartures,
  parseGazetteHtml,
  parseParishRss,
  parseNiederrheinStamp,
  parsePharmacyXml,
  parseRoadNewsRss,
  pemBlocks,
} from "./parse.ts";

type Route = {
  upstream: string;
  ttlSeconds: number;
  /** Extra trust anchors for a server with an incomplete chain. */
  caCerts?: string[];
  /** Turns the upstream text into the JSON body; absent = pass through. */
  transform?: (text: string, now: Date) => unknown;
};

const CLUB_PATH = "/club-events.json";
const PARISH_PATH = "/parish-news.json";
const ROADS_PATH = "/roads.json";

const ROUTES: Record<string, Route> = {
  // Several feeds; answered by clubEvents(), upstream is only a label.
  [CLUB_PATH]: { upstream: "club feeds", ttlSeconds: 3600 },
  [PARISH_PATH]: { upstream: "katholisch-kalkar.de", ttlSeconds: 3 * 3600 },
  [ROADS_PATH]: { upstream: "autobahn + straßen.nrw + kkb", ttlSeconds: 900 },
  // District of Kleve; Kalkar is 05154024.
  "/nina/dashboard/051540000000.json": {
    upstream: "https://warnung.bund.de/api31/dashboard/051540000000.json",
    ttlSeconds: 60,
    caCerts: [sectigoDvE36],
  },
  "/dwd/pollen.json": {
    upstream:
      "https://opendata.dwd.de/climate_environment/health/alerts/s31fg.json",
    ttlSeconds: 3600,
  },
  "/council.json": {
    upstream: "https://ris.kalkar.de/termine/ics/SD.NET_RIM.ics",
    ttlSeconds: 3600,
    transform: (text, now) => ({
      source: "https://ris.kalkar.de/termine/ics/SD.NET_RIM.ics",
      fetchedAt: now.toISOString(),
      events: parseCouncilIcs(text, now),
    }),
  },
  // Hubert Reyers' forecast in words: only when it was updated, for the
  // link on the weather page. He updates twice a day.
  "/wetter-niederrhein.json": {
    upstream: "https://wetter-niederrhein.de/",
    ttlSeconds: 1800,
    transform: (text, now) => ({
      source: "https://wetter-niederrhein.de/",
      fetchedAt: now.toISOString(),
      ...parseNiederrheinStamp(text),
    }),
  },
  "/gazette.json": {
    upstream: "https://abi.kalkar.de/termine",
    ttlSeconds: 3600,
    transform: (text, now) => ({
      source: "https://abi.kalkar.de/termine",
      fetchedAt: now.toISOString(),
      issues: parseGazetteHtml(text),
    }),
  },
};

/** Clubs that publish an iCal feed, with the Ortsteile they belong to. */
const CLUB_FEEDS: { url: string; ortsteile: string[] }[] = [
  // Karnevalsgesellschaft, Shantychor and the other clubs of Grieth.
  { url: "https://grieth.eu/events.ics", ortsteile: ["grieth"] },
  { url: "https://musikverein-kalkar.de/events/?ical=1", ortsteile: ["kalkar"] },
  {
    url:
      "https://www.schuetzenhoennepel.de/?post_type=tribe_events&ical=1&eventDisplay=list",
    ortsteile: ["hoennepel"],
  },
];

const AGENT = { "User-Agent": "Kalkar Kompakt (kalkar-it.de/kompakt)" };

/** All club feeds; one that fails is left out instead of failing all. */
async function clubEvents(now: Date): Promise<string> {
  const lists = await Promise.all(
    CLUB_FEEDS.map(async (feed) => {
      try {
        const response = await fetch(feed.url, { headers: AGENT });
        if (!response.ok) return [];
        return parseClubIcs(await response.text(), feed.ortsteile, now);
      } catch (error) {
        console.error(feed.url, error);
        return [];
      }
    }),
  );
  return JSON.stringify({
    sources: CLUB_FEEDS.map((f) => f.url),
    fetchedAt: now.toISOString(),
    events: lists.flat().sort((a, b) => a.start.localeCompare(b.start)),
  });
}

const PARISH = "https://www.katholisch-kalkar.de/";

/**
 * The parishes' newest items and the current bulletin. Two requests at
 * most every three hours; their robots.txt asks for 5 s between requests.
 */
async function parishNews(now: Date): Promise<string> {
  const rss = await fetch(`${PARISH}rss/`, { headers: AGENT });
  if (!rss.ok) throw new Error(`rss ${rss.status}`);
  const news = parseParishRss(await rss.text(), 8);
  await new Promise((resolve) => setTimeout(resolve, 5000));
  const home = await fetch(PARISH, { headers: AGENT });
  const bulletin = home.ok ? parseBulletin(await home.text(), PARISH) : null;
  return JSON.stringify({
    source: PARISH,
    fetchedAt: now.toISOString(),
    news,
    ...(bulletin ? { bulletin } : {}),
  });
}

const AUTOBAHN = "https://verkehr.autobahn.de/o/autobahn";
const ROAD_NEWS = "https://kkb.gmbh/feed/";
const MOBILITHEK = "https://mobilithek.info:8443/mobilithek/api/v1.0/subscription";
// Kalkar IT Solutions' subscriptions (pull, DATEX II v2, DL-DE Zero 2.0).
const NRW_WORKS = "1051825455908175872"; // Arbeitsstellen im nachgeordneten Netz
const NRW_DETOURS = "1051825634950402048"; // Umleitungen
const NRW_VIZ = "1051825727321559040"; // VIZ.NRW Verkehrsinformationen

let mobilithekClient: Deno.HttpClient | null | undefined;

/** The client with the organisation's certificate, null without the secrets. */
function mobilithek(): Deno.HttpClient | null {
  if (mobilithekClient === undefined) {
    const cert = Deno.env.get("MOBILITHEK_CERT");
    const key = Deno.env.get("MOBILITHEK_KEY");
    mobilithekClient = cert && key
      ? Deno.createHttpClient({ cert: pemBlocks(cert), key: pemBlocks(key) })
      : null;
  }
  return mobilithekClient;
}

/** One Straßen.NRW feed from the Mobilithek, "" if it fails. */
async function pullNrw(subscription: string): Promise<string> {
  const client = mobilithek();
  if (!client) return "";
  try {
    const r = await fetch(
      `${MOBILITHEK}/${subscription}/clientPullService?subscriptionID=${subscription}`,
      { headers: AGENT, client },
    );
    if (r.ok) return await r.text();
    console.error("mobilithek", subscription, r.status);
  } catch (error) {
    console.error("mobilithek", subscription, error);
  }
  return "";
}

/**
 * Works and closures within 15 km on Bundes-, Landes- and Kreisstraßen
 * (Straßen.NRW via the Mobilithek, with their stretch), closures in Kalkar
 * kept by hand (roads.ts; one drops out when Straßen.NRW reports it),
 * works and closures on the A3 and A57 within 25 km (Autobahn GmbH, no
 * key), and the Kreis Kleve's construction company's news about roads in
 * Kalkar (titles and links only). A source that fails is left out.
 */
async function roads(now: Date): Promise<string> {
  const nrw = Promise.all([NRW_WORKS, NRW_DETOURS, NRW_VIZ].map(pullNrw))
    .then(([works, detours, viz]) => {
      const routes = parseDatexDetours(detours);
      const reported = [
        ...parseDatexWorks(works, now, 15, routes),
        ...parseDatexWorks(viz, now, 15, routes),
      ];
      // VIZ.NRW repeats some of the works feed's entries.
      const seen = new Set<string>();
      return reported.filter((w) => {
        const key = `${w.road}|${w.start?.slice(0, 10)}|${w.end?.slice(0, 10)}`;
        return !seen.has(key) && !!seen.add(key);
      });
    })
    .catch((error) => {
      console.error("straßen.nrw", error);
      return [];
    });
  const motorway = await Promise.all(
    ["A3", "A57"].flatMap((road) =>
      (["roadworks", "closure"] as const).map(async (kind) => {
        try {
          const r = await fetch(`${AUTOBAHN}/${road}/services/${kind}`, {
            headers: AGENT,
          });
          return r.ok ? parseAutobahn(await r.json(), kind, now, 25) : [];
        } catch (error) {
          console.error(road, kind, error);
          return [];
        }
      })
    ),
  );
  let news: unknown[] = [];
  try {
    const r = await fetch(ROAD_NEWS, { headers: AGENT });
    if (r.ok) news = parseRoadNewsRss(await r.text(), now, 120);
  } catch (error) {
    console.error(ROAD_NEWS, error);
  }
  const known = new Set(LOCAL_WORKS.map((w) => w.url));
  news = news.filter((n) => !known.has((n as { url: string }).url));
  const reported = await nrw;
  return JSON.stringify({
    sources: [AUTOBAHN, ...(reported.length ? ["https://mobilithek.info"] : []), ROAD_NEWS],
    fetchedAt: now.toISOString(),
    works: [
      ...mergeReportedWorks(currentWorks(LOCAL_WORKS, now), reported),
      ...motorway.flat(),
    ].sort((a, b) => a.distanceKm - b.distanceKm),
    news,
  });
}

/** The stops the app asks for, one per Ortsteil; nothing else is passed on. */
const STOPS = new Set([
  "de:05154:35649", // Kalkar, Markt
  "de:05154:35646", // Altkalkarer Str.
  "de:05154:35662", // Appeldorn Markt
  "de:05154:35916", // Köstershof (Emmericher Eyland)
  "de:05154:35929", // Grieth
  "de:05154:35643", // Hanselaer
  "de:05154:35645", // Hönnepel
  "de:05154:35650", // Kehrum
  "de:05154:35927", // Hochstraße (Neulouisendorf)
  "de:05154:35653", // Niedermörmter Kirche
  "de:05154:35920", // Wissel Grundschule
  "de:05154:35918", // Lockenhof (Wisselward)
  "de:05154:37332", // Fachmarktzentrum (replaces Markt during works)
]);

const EFA = "https://openservice.vrr.de/openservice/XML_DM_REQUEST";

/**
 * The next departures of [stop], asked when someone opens the page (VRR's
 * terms allow live queries only, no bulk download) and kept a minute.
 */
async function departures(stop: string, now: Date): Promise<string> {
  const url = new URL(EFA);
  for (const [k, v] of Object.entries({
    outputFormat: "rapidJSON",
    version: "10.4.18.18",
    type_dm: "any",
    name_dm: stop,
    mode: "direct",
    useRealtime: "1",
    limit: "12",
  })) url.searchParams.set(k, v);
  const r = await fetch(url, { headers: AGENT });
  if (!r.ok) throw new Error(`efa ${r.status}`);
  return JSON.stringify({
    source: "https://www.vrr.de/",
    stop,
    fetchedAt: now.toISOString(),
    ...parseEfaDepartures(await r.json(), 8),
  });
}

const AKNR = "https://www.aknr.de/notdienst/exporte/xml.php";

/**
 * The three pharmacies on duty nearest Kalkar, from the Apothekerkammer
 * Nordrhein's export (offered for embedding on other sites). A duty runs
 * from 9:00 to 9:00, so the day is the one whose duty runs now.
 */
async function pharmacies(day: string, now: Date): Promise<string> {
  const url = `${AKNR}?m=koord&w=${KALKAR.lat};${KALKAR.lon}&z=${day};${day}&a=3&c=utf8`;
  const r = await fetch(url, { headers: AGENT });
  if (!r.ok) throw new Error(`aknr ${r.status}`);
  return JSON.stringify({
    source: "https://www.aknr.de/notdienst",
    fetchedAt: now.toISOString(),
    day,
    pharmacies: parsePharmacyXml(await r.text()),
  });
}

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Accept, Content-Type",
};

const cache = new Map<string, { body: string; expires: number }>();

async function answer(path: string, route: Route): Promise<string> {
  const hit = cache.get(path);
  if (hit && hit.expires > Date.now()) return hit.body;
  if (path === CLUB_PATH || path === PARISH_PATH || path === ROADS_PATH) {
    const body = path === CLUB_PATH
      ? await clubEvents(new Date())
      : path === PARISH_PATH
      ? await parishNews(new Date())
      : await roads(new Date());
    cache.set(path, { body, expires: Date.now() + route.ttlSeconds * 1000 });
    return body;
  }
  const client = route.caCerts
    ? Deno.createHttpClient({ caCerts: route.caCerts })
    : undefined;
  const upstream = await fetch(route.upstream, {
    headers: AGENT,
    ...(client ? { client } : {}),
  });
  if (!upstream.ok) throw new Error(`upstream ${upstream.status}`);
  const text = await upstream.text();
  const body = route.transform
    ? JSON.stringify(route.transform(text, new Date()))
    : text;
  cache.set(path, { body, expires: Date.now() + route.ttlSeconds * 1000 });
  return body;
}

const SNAPSHOT = "https://kalkar-it.de/kompakt/app/data/events.json";

/**
 * The events the app shows, for the idea feed: the published snapshot of
 * kalkar.de's calendar, the council meetings live (they replace the
 * snapshot's), the club calendars. A source that fails is left out.
 */
async function feedEvents(): Promise<WeekEvent[]> {
  const read = (path: string) =>
    answer(path, ROUTES[path]).then((body) => JSON.parse(body).events as WeekEvent[])
      .catch((error) => {
        console.error(path, error);
        return null;
      });
  const snapshot = fetch(SNAPSHOT, { headers: AGENT })
    .then((r) => (r.ok ? r.json() : { events: [] }))
    .then((d) => (d.events ?? []) as (WeekEvent & { kind?: string })[])
    .catch((error) => {
      console.error(SNAPSHOT, error);
      return [];
    });
  const [file, council, clubs] = await Promise.all([
    snapshot,
    read("/council.json"),
    read(CLUB_PATH),
  ]);
  return [
    ...file.filter((e) => council === null || e.kind !== "council"),
    ...(council ?? []),
    ...(clubs ?? []),
  ];
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS });
  }
  // The path arrives with the function's name in front.
  const path = new URL(request.url).pathname.replace(/^.*?\/kalkar-kompakt/, "");
  const feed = feedRoute(request, path, feedEvents);
  if (feed) {
    try {
      const reply = await feed;
      return new Response(JSON.stringify(reply.body), {
        status: reply.status,
        headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
      });
    } catch (error) {
      console.error(path, error);
      return new Response(
        JSON.stringify({ error: { code: "server", message: "Serverfehler" } }),
        { status: 500, headers: { "Content-Type": "application/json; charset=utf-8" } },
      );
    }
  }
  const community = communityRoute(request, path);
  if (community) {
    try {
      const reply = await community;
      return new Response(JSON.stringify(reply.body), {
        status: reply.status,
        headers: {
          ...CORS,
          "Content-Type": "application/json; charset=utf-8",
          "Cache-Control": reply.maxAge
            ? `public, max-age=${reply.maxAge}`
            : "no-store",
        },
      });
    } catch (error) {
      console.error(path, error);
      return new Response("Server error", { status: 500, headers: CORS });
    }
  }
  if (request.method !== "GET") {
    return new Response("Method not allowed", { status: 405, headers: CORS });
  }
  if (path === "/partners.json") {
    return new Response(JSON.stringify(PARTNERS), {
      headers: {
        ...CORS,
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": "public, max-age=600",
      },
    });
  }
  if (path === "/pharmacies.json") {
    const now = new Date();
    const key = `${path}:${dutyDay(now)}`;
    try {
      const hit = cache.get(key);
      let body = hit && hit.expires > Date.now() ? hit.body : null;
      if (body === null) {
        body = await pharmacies(dutyDay(now), now);
        cache.set(key, { body, expires: Date.now() + 1800_000 });
      }
      return new Response(body, {
        headers: {
          ...CORS,
          "Content-Type": "application/json; charset=utf-8",
          "Cache-Control": "public, max-age=600",
        },
      });
    } catch (error) {
      console.error(path, error);
      return new Response("Upstream unreachable", { status: 502, headers: CORS });
    }
  }
  const stop = path.match(/^\/departures\/(de:05154:\d{5})\.json$/)?.[1];
  if (stop && STOPS.has(stop)) {
    try {
      const hit = cache.get(path);
      let body = hit && hit.expires > Date.now() ? hit.body : null;
      if (body === null) {
        body = await departures(stop, new Date());
        cache.set(path, { body, expires: Date.now() + 60_000 });
      }
      return new Response(body, {
        headers: {
          ...CORS,
          "Content-Type": "application/json; charset=utf-8",
          "Cache-Control": "public, max-age=60",
        },
      });
    } catch (error) {
      console.error(path, error);
      return new Response("Upstream unreachable", { status: 502, headers: CORS });
    }
  }
  const route = ROUTES[path];
  if (!route) return new Response("Not found", { status: 404, headers: CORS });
  try {
    return new Response(await answer(path, route), {
      headers: {
        ...CORS,
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": `public, max-age=${Math.min(route.ttlSeconds, 600)}`,
      },
    });
  } catch (error) {
    console.error(path, error);
    return new Response("Upstream unreachable", { status: 502, headers: CORS });
  }
});
