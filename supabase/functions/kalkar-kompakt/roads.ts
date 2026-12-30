// Closures in Kalkar itself, kept by hand: Straßen.NRW (Mobilithek) reports
// Bundes-, Landes- and Kreisstraßen, not the town's own roads. An entry
// drops out after its end, or when Straßen.NRW reports the same road at the
// same time (mergeReportedWorks in parse.ts). Each entry names its source.
// Distances from the market square.

import type { RoadWork } from "./parse.ts";

/** With the Ortsteile they cut through, for the start page's hint. */
export const LOCAL_WORKS: (RoadWork & { url: string; ortsteile: string[] })[] = [
  {
    road: "Kalkar",
    title: "Altkalkarer Straße (Altkalkarer Tor)",
    kind: "closure",
    start: "2026-10-05T00:00:00",
    // "bis Ende Februar/Anfang März", depending on the winter.
    end: "2027-03-07T00:00:00",
    planned: false,
    blocked: true,
    details:
      "Gesperrt für Autos; zu Fuß und mit dem Rad frei. Markt über die Grabenstraße. Bushaltestellen Markt und Altkalkarer Straße verlegt zum Fachmarktzentrum an der Bahnhofstraße.",
    distanceKm: 0,
    ortsteile: ["kalkar", "altkalkar"],
    url: "https://www.kalkar.de/aktuelles/baubeginn-am-altkalkarer-tor",
  },
  {
    road: "K12",
    title: "Zum Wisseler See, Wissel",
    kind: "closure",
    start: "2026-10-12T00:00:00",
    // "bis Mitte November".
    end: "2026-11-20T00:00:00",
    planned: false,
    blocked: true,
    details: "Vollsperrung; Umleitung über Rheinstraße (L41) und Berk'sche Straße (L18).",
    distanceKm: 4,
    ortsteile: ["wissel"],
    url: "https://kkb.gmbh/kreis-kleve-saniert-die-strasse-zum-wisseler-see-in-kalkar/",
  },
];
