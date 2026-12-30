// The weekly item of the idea feed for Streuwerk (feed.ts): which week is
// on offer and how its events read. Pure, like parse.ts, so the Node tests
// run it too.

/** An event as the app's snapshot and the live routes give it. */
export type WeekEvent = {
  title: string;
  start: string;
  allDay?: boolean;
  place?: string;
  ortsteile?: string[];
};

export type Week = {
  /** `woche-2026-49`: ISO week-year and week. */
  id: string;
  monday: string;
  sunday: string;
  /** Monday 06:00 in Kalkar as UTC. */
  notBefore: string;
};

const DAY = 86400000;
const WEEKDAYS = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"];

const berlinClock = new Intl.DateTimeFormat("sv-SE", {
  timeZone: "Europe/Berlin",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  hourCycle: "h23",
});

/** `YYYY-MM-DD` as midnight UTC, for day arithmetic. */
const dayValue = (day: string) => Date.parse(`${day}T00:00:00Z`);
const dayString = (value: number) => new Date(value).toISOString().slice(0, 10);

/** The UTC instant of [day] at [hour]:00 on Kalkar's wall clock. */
function berlinInstant(day: string, hour: number): Date {
  const guess = dayValue(day) + hour * 3600000;
  const shown = berlinClock.format(new Date(guess)).replace(" ", "T");
  const offset = Date.parse(`${shown}:00Z`) - guess;
  return new Date(guess - offset);
}

/**
 * The week on offer at [now]: from Monday 06:00 in Kalkar until the next
 * Monday 06:00. Before 06:00 on a Monday the last week is still on.
 */
export function weekAt(now: Date): Week {
  const [day, time] = berlinClock.format(now).split(" ");
  const value = dayValue(day);
  const weekday = (new Date(value).getUTCDay() + 6) % 7; // Monday = 0
  let monday = value - weekday * DAY;
  if (weekday === 0 && Number(time.slice(0, 2)) < 6) monday -= 7 * DAY;
  const thursday = new Date(monday + 3 * DAY);
  const year = thursday.getUTCFullYear();
  const week = Math.floor((thursday.getTime() - Date.UTC(year, 0, 1)) / DAY / 7) + 1;
  const mondayDay = dayString(monday);
  return {
    id: `woche-${year}-${String(week).padStart(2, "0")}`,
    monday: mondayDay,
    sunday: dayString(monday + 6 * DAY),
    notBefore: berlinInstant(mondayDay, 6).toISOString(),
  };
}

/** `2026-12-01` → `Di 1.12.` */
export function shortDay(day: string): string {
  const date = new Date(dayValue(day));
  return `${WEEKDAYS[date.getUTCDay()]} ${date.getUTCDate()}.${date.getUTCMonth() + 1}.`;
}

/** `Kalkar diese Woche, Mo 30.11.–So 6.12.` */
export function weekTitle(week: Week): string {
  return `Kalkar diese Woche, ${shortDay(week.monday)}–${shortDay(week.sunday)}`;
}

/** `Di 1.12., 18 Uhr: Titel, Ort`; all-day events without the time. */
export function eventLine(e: WeekEvent): string {
  const time = e.allDay || e.start.length < 16 ? null : e.start.slice(11, 16);
  const clock = time === null
    ? ""
    : time.endsWith(":00")
    ? `, ${Number(time.slice(0, 2))} Uhr`
    : `, ${Number(time.slice(0, 2))}.${time.slice(3)} Uhr`;
  const place = e.place?.trim() ? `, ${e.place.trim()}` : "";
  return `${shortDay(e.start.slice(0, 10))}${clock}: ${e.title.trim()}${place}`;
}

/**
 * The week's events in Kalkar, earliest first: starting between Monday
 * and Sunday, none outside Kalkar (`umgebung`), each day and title once,
 * at most [limit].
 */
export function weekEvents(events: WeekEvent[], week: Week, limit = 12): WeekEvent[] {
  const seen = new Set<string>();
  return events
    .filter((e) => {
      const day = e.start?.slice(0, 10) ?? "";
      return day >= week.monday && day <= week.sunday &&
        !(e.ortsteile ?? []).includes("umgebung");
    })
    .sort((a, b) => a.start.localeCompare(b.start))
    .filter((e) => {
      const key = `${e.start.slice(0, 10)}|${e.title.trim().toLowerCase()}`;
      return !seen.has(key) && !!seen.add(key);
    })
    .slice(0, limit);
}
