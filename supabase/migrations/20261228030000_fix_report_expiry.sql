-- Align report lifetimes with the app (R3-RoadWatch-UI-Prototype-v3, CFG.ttlMs):
--   police = 30 minutes, hazard = 60 minutes, camera = never expires (static record).
-- A camera report has expires_at = NULL. The table is empty at the time of writing.

alter table public.reports alter column expires_at drop not null;

-- Only camera reports may lack an expiry, and they must.
alter table public.reports add constraint reports_expiry_matches_category
  check ((category = 'camera') = (expires_at is null));

create or replace function public.set_report_expiry() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.created_at := now();
  new.expires_at := case new.category
    when 'police' then now() + interval '30 minutes'
    when 'hazard' then now() + interval '60 minutes'
    when 'camera' then null
  end;
  return new;
end $$;
revoke all on function public.set_report_expiry() from public, anon, authenticated;

create or replace function public.nearby_reports(
  p_lat double precision,
  p_lng double precision,
  p_radius_m integer default 5000
) returns table (
  id uuid, category text, direction text, note text,
  lat double precision, lng double precision, distance_m double precision,
  created_at timestamptz, expires_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select r.id, r.category, r.direction, r.note,
         extensions.st_y(r.location::extensions.geometry),
         extensions.st_x(r.location::extensions.geometry),
         extensions.st_distance(r.location, o.g) as distance_m,
         r.created_at, r.expires_at
  from public.reports r,
       (select extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography as g) o
  where p_lat between -90 and 90
    and p_lng between -180 and 180
    and (r.expires_at is null or r.expires_at > now())
    and extensions.st_dwithin(r.location, o.g, least(greatest(coalesce(p_radius_m, 5000), 1), 25000))
  order by distance_m
  limit 100
$$;
revoke all on function public.nearby_reports(double precision, double precision, integer) from public;
grant execute on function public.nearby_reports(double precision, double precision, integer) to anon, authenticated;
