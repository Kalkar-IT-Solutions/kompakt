-- Kalkar Kompakt: items of the idea feed for Streuwerk that Streuwerk
-- acknowledged (supabase/functions/kalkar-kompakt/feed.ts). One row per
-- week item (`woche-2026-49`); an acknowledged item is not offered again.
-- Only the Edge Function reads and writes it, with the service role.

create table public.kompakt_feed_picks (
  item_id text primary key,
  ref text,
  revision integer not null default 1,
  picked_at timestamptz not null default now()
);

alter table public.kompakt_feed_picks enable row level security;
revoke all on public.kompakt_feed_picks from anon, authenticated;
