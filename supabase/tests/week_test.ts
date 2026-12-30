// Run with: node --test supabase/tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  eventLine,
  shortDay,
  weekAt,
  weekEvents,
  weekTitle,
} from "../functions/kalkar-kompakt/week.ts";

test("week: from Monday 06:00 in Kalkar, ISO week id", () => {
  // Wednesday 2 Dec 2026.
  const week = weekAt(new Date("2026-12-02T12:00:00Z"));
  assert.deepEqual(week, {
    id: "woche-2026-49",
    monday: "2026-11-30",
    sunday: "2026-12-06",
    notBefore: "2026-11-30T05:00:00.000Z",
  });
  // Monday 05:59 in Kalkar is still the last week, 06:00 the new one.
  assert.equal(weekAt(new Date("2026-11-30T04:59:00Z")).id, "woche-2026-48");
  assert.equal(weekAt(new Date("2026-11-30T05:00:00Z")).id, "woche-2026-49");
  // 23:30 UTC on Sunday is Monday 00:30 in Kalkar, still before 06:00.
  assert.equal(weekAt(new Date("2026-12-06T23:30:00Z")).id, "woche-2026-49");
});

test("week: summer time and the turn of the year", () => {
  assert.equal(weekAt(new Date("2026-06-15T04:00:00Z")).notBefore, "2026-06-15T04:00:00.000Z");
  // 1 Jan 2027 is a Friday: ISO week 53 of 2026.
  const w = weekAt(new Date("2027-01-01T10:00:00Z"));
  assert.equal(w.id, "woche-2026-53");
  assert.equal(w.monday, "2026-12-28");
  assert.equal(weekAt(new Date("2027-01-04T06:00:00Z")).id, "woche-2027-01");
});

test("week: title and lines", () => {
  assert.equal(shortDay("2026-12-01"), "Di 1.12.");
  assert.equal(weekTitle(weekAt(new Date("2026-12-02T12:00:00Z"))), "Kalkar diese Woche, Mo 30.11.–So 6.12.");
  assert.equal(
    eventLine({ title: "Ratssitzung", start: "2026-12-01T18:00:00", place: "Rathaus" }),
    "Di 1.12., 18 Uhr: Ratssitzung, Rathaus",
  );
  assert.equal(eventLine({ title: "Konzert", start: "2026-12-04T19:30:00" }), "Fr 4.12., 19.30 Uhr: Konzert");
  assert.equal(
    eventLine({ title: "Markt", start: "2026-12-05", allDay: true, place: "Marktplatz" }),
    "Sa 5.12.: Markt, Marktplatz",
  );
});

test("week: only this week's events in Kalkar, once each, at most 12", () => {
  const week = weekAt(new Date("2026-12-02T12:00:00Z"));
  const events = [
    { title: "Später", start: "2026-12-07T10:00:00" },
    { title: "Moyland", start: "2026-12-02T10:00:00", ortsteile: ["umgebung"] },
    { title: "Vorher", start: "2026-11-29T10:00:00" },
    { title: "Konzert", start: "2026-12-04T19:30:00", ortsteile: ["kalkar"] },
    { title: "konzert ", start: "2026-12-04T19:30:00" },
    { title: "Rat", start: "2026-12-01T18:00:00" },
  ];
  assert.deepEqual(weekEvents(events, week).map((e) => e.title), ["Rat", "Konzert"]);
  const many = Array.from({ length: 20 }, (_, i) => ({ title: `T${i}`, start: "2026-12-03" }));
  assert.equal(weekEvents(many, week).length, 12);
});
