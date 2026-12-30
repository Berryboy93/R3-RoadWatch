-- R3 RoadWatch: harden reports before any public submission.
--
-- Security properties:
--   * Nearby RPC validates coordinates before constructing PostGIS geography.
--   * Nearby RPC returns coordinates rounded to 3 decimals; it does not expose
--     reporter_id or exact distance.
--   * Public clients can submit police/hazard reports only.
--   * At most 10 user-submitted police/hazard reports per reporter_id are
--     accepted in a rolling hour. Privileged camera catalog writes do not consume
--     the community-submission quota.
--
-- Rate-limit design:
--   A transaction-scoped advisory lock serializes report INSERT statements.
--   Immediately after acquiring the lock, the BEFORE STATEMENT trigger captures
--   one fixed time reference in a transaction-local custom setting. The VOLATILE
--   AFTER ROW checker sees every row from the completed INSERT statement and
--   uses a fresh READ COMMITTED snapshot. The fixed reference includes every row
--   in a large multi-row statement even if its execution takes a long time.
--   A table-wide lock is deliberately chosen over per-user row locks because it
--   avoids multi-user bulk-insert lock ordering/deadlock problems. It serializes
--   all report INSERT statements; that trade-off is appropriate for the expected low write
--   volume and prioritizes a simple, enforceable invariant.
--   The write path fails closed outside READ COMMITTED because REPEATABLE READ
--   and SERIALIZABLE transactions can retain a snapshot predating a lock wait.

-- 1. Use wall-clock time for server-controlled timestamps. now() is the
-- transaction-start timestamp and can be stale in a long-lived transaction.
CREATE OR REPLACE FUNCTION public.set_report_expiry()
RETURNS trigger
LANGUAGE plpgsql
VOLATILE
SET search_path = ''
AS $function$
DECLARE
  v_created_at timestamptz;
BEGIN
  v_created_at := pg_catalog.clock_timestamp();
  NEW.created_at := v_created_at;
  NEW.expires_at := CASE NEW.category
    WHEN 'police' THEN v_created_at + INTERVAL '30 minutes'
    WHEN 'hazard' THEN v_created_at + INTERVAL '60 minutes'
    WHEN 'camera' THEN NULL
  END;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_report_expiry()
  FROM PUBLIC, anon, authenticated, service_role;

-- Retention deletes are range predicates on expires_at. This partial index
-- keeps the scheduled cleanup from degenerating into a full-table scan as
-- transient reports accumulate; permanent camera rows are omitted.
CREATE INDEX IF NOT EXISTS reports_expires_at_idx
  ON public.reports (expires_at)
  WHERE expires_at IS NOT NULL;

-- The rate-limit checker always filters by reporter_id and a created_at
-- window, while counting only community police/hazard submissions.
CREATE INDEX IF NOT EXISTS reports_rate_limit_idx
  ON public.reports (reporter_id, created_at)
  WHERE category IN ('police', 'hazard');

-- 2. Replace nearby_reports because its TABLE return type changes.
DROP FUNCTION public.nearby_reports(double precision, double precision, integer);

