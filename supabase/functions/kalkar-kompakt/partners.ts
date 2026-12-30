// Partner vor Ort: the ad slots of Kalkar Kompakt. Edit this list and
// deploy the function; the apps pick it up without a release.
//
// Every slot is labelled "Anzeige" in the app. A partner has a name, one
// sentence (German, English optional), one link, and may be limited to
// Ortsteile (ids as in assets/seed/ortsteile.json) and to dates.
//
// slots: home (off by default), weather, waste, events, info.

export type Partner = {
  id: string;
  name: string;
  text: string;
  textEn?: string;
  url: string;
  slots: string[];
  ortsteile?: string[];
  from?: string; // YYYY-MM-DD
  until?: string; // YYYY-MM-DD
};

export const PARTNERS = {
  // Where a free slot points ("Ihr Betrieb hier?").
  contact: "mailto:hi@kalkar-it.de?subject=Partner%20vor%20Ort%20%E2%80%93%20Kalkar%20Kompakt",
  // Free slots show the invitation on these pages only.
  vacancySlots: ["weather", "waste", "events", "info"],
  partners: [] as Partner[],
};
