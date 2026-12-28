-- R3 RoadWatch: community reports (unverified sightings, not detections).

create extension if not exists postgis with schema extensions;

create table public.reports (
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  category    text not null check (category in ('police', 'camera', 'hazard')),
  direction   text check (direction in ('Northbound', 'Southbound', 'Eastbound', 'Westbound', 'Both directions')),
  note        text check (char_length(note) <= 140),
  location    extensions.geography(Point, 4326) not null
              check (not extensions.st_isempty(location::extensions.geometry)),
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null
);

create index reports_location_idx on public.reports using gist (location);
create index reports_reporter_idx on public.reports (reporter_id);

-- The server sets the timestamps, never the client.
create function public.set_report_expiry() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.created_at := now();
  new.expires_at := now() + case new.category
    when 'police' then interval '1 hour'
    when 'camera' then interval '30 days'
    when 'hazard' then interval '4 hours'
  end;
  return new;
end $$;
revoke all on function public.set_report_expiry() from public, anon, authenticated;

create trigger reports_set_expiry before insert on public.reports
  for each row execute function public.set_report_expiry();

alter table public.reports enable row level security;
revoke all on table public.reports from public, anon, authenticated;
grant insert (category, direction, note, location) on public.reports to authenticated;

create policy reports_insert_own on public.reports
  for insert to authenticated
  with check (reporter_id = (select auth.uid()));

-- The only read path. Returns no reporter identity.
create function public.nearby_reports(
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
    and r.expires_at > now()
    and extensions.st_dwithin(r.location, o.g, least(greatest(coalesce(p_radius_m, 5000), 1), 25000))
  order by distance_m
  limit 100
$$;
revoke all on function public.nearby_reports(double precision, double precision, integer) from public;
grant execute on function public.nearby_reports(double precision, double precision, integer) to anon, authenticated;
