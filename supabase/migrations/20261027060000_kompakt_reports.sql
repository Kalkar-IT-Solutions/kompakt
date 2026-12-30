-- Kalkar Kompakt: reports by users (events, road closures, clubs) that
-- other users confirm before they show. Only the Edge Function
-- kalkar-kompakt reads and writes these tables, with the service role;
-- RLS is on and there are no policies, so the anon key sees nothing.
--
-- Who: `voter` and `reporter` are SHA-256 hashes of a random id the app
-- makes on first use; `origin` is a hash of the IP address with a salt
-- that changes every day, so it cannot follow anyone across days.

create table public.kompakt_reports (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('event', 'roadwork', 'verein')),
  payload jsonb not null,
  reporter text not null,
  origin text not null,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'removed')),
  yes integer not null default 0,
  no integer not null default 0,
  created_at timestamptz not null default now(),
  decided_at timestamptz
);

create index kompakt_reports_status on public.kompakt_reports (status, kind);
create index kompakt_reports_reporter on public.kompakt_reports (reporter, created_at);
create index kompakt_reports_origin on public.kompakt_reports (origin, created_at);

create table public.kompakt_votes (
  report_id uuid not null references public.kompakt_reports (id) on delete cascade,
  voter text not null,
  origin text not null,
  confirms boolean not null,
  created_at timestamptz not null default now(),
  primary key (report_id, voter)
);

alter table public.kompakt_reports enable row level security;
alter table public.kompakt_votes enable row level security;
revoke all on public.kompakt_reports, public.kompakt_votes from anon, authenticated;

-- Records one vote and decides: 3 confirmations from different origins
-- and no rejection approve, 2 rejections reject. The reporter cannot vote,
-- nor anyone twice. Returns the report's status after the vote.
create function public.kompakt_vote(
  p_report uuid,
  p_voter text,
  p_origin text,
  p_confirms boolean
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.kompakt_reports;
  yes_count integer;
  no_count integer;
begin
  select * into r from public.kompakt_reports where id = p_report for update;
  if not found or r.status <> 'pending' then
    return coalesce(r.status, 'missing');
  end if;
  if r.reporter = p_voter or r.origin = p_origin then
    return 'own';
  end if;
  insert into public.kompakt_votes (report_id, voter, origin, confirms)
  values (p_report, p_voter, p_origin, p_confirms)
  on conflict do nothing;
  select count(distinct origin) filter (where confirms),
         count(distinct origin) filter (where not confirms)
    into yes_count, no_count
    from public.kompakt_votes where report_id = p_report;
  update public.kompakt_reports
     set yes = yes_count,
         no = no_count,
         status = case
           when no_count >= 2 then 'rejected'
           when yes_count >= 3 and no_count = 0 then 'approved'
           else 'pending' end,
         decided_at = case
           when no_count >= 2 or (yes_count >= 3 and no_count = 0) then now()
           end
   where id = p_report
  returning status into r.status;
  return r.status;
end;
$$;

-- A random pending report of [p_kinds] from the last 30 days that
-- p_voter did not send and has not voted on.
create function public.kompakt_next_review(p_voter text, p_kinds text[])
returns setof public.kompakt_reports
language sql
security definer
set search_path = ''
as $$
  select r.* from public.kompakt_reports r
   where r.status = 'pending'
     and r.kind = any (p_kinds)
     and r.created_at > now() - interval '30 days'
     and r.reporter <> p_voter
     and not exists (
       select 1 from public.kompakt_votes v
        where v.report_id = r.id and v.voter = p_voter
     )
   order by random()
   limit 1;
$$;

revoke all on function public.kompakt_vote(uuid, text, text, boolean) from public, anon, authenticated;
revoke all on function public.kompakt_next_review(text, text[]) from public, anon, authenticated;
grant execute on function public.kompakt_vote(uuid, text, text, boolean) to service_role;
grant execute on function public.kompakt_next_review(text, text[]) to service_role;
