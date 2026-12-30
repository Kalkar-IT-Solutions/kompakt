-- Users can report an entry of another user as inappropriate. Two reports
-- from different addresses take it out ("held") until the operator has
-- looked at it: kompakt_clear_flags puts it back, status 'removed' keeps
-- it out (docs/betrieb.md). `flagger` and `origin` are hashes like
-- `voter` and `origin` in kompakt_votes.

alter table public.kompakt_reports drop constraint kompakt_reports_status_check;
alter table public.kompakt_reports add constraint kompakt_reports_status_check
  check (status in ('pending', 'approved', 'rejected', 'removed', 'held'));

-- When the operator last found the entry to be fine; older flags no
-- longer count.
alter table public.kompakt_reports add column cleared_at timestamptz;

create table public.kompakt_flags (
  report_id uuid not null references public.kompakt_reports (id) on delete cascade,
  flagger text not null,
  origin text not null,
  reason text not null check (reason in ('offensive', 'spam', 'personal', 'other')),
  created_at timestamptz not null default now(),
  primary key (report_id, flagger)
);

create index kompakt_flags_flagger on public.kompakt_flags (flagger, created_at);
create index kompakt_flags_origin on public.kompakt_flags (origin, created_at);

alter table public.kompakt_flags enable row level security;
revoke all on public.kompakt_flags from anon, authenticated;

-- Records one flag per device and holds the entry at two different
-- origins. Returns the entry's status afterwards.
create function public.kompakt_flag(
  p_report uuid,
  p_flagger text,
  p_origin text,
  p_reason text
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.kompakt_reports;
  origins integer;
begin
  select * into r from public.kompakt_reports where id = p_report for update;
  if not found then
    return 'missing';
  end if;
  if r.status not in ('pending', 'approved') then
    return r.status;
  end if;
  insert into public.kompakt_flags (report_id, flagger, origin, reason)
  values (p_report, p_flagger, p_origin, p_reason)
  on conflict do nothing;
  select count(distinct origin) into origins
    from public.kompakt_flags
   where report_id = p_report
     and (r.cleared_at is null or created_at > r.cleared_at);
  if origins >= 2 then
    update public.kompakt_reports set status = 'held' where id = p_report;
    return 'held';
  end if;
  return r.status;
end;
$$;

-- The operator found the entry to be fine: back to where it was before
-- (decided_at tells a confirmed entry from a waiting one).
create function public.kompakt_clear_flags(p_report uuid) returns text
language sql
security definer
set search_path = ''
as $$
  update public.kompakt_reports
     set cleared_at = now(),
         status = case
           when status <> 'held' then status
           when decided_at is null then 'pending'
           else 'approved' end
   where id = p_report
  returning status;
$$;

-- As before, but never asks a device about an entry it has flagged.
create or replace function public.kompakt_next_review(p_voter text, p_kinds text[])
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
     and not exists (
       select 1 from public.kompakt_flags f
        where f.report_id = r.id and f.flagger = p_voter
     )
   order by random()
   limit 1;
$$;

revoke all on function public.kompakt_flag(uuid, text, text, text) from public, anon, authenticated;
revoke all on function public.kompakt_clear_flags(uuid) from public, anon, authenticated;
grant execute on function public.kompakt_flag(uuid, text, text, text) to service_role;
grant execute on function public.kompakt_clear_flags(uuid) to service_role;