CREATE FUNCTION public.nearby_reports(
  p_lat double precision,
  p_lng double precision,
  p_radius_m integer DEFAULT 5000
)
RETURNS TABLE (
  id uuid,
  category text,
  direction text,
  note text,
  lat double precision,
  lng double precision,
  created_at timestamptz,
  expires_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH query_point AS (
    SELECT
      CASE
        WHEN p_lat IS NOT NULL
         AND p_lng IS NOT NULL
         AND p_lat >= -90::double precision
         AND p_lat <= 90::double precision
         AND p_lng >= -180::double precision
         AND p_lng <= 180::double precision
        THEN extensions.st_setsrid(
               extensions.st_makepoint(p_lng, p_lat),
               4326
             )::extensions.geography
        ELSE NULL::extensions.geography
      END AS geog,
      LEAST(
        GREATEST(COALESCE(p_radius_m, 5000), 1),
        25000
      ) AS radius_m
  ),
  snapped_reports AS (
    SELECT
      r.id,
      r.category,
      r.direction,
      r.note,
      r.created_at,
      r.expires_at,
      pg_catalog.round(
        extensions.st_y(r.location::extensions.geometry)::numeric,
        3
      )::double precision AS lat,
      pg_catalog.round(
        extensions.st_x(r.location::extensions.geometry)::numeric,
        3
      )::double precision AS lng
    FROM public.reports AS r
    CROSS JOIN query_point AS q
    WHERE q.geog IS NOT NULL
      AND (r.expires_at IS NULL OR r.expires_at > pg_catalog.now())
      -- The 200 m coarse buffer exceeds the maximum displacement introduced
      -- by independently rounding latitude and longitude to 0.001 degrees.
      -- The final radius check uses the snapped location, not the exact point.
      AND extensions.st_dwithin(r.location, q.geog, q.radius_m + 200)
  )
  SELECT
    s.id,
    s.category,
    s.direction,
    s.note,
    s.lat,
    s.lng,
    s.created_at,
    s.expires_at
  FROM snapped_reports AS s
  CROSS JOIN query_point AS q
  WHERE q.geog IS NOT NULL
    AND extensions.st_dwithin(
      extensions.st_setsrid(
        extensions.st_makepoint(s.lng, s.lat),
        4326
      )::extensions.geography,
      q.geog,
      q.radius_m
    )
  ORDER BY extensions.st_distance(
    extensions.st_setsrid(
      extensions.st_makepoint(s.lng, s.lat),
      4326
    )::extensions.geography,
    q.geog
  ), s.id
  LIMIT 100;
$function$;

-- CREATE FUNCTION grants EXECUTE to PUBLIC by default. Reset the ACL and make
-- the intended caller set explicit. The backend service role is retained.
REVOKE ALL ON FUNCTION public.nearby_reports(double precision, double precision, integer)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.nearby_reports(double precision, double precision, integer)
  TO anon, authenticated, service_role;

-- 3. Clients cannot create permanent camera records.
ALTER POLICY reports_insert_own ON public.reports
  WITH CHECK (
    reporter_id = (SELECT auth.uid())
    AND category IN ('police', 'hazard')
  );

-- 4. Serialize report INSERT statements. The advisory-lock namespace below is
-- reserved for RoadWatch. The lock is transaction-scoped and released on
-- COMMIT/ROLLBACK. Fail closed for transaction snapshots that cannot see a
-- competing transaction's commit after a lock wait.
CREATE OR REPLACE FUNCTION public.acquire_report_rate_limit_lock()
RETURNS trigger
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
    RAISE EXCEPTION
      'RoadWatch report rate limiting requires READ COMMITTED transaction isolation.'
      USING ERRCODE = '0A000';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(1380123223, 400);

  -- Capture after the lock wait, so the quota window is current when this
  -- statement obtains its serialized write slot. The same reference is used
  -- for every row in this INSERT statement.
  PERFORM pg_catalog.set_config(
    'roadwatch.rate_limit_reference_time',
    pg_catalog.clock_timestamp()::text,
    true
  );
  RETURN NULL;
END;
$function$;

REVOKE ALL ON FUNCTION public.acquire_report_rate_limit_lock()
  FROM PUBLIC, anon, authenticated, service_role;

DROP TRIGGER IF EXISTS reports_rate_limit_lock ON public.reports;
CREATE TRIGGER reports_rate_limit_lock
  BEFORE INSERT ON public.reports
  FOR EACH STATEMENT
  EXECUTE FUNCTION public.acquire_report_rate_limit_lock();

-- 5. Enforce the rolling-hour limit after each inserted row. PostgreSQL makes
-- every row from the completed INSERT statement visible to a VOLATILE AFTER
-- ROW trigger function. The lock/reference timestamp prevent competing
-- statements and long multi-row statements from bypassing the quota.
CREATE OR REPLACE FUNCTION public.enforce_report_rate_limit()
RETURNS trigger
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  recent_report_count bigint;
  reference_time timestamptz;
BEGIN
  -- Permanent camera catalog entries are privileged/admin data, not community
  -- submissions, and therefore do not consume the police/hazard user quota.
  IF NEW.category = 'camera' THEN
    RETURN NULL;
  END IF;

  reference_time := pg_catalog.current_setting(
    'roadwatch.rate_limit_reference_time'
  )::timestamptz;

  SELECT pg_catalog.count(*)
  INTO recent_report_count
  FROM public.reports AS r
  WHERE r.reporter_id = NEW.reporter_id
    AND r.category IN ('police', 'hazard')
    AND r.created_at > reference_time - INTERVAL '1 hour';

  IF recent_report_count > 10 THEN
    RAISE EXCEPTION 'Too many reports. Try again later.'
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NULL;
END;
$function$;

REVOKE ALL ON FUNCTION public.enforce_report_rate_limit()
  FROM PUBLIC, anon, authenticated, service_role;

DROP TRIGGER IF EXISTS reports_enforce_rate_limit ON public.reports;
CREATE TRIGGER reports_enforce_rate_limit
  AFTER INSERT ON public.reports
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_report_rate_limit();
