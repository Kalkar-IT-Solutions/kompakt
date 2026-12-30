-- Corrections of known entries (gone or changed) are reports too.
alter table public.kompakt_reports drop constraint kompakt_reports_kind_check;
alter table public.kompakt_reports add constraint kompakt_reports_kind_check
  check (kind in ('event', 'roadwork', 'verein', 'hofladen', 'correction'));
