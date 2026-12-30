// Run with: node --test supabase/tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import {
  berlinDate,
  currentCommunity,
  currentWorks,
  parseBulletin,
  parseClubIcs,
  parseCouncilIcs,
  parseGazetteHtml,
  dutyDay,
  mergeReportedWorks,
  parseAutobahn,
  parseDatexDetours,
  parseDatexWorks,
  parseEfaDepartures,
  parseParishRss,
  parseNiederrheinStamp,
  parsePharmacyXml,
  parseRoadNewsRss,
  pemBlocks,
  validateFlag,
  validateReport,
} from "../functions/kalkar-kompakt/parse.ts";
import { LOCAL_WORKS } from "../functions/kalkar-kompakt/roads.ts";

const fixture = (name: string) =>
  readFileSync(new URL(`./fixtures/${name}`, import.meta.url), "utf8");

test("berlinDate is the day in Kalkar", () => {
  assert.equal(berlinDate(new Date("2026-10-26T23:30:00Z")), "2026-10-27");
});

test("council: upcoming meetings, wall-clock start, agenda link", () => {
  const events = parseCouncilIcs(
    fixture("ris.ics"),
    new Date("2026-10-26T18:00:00Z"),
  );
  assert.ok(events.length >= 5);
  assert.deepEqual(events[0], {
    title: "Haupt- und Finanzausschuss",
    kind: "council",
    start: "2026-11-05T18:00:00",
    place: "Ratssaal im Rathaus, Markt 20, 47546 Kalkar",
    url: events[0].url,
  });
  assert.match(events[0].url ?? "", /^https:\/\/ris\.kalkar\.de\/tops\//);
  assert.ok(events.every((e) => e.start >= "2026-10-26"));
  assert.equal(events.at(-1)?.title, "Rat der Stadt");
});

test("council: past meetings and broken entries are skipped", () => {
  const ics = [
    "BEGIN:VCALENDAR",
    "BEGIN:VEVENT",
    "DTSTART;TZID=Europe/Berlin:20261201T170000",
    "SUMMARY:Rat der\\, Stadt",
    "END:VEVENT",
    "BEGIN:VEVENT",
    "DTSTART;TZID=Europe/Berlin:20250101T170000",
    "SUMMARY:Alt",
    "END:VEVENT",
    "BEGIN:VEVENT",
    "SUMMARY:Ohne Datum",
    "END:VEVENT",
    "END:VCALENDAR",
  ].join("\r\n");
  assert.deepEqual(parseCouncilIcs(ics, new Date("2026-10-26T12:00:00Z")), [
    { title: "Rat der, Stadt", kind: "council", start: "2026-12-01T17:00:00" },
  ]);
});

test("gazette: issues newest first with date and page", () => {
  const issues = parseGazetteHtml(fixture("abi_termine.html"));
  assert.ok(issues.length >= 5);
  assert.deepEqual(issues[0], {
    title: "Amtsblatt, 17. Ausgabe 2026",
    date: "2026-10-13",
    url: "https://abi.kalkar.de/tops/?__=UGhVM0hpd2NXNFdFcExjZeN4C_RIotDxY1JGj6QggME",
  });
});

test("clubs: Grieth's feed, all-day dates and places cleaned", () => {
  const events = parseClubIcs(
    fixture("grieth.ics"),
    ["grieth"],
    new Date("2026-10-26T18:00:00Z"),
  );
  assert.ok(events.length >= 3);
  assert.ok(events.every((e) => e.ortsteile[0] === "grieth"));
  const start = events.find((e) => e.title.includes("Kartenvorverkauf"));
  assert.equal(start?.start, "2026-11-07");
  assert.equal(start?.allDay, true);
  assert.equal(start?.place, "Grieth am Rhein");
});

test("clubs: time zone blocks are not events", () => {
  const events = parseClubIcs(
    fixture("musikverein.ics"),
    ["kalkar"],
    new Date("2026-10-26T18:00:00Z"),
  );
  assert.ok(events.length >= 1);
  assert.ok(events.every((e) => e.title !== "" && e.start >= "2026-10-26"));
  assert.ok(events.some((e) => e.title === "Adventskonzert"));
});

test("clubs: UTC times become Kalkar wall clock", () => {
  const ics = [
    "BEGIN:VEVENT",
    "DTSTART:20261206T160000Z",
    "SUMMARY:Konzert",
    "END:VEVENT",
  ].join("\r\n");
  const [e] = parseClubIcs(ics, ["kalkar"], new Date("2026-10-26T12:00:00Z"));
  assert.equal(e.start, "2026-12-06T17:00:00");
});

test("parish: newest items first, title, day and link only", () => {
  const news = parseParishRss(fixture("parish_rss.xml"), 8);
  assert.equal(news.length, 8);
  // The feed starts with a pinned item; sorted, the newest comes first.
  assert.equal(news[0].date, "2026-10-24");
  assert.deepEqual(news.find((n) => n.date === "2026-10-22"), {
    title: "Sonntagsmesse in St. Lambertus bereits um 9.30 Uhr",
    date: "2026-10-22",
    url:
      "https://www.katholisch-kalkar.de/neuigkeiten-termine/aktuelles/detailseite/sonntagsmesse-in-st-lambertus-bereits-um-930-uhr",
  });
  for (let i = 1; i < news.length; i++) {
    assert.ok(news[i - 1].date >= news[i].date);
  }
});

test("parish: the current bulletin from the homepage", () => {
  assert.deepEqual(
    parseBulletin(fixture("parish_home.html"), "https://www.katholisch-kalkar.de/"),
    {
      url:
        "https://www.katholisch-kalkar.de/fileadmin/user_upload/pfarrei/Fotos/PDF/Gemeinde_Aktuell/2026/gemakt_22.10.2026.pdf",
      date: "2026-10-22",
    },
  );
  assert.equal(parseBulletin("<html></html>", "https://x/"), null);
});

test("autobahn: works near Kalkar, end from the text, past ones dropped", () => {
  const json = JSON.parse(fixture("autobahn_a3_roadworks.json"));
  const works = parseAutobahn(json, "roadworks", new Date("2026-10-27T10:00:00Z"), 25);
  assert.equal(works.length, 2);
  const emmerich = works.find((w) => w.title.startsWith("Emmerich-Ost"));
  assert.ok(emmerich);
  assert.equal(emmerich.road, "A3");
  assert.equal(emmerich.kind, "roadworks");
  assert.equal(emmerich.distanceKm, 12);
  assert.match(emmerich.start ?? "", /^2026-07-28T/);
  assert.equal(
    parseAutobahn(json, "roadworks", new Date("2031-01-01T00:00:00Z"), 25)
      .filter((w) => w.end).length,
    0,
  );
  assert.deepEqual(parseAutobahn({}, "closure", new Date(), 25), []);
});

test("autobahn: planned works say so", () => {
  const json = JSON.parse(fixture("autobahn_a57_roadworks.json"));
  const works = parseAutobahn(json, "roadworks", new Date("2026-10-27T10:00:00Z"), 25);
  assert.ok(works.length >= 1);
  assert.ok(works.every((w) => w.road === "A57" && w.distanceKm <= 25));
  assert.ok(works.some((w) => w.planned && w.end === "2026-11-23T00:00:00"));
});

test("straßen.nrw: works near Kalkar with their stretch, nearest first", () => {
  const now = new Date("2026-10-27T10:00:00Z");
  const detours = parseDatexDetours(fixture("strassen_nrw_umleitungen.xml"));
  const works = parseDatexWorks(fixture("strassen_nrw_arbeitsstellen.xml"), now, 15, detours);
  assert.deepEqual(works.map((w) => w.road), ["K12", "K43", "B9"]);
  const [k12, k43, b9] = works;
  assert.equal(k12.title, "Wisselerseestr. Kalkar grundhafte Fahrbahnsanierung");
  assert.equal(k12.kind, "roadworks");
  assert.equal(k12.start, "2026-10-12T07:00:00");
  assert.equal(k12.end, "2026-11-13T10:00:00");
  assert.equal(k12.source, "Straßen.NRW");
  assert.equal(k12.distanceKm, 2);
  assert.deepEqual(k12.line?.[0], [51.75607, 6.3009]);
  assert.ok((k12.line?.length ?? 0) > 10);
  assert.equal(k43.kind, "closure");
  assert.ok(k43.blocked);
  assert.equal(k43.detour, "K43, L362");
  assert.equal(
    k43.details,
    "Straßenausbau. Umleitung: Richtung Willich über Bedburg-Hau und Hau",
  );
  assert.ok(b9.planned && b9.kind === "closure");
  assert.equal(
    parseDatexWorks(fixture("strassen_nrw_arbeitsstellen.xml"), new Date("2028-01-01T00:00:00Z"), 15)
      .length,
    0,
  );
  assert.deepEqual(parseDatexWorks("", now, 15), []);
});

test("straßen.nrw: VIZ.NRW leaves motorways to the Autobahn GmbH", () => {
  const viz = fixture("strassen_nrw_viz.xml");
  // The Landesstraße's closure was on 20 October.
  const now = new Date("2026-10-20T10:00:00Z");
  assert.deepEqual(parseDatexWorks(viz, now, 15), []);
  // The other one is a Landesstraße in Kreis Lippe, 170 km away.
  const far = parseDatexWorks(viz, now, 500);
  assert.equal(far.length, 1);
  assert.equal(far[0].road, "L751");
  assert.equal(far[0].kind, "closure");
});

test("straßen.nrw: a report replaces the hand-kept entry for the same closure", () => {
  const now = new Date("2026-10-27T10:00:00Z");
  const reported = parseDatexWorks(fixture("strassen_nrw_arbeitsstellen.xml"), now, 15);
  const merged = mergeReportedWorks(LOCAL_WORKS, reported);
  assert.equal(merged.length, LOCAL_WORKS.length - 1 + reported.length);
  assert.ok(merged.some((w) => w.road === "Kalkar" && !w.source));
  const k12 = merged.filter((w) => w.road === "K12");
  assert.equal(k12.length, 1);
  assert.equal(k12[0].source, "Straßen.NRW");
  // The Kreis announced a full closure, the feed only works.
  assert.equal(k12[0].kind, "closure");
  assert.match(k12[0].details ?? "", /^Vollsperrung/);
  assert.deepEqual(k12[0].ortsteile, ["wissel"]);
  assert.ok(k12[0].line);
  // Kreis road numbers repeat: a K12 far away keeps the entry.
  const elsewhere = reported.map((w) => ({ ...w, distanceKm: w.distanceKm + 20 }));
  assert.equal(
    mergeReportedWorks(LOCAL_WORKS, elsewhere).filter((w) => w.road === "K12").length,
    2,
  );
});

test("pem: only the blocks, without openssl's bag attributes", () => {
  const pem = "-----BEGIN CERTIFICATE-----\nAAA=\n-----END CERTIFICATE-----";
  assert.equal(pemBlocks(`Bag Attributes\n    localKeyID: 01\n${pem}\n`), `${pem}\n`);
});

test("road news: only Kalkar's roads, recent, without tracking", () => {
  const items = parseRoadNewsRss(
    fixture("kkb_feed.xml"),
    new Date("2026-10-27T10:00:00Z"),
    120,
  );
  assert.deepEqual(items.map((i) => i.title), [
    "Kreis Kleve saniert die Straße „Zum Wisseler See“ in Kalkar",
  ]);
  assert.ok(!items[0].url.includes("utm_"));
  assert.equal(
    parseRoadNewsRss(fixture("kkb_feed.xml"), new Date("2027-12-01T00:00:00Z"), 120)
      .length,
    0,
  );
});

test("departures: wall-clock times, real-time, notices once", () => {
  const { departures, notices } = parseEfaDepartures(
    JSON.parse(fixture("efa_kalkar_markt.json")),
    8,
  );
  assert.equal(departures.length, 8);
  assert.deepEqual(departures[0], {
    line: "X32",
    destination: "Kleve Bahnhof",
    planned: "2026-10-27T06:10:00",
    estimated: "2026-10-27T06:10:00",
    platform: "2",
    cancelled: false,
  });
  assert.ok(notices.length >= 1);
  assert.equal(
    new Set(notices.map((n) => n.title)).size,
    notices.length,
  );
  assert.ok(notices.some((n) => n.title.includes("Altkalkarer")));
  assert.ok(notices.every((n) => !n.url || n.url.startsWith("https://")));
  assert.deepEqual(parseEfaDepartures({}, 8), { departures: [], notices: [] });
});

test("pharmacies: nearest first, with day and phone", () => {
  const list = parsePharmacyXml(fixture("aknr_notdienst.xml"));
  assert.equal(list.length, 3);
  assert.equal(list[0].name, "Apotheke Rhein-Waal");
  assert.equal(list[0].address, "Ludwig-Jahn-Straße 7-15, 47533 Kleve");
  assert.equal(list[0].day, "2026-10-27");
  assert.ok(list[0].distanceKm <= list[1].distanceKm);
  assert.deepEqual(parsePharmacyXml("<notdienstplan/>"), []);
});

test("duty day changes at 9:00 in Kalkar", () => {
  assert.equal(dutyDay(new Date("2026-10-27T07:30:00Z")), "2026-10-26");
  assert.equal(dutyDay(new Date("2026-10-27T08:30:00Z")), "2026-10-27");
  assert.equal(dutyDay(new Date("2026-10-26T23:30:00Z")), "2026-10-26");
});

test("hand-kept works drop out after their end", () => {
  const work = {
    road: "Kalkar", title: "X", kind: "closure" as const, planned: false,
    blocked: true, distanceKm: 0, end: "2026-11-20T00:00:00",
  };
  assert.equal(currentWorks([work], new Date("2026-11-19T12:00:00Z")).length, 1);
  assert.equal(currentWorks([work], new Date("2026-11-20T12:00:00Z")).length, 0);
});

test("reports: an event is trimmed and checked", () => {
  const ok = validateReport("event", {
    title: "  Martinszug   Hönnepel ",
    date: "2026-11-09",
    time: "17:45",
    ortsteil: "hoennepel",
    url: "https://example.org/martin",
    extra: "dropped",
  }, "2026-10-27");
  assert.deepEqual(ok, {
    kind: "event",
    payload: {
      title: "Martinszug Hönnepel",
      date: "2026-11-09",
      time: "17:45",
      ortsteil: "hoennepel",
      url: "https://example.org/martin",
    },
  });
  const refused = (payload: Record<string, unknown>) =>
    (validateReport("event", { title: "Fest", date: "2026-11-09", ...payload }, "2026-10-27") as
      { error?: string }).error;
  assert.equal(refused({ date: "2026-10-26" }), "date");
  assert.equal(refused({ date: "2026-02-30" }), "date");
  assert.equal(refused({ date: "2028-01-01" }), "date");
  assert.equal(refused({ title: "Ruf an: 0172 1234567" }), "title");
  assert.equal(refused({ title: "mail an a@b.de" }), "title");
  assert.equal(refused({ url: "http://example.org" }), "url");
  assert.equal(refused({ ortsteil: "kleve" }), "ortsteil");
  assert.equal(refused({ time: "25:00" }), "time");
});

test("reports: closures and clubs", () => {
  assert.deepEqual(
    validateReport("roadwork", { place: "Altkalkarer Straße", closed: true, until: "2027-03-07" }, "2026-10-27"),
    { kind: "roadwork", payload: { place: "Altkalkarer Straße", closed: true, until: "2027-03-07" } },
  );
  assert.deepEqual(
    validateReport("verein", { name: "SuS 1920 Grün-Weiß Kalkar e. V.", category: "Sport", ortsteil: "kalkar" }, "2026-10-27"),
    { kind: "verein", payload: { name: "SuS 1920 Grün-Weiß Kalkar e. V.", category: "Sport", ortsteil: "kalkar" } },
  );
  assert.equal((validateReport("verein", { name: "X e.V.", category: "Kegeln" }, "2026-10-27") as { error?: string }).error, "category");
  assert.equal((validateReport("poll", {}, "2026-10-27") as { error?: string }).error, "kind");
});

test("community: past events and old closures drop out", () => {
  const rows = [
    { id: "1", kind: "event" as const, payload: { date: "2026-10-26" }, decided_at: "2026-10-20T10:00:00Z" },
    { id: "2", kind: "event" as const, payload: { date: "2026-10-27" }, decided_at: "2026-10-20T10:00:00Z" },
    { id: "3", kind: "roadwork" as const, payload: {}, decided_at: "2026-08-01T10:00:00Z" },
    { id: "4", kind: "roadwork" as const, payload: { until: "2026-11-01" }, decided_at: "2026-08-01T10:00:00Z" },
    { id: "5", kind: "verein" as const, payload: {}, decided_at: "2025-01-01T10:00:00Z" },
  ];
  assert.deepEqual(currentCommunity(rows, "2026-10-27").map((i) => i.id), ["2", "4", "5"]);
});

test("flags: a known entry id and one of the reasons", () => {
  const id = "3f2b8c1e-0d4a-4c55-9a77-1b2c3d4e5f60";
  assert.deepEqual(validateFlag(id, "spam"), { id, reason: "spam" });
  assert.deepEqual(validateFlag("1", "spam"), { error: "id" });
  assert.deepEqual(validateFlag(undefined, "spam"), { error: "id" });
  assert.deepEqual(validateFlag(id, "boring"), { error: "reason" });
  assert.deepEqual(validateFlag(id, undefined), { error: "reason" });
});

test("reports: a farm shop with products, hours and address", () => {
  assert.deepEqual(
    validateReport("hofladen", {
      name: "Hofladen am Deich",
      kind: "automat",
      products: ["Eier", " Kartoffeln ", "", "Ruf 0172 1234567"],
      hoursText: "Mo–Sa 8–18 Uhr, So 10-12 14-18",
      address: "Deichstraße 12, 47546 Kalkar",
      ortsteil: "grieth",
    }, "2026-10-27"),
    {
      kind: "hofladen",
      payload: {
        name: "Hofladen am Deich",
        kind: "automat",
        products: ["Eier", "Kartoffeln"],
        hoursText: "Mo–Sa 8–18 Uhr, So 10-12 14-18",
        address: "Deichstraße 12, 47546 Kalkar",
        ortsteil: "grieth",
      },
    },
  );
  const refused = (payload: Record<string, unknown>) =>
    (validateReport("hofladen", { name: "Hof", products: ["Eier"], ...payload }, "2026-10-27") as
      { error?: string }).error;
  assert.equal(refused({ name: "Hof Sonne", products: [] }), "products");
  assert.equal(refused({ name: "Hof Sonne", kind: "kiosk" }), "kind");
  assert.equal(refused({ name: "Hof Sonne", hoursText: "siehe www.hof.de" }), "hoursText");
});

test("reports: a correction names its entry and what changed", () => {
  assert.deepEqual(
    validateReport("correction", {
      target: { type: "hofladen", key: "raadtshofladen", name: "Raadts Hofladen" },
      change: "changed",
      note: "Samstags jetzt bis 14 Uhr",
    }, "2026-10-27"),
    {
      kind: "correction",
      payload: {
        target: { type: "hofladen", key: "raadtshofladen", name: "Raadts Hofladen" },
        change: "changed",
        note: "Samstags jetzt bis 14 Uhr",
      },
    },
  );
  const refused = (payload: Record<string, unknown>) =>
    (validateReport("correction", {
      target: { type: "event", key: "Fest|2026-11-09T00:00:00.000", name: "Fest" },
      change: "inactive",
      ...payload,
    }, "2026-10-27") as { error?: string }).error;
  assert.equal(refused({}), undefined);
  assert.equal(refused({ change: "changed" }), "note");
  assert.equal(refused({ change: "moved" }), "change");
  assert.equal(refused({ target: { type: "poll", key: "x", name: "x" } }), "target");
  assert.equal(refused({ note: "siehe www.example.org" }), "note");
});

test("wetter-niederrhein: only the update times", () => {
  assert.deepEqual(parseNiederrheinStamp(fixture("wetter_niederrhein.html")), {
    lastUpdate: "2026-10-27T06:30:00",
    nextUpdate: "2026-10-27T13:30:00",
  });
  assert.deepEqual(parseNiederrheinStamp("<p>nichts</p>"), {});
});

test("reports: a place on the map can be reported as gone", () => {
  const r = validateReport("correction", {
    target: { type: "ort", key: "node/1234", name: "Deutsche Post" },
    change: "inactive",
  }, "2026-10-27");
  assert.equal("error" in r, false);
});
