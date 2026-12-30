BEGIN;
SET LOCAL search_path = extensions, public;
SELECT no_plan();

-- Deterministic fixtures. pgTAP rolls this file's transaction back after test.
INSERT INTO auth.users (id, email) VALUES
  ('11111111-1111-4111-8111-111111111111', 'rw-lifecycle@example.test'),
  ('22222222-2222-4222-8222-222222222222', 'rw-auth@example.test'),
  ('33333333-3333-4333-8333-333333333333', 'rw-rate@example.test'),
  ('44444444-4444-4444-8444-444444444444', 'rw-bulk@example.test'),
  ('55555555-5555-4555-8555-555555555555', 'rw-nearby@example.test'),
  ('66666666-6666-4666-8666-666666666666', 'rw-retention@example.test'),
  ('99999999-9999-4999-8999-999999999999', 'rw-camera-quota@example.test')
ON CONFLICT (id) DO NOTHING;

-- Table/RLS and column-grant boundaries.
SELECT ok(
  (SELECT c.relrowsecurity FROM pg_catalog.pg_class AS c
   WHERE c.oid = 'public.reports'::regclass),
  'RLS is enabled on public.reports'
);
SELECT ok(
  NOT (SELECT c.relforcerowsecurity FROM pg_catalog.pg_class AS c
       WHERE c.oid = 'public.reports'::regclass),
  'reports does not FORCE RLS against its postgres-owned SECURITY DEFINER enforcement functions'
);
SELECT is(pg_catalog.has_table_privilege('anon', 'public.reports', 'SELECT'), false,
  'anon cannot select public.reports directly');
SELECT is(pg_catalog.has_table_privilege('authenticated', 'public.reports', 'SELECT'), false,
  'authenticated cannot select public.reports directly');
SELECT is(pg_catalog.has_table_privilege('anon', 'public.reports', 'INSERT'), false,
  'anon has no table-level INSERT privilege');
SELECT is(pg_catalog.has_table_privilege('authenticated', 'public.reports', 'INSERT'), false,
  'authenticated retains column-level rather than table-level INSERT');
SELECT is(pg_catalog.has_column_privilege('authenticated', 'public.reports', 'category', 'INSERT'), true,
  'authenticated can insert category');
SELECT is(pg_catalog.has_column_privilege('authenticated', 'public.reports', 'direction', 'INSERT'), true,
  'authenticated can insert direction');
SELECT is(pg_catalog.has_column_privilege('authenticated', 'public.reports', 'note', 'INSERT'), true,
  'authenticated can insert note');
SELECT is(pg_catalog.has_column_privilege('authenticated', 'public.reports', 'location', 'INSERT'), true,
  'authenticated can insert location');
SELECT is(pg_catalog.has_column_privilege('anon', 'public.reports', 'category', 'INSERT'), false,
  'anon has no column-level category INSERT privilege');
SELECT is(pg_catalog.has_column_privilege('anon', 'public.reports', 'location', 'INSERT'), false,
  'anon has no column-level location INSERT privilege');
SELECT is(
  (SELECT pg_catalog.count(*) FROM pg_catalog.pg_policy AS p
   WHERE p.polrelid = 'public.reports'::regclass AND p.polcmd = 'a'),
  1::bigint,
  'reports has exactly one INSERT policy, avoiding an additional permissive-policy bypass'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_policy AS p
    WHERE p.polrelid = 'public.reports'::regclass
      AND p.polname = 'reports_insert_own'
      AND p.polcmd = 'a'
      AND p.polroles = ARRAY['authenticated'::regrole::oid]
      AND p.polwithcheck IS NOT NULL
  ),
  'the sole INSERT policy applies only to authenticated'
);
SELECT is(pg_catalog.has_column_privilege('authenticated', 'public.reports', 'reporter_id', 'INSERT'), false,
  'authenticated cannot supply reporter_id');
SELECT is(pg_catalog.has_column_privilege('authenticated', 'public.reports', 'created_at', 'INSERT'), false,
  'authenticated cannot supply created_at');
SELECT is(pg_catalog.has_column_privilege('authenticated', 'public.reports', 'expires_at', 'INSERT'), false,
  'authenticated cannot supply expires_at');
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_index AS i
    WHERE i.indexrelid = pg_catalog.to_regclass('public.reports_expires_at_idx')
      AND i.indisvalid
      AND i.indpred IS NOT NULL
  ),
  'non-permanent report expiry has a valid partial index for retention cleanup'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_index AS i
    WHERE i.indexrelid = pg_catalog.to_regclass('public.reports_rate_limit_idx')
      AND i.indisvalid
      AND i.indpred IS NOT NULL
  ),
  'community rate-limit lookup has a valid partial reporter/time index'
);

-- Public RPC ACL and SECURITY DEFINER hardening.
SELECT is(pg_catalog.has_function_privilege(
  'anon', 'public.nearby_reports(double precision,double precision,integer)', 'EXECUTE'
), true, 'anon can execute nearby_reports');
SELECT is(pg_catalog.has_function_privilege(
  'authenticated', 'public.nearby_reports(double precision,double precision,integer)', 'EXECUTE'
), true, 'authenticated can execute nearby_reports');
SELECT is(pg_catalog.has_function_privilege(
  'service_role', 'public.nearby_reports(double precision,double precision,integer)', 'EXECUTE'
), true, 'service_role can execute nearby_reports');
SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS p
    CROSS JOIN LATERAL pg_catalog.aclexplode(p.proacl) AS a
    WHERE p.oid = 'public.nearby_reports(double precision,double precision,integer)'::regprocedure
      AND a.grantee = 0
      AND a.privilege_type = 'EXECUTE'
  ),
  'nearby_reports has no PUBLIC EXECUTE grant'
);
SELECT ok(
  (SELECT p.prosecdef FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.nearby_reports(double precision,double precision,integer)'::regprocedure),
  'nearby_reports is SECURITY DEFINER'
);
SELECT is(
  (SELECT pg_catalog.pg_get_userbyid(p.proowner) FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.nearby_reports(double precision,double precision,integer)'::regprocedure),
  'postgres',
  'nearby_reports is owned by the postgres migration role'
);
SELECT ok(
  (SELECT EXISTS (
     SELECT 1
     FROM pg_catalog.unnest(p.proconfig) AS cfg(setting)
     WHERE cfg.setting LIKE 'search_path=%'
       AND pg_catalog.btrim(pg_catalog.substr(cfg.setting, pg_catalog.length('search_path=') + 1), '"') = ''
   )
   FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.nearby_reports(double precision,double precision,integer)'::regprocedure),
  'nearby_reports pins an empty search_path'
);
SELECT ok(
  (SELECT pg_catalog.pg_get_function_result(p.oid) NOT LIKE '%distance_m%'
          AND pg_catalog.pg_get_function_result(p.oid) NOT LIKE '%reporter_id%'
   FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.nearby_reports(double precision,double precision,integer)'::regprocedure),
  'nearby_reports does not return distance_m or reporter_id'
);

-- Trigger functions are not callable as ordinary client RPCs and pin an empty path.
SELECT is(pg_catalog.has_function_privilege(
  'anon', 'public.acquire_report_rate_limit_lock()', 'EXECUTE'
), false, 'anon cannot execute the rate-limit lock trigger function');
SELECT is(pg_catalog.has_function_privilege(
  'authenticated', 'public.acquire_report_rate_limit_lock()', 'EXECUTE'
), false, 'authenticated cannot execute the rate-limit lock trigger function');
SELECT is(pg_catalog.has_function_privilege(
  'anon', 'public.enforce_report_rate_limit()', 'EXECUTE'
), false, 'anon cannot execute the rate-limit checker trigger function');
SELECT is(pg_catalog.has_function_privilege(
  'authenticated', 'public.enforce_report_rate_limit()', 'EXECUTE'
), false, 'authenticated cannot execute the rate-limit checker trigger function');
SELECT is(pg_catalog.has_function_privilege(
  'service_role', 'public.acquire_report_rate_limit_lock()', 'EXECUTE'
), false, 'service_role cannot execute the rate-limit lock trigger function directly');
SELECT is(pg_catalog.has_function_privilege(
  'service_role', 'public.enforce_report_rate_limit()', 'EXECUTE'
), false, 'service_role cannot execute the rate-limit checker trigger function directly');
SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS p
    CROSS JOIN LATERAL pg_catalog.aclexplode(p.proacl) AS a
    WHERE p.oid IN (
      'public.set_report_expiry()'::regprocedure,
      'public.acquire_report_rate_limit_lock()'::regprocedure,
      'public.enforce_report_rate_limit()'::regprocedure
    )
      AND a.grantee = 0
      AND a.privilege_type = 'EXECUTE'
  ),
  'no report trigger function is executable by PUBLIC'
);
SELECT is(pg_catalog.has_function_privilege(
  'anon', 'public.set_report_expiry()', 'EXECUTE'
), false, 'anon cannot execute the timestamp trigger function directly');
SELECT is(pg_catalog.has_function_privilege(
  'authenticated', 'public.set_report_expiry()', 'EXECUTE'
), false, 'authenticated cannot execute the timestamp trigger function directly');
SELECT is(pg_catalog.has_function_privilege(
  'service_role', 'public.set_report_expiry()', 'EXECUTE'
), false, 'service_role cannot execute the timestamp trigger function directly');

SELECT ok(
  (SELECT p.prosecdef AND p.provolatile = 'v'
          AND EXISTS (
            SELECT 1 FROM pg_catalog.unnest(p.proconfig) AS cfg(setting)
            WHERE cfg.setting LIKE 'search_path=%'
              AND pg_catalog.btrim(pg_catalog.substr(cfg.setting, pg_catalog.length('search_path=') + 1), '"') = ''
          )
   FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.enforce_report_rate_limit()'::regprocedure),
  'rate-limit checker is VOLATILE SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  (SELECT p.prosecdef AND p.provolatile = 'v'
          AND EXISTS (
            SELECT 1 FROM pg_catalog.unnest(p.proconfig) AS cfg(setting)
            WHERE cfg.setting LIKE 'search_path=%'
              AND pg_catalog.btrim(pg_catalog.substr(cfg.setting, pg_catalog.length('search_path=') + 1), '"') = ''
          )
   FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.acquire_report_rate_limit_lock()'::regprocedure),
  'rate-limit lock function is VOLATILE SECURITY DEFINER with an empty search_path'
);
SELECT is(
  (SELECT pg_catalog.pg_get_userbyid(p.proowner) FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.acquire_report_rate_limit_lock()'::regprocedure),
  'postgres',
  'rate-limit lock function is owned by the postgres migration role'
);
SELECT is(
  (SELECT pg_catalog.pg_get_userbyid(p.proowner) FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.enforce_report_rate_limit()'::regprocedure),
  'postgres',
  'rate-limit checker is owned by the postgres migration role'
);
SELECT ok(
  (SELECT p.provolatile = 'v'
          AND EXISTS (
            SELECT 1 FROM pg_catalog.unnest(p.proconfig) AS cfg(setting)
            WHERE cfg.setting LIKE 'search_path=%'
              AND pg_catalog.btrim(pg_catalog.substr(cfg.setting, pg_catalog.length('search_path=') + 1), '"') = ''
          )
   FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.set_report_expiry()'::regprocedure),
  'expiry trigger function is VOLATILE with an empty search_path'
);
SELECT is(
  (SELECT pg_catalog.pg_get_userbyid(p.proowner) FROM pg_catalog.pg_proc AS p
   WHERE p.oid = 'public.set_report_expiry()'::regprocedure),
  'postgres',
  'expiry trigger function is owned by postgres'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger AS t
    WHERE t.tgrelid = 'public.reports'::regclass
      AND t.tgname = 'reports_set_expiry'
      AND NOT t.tgisinternal
      AND (t.tgtype & 1) = 1
      AND (t.tgtype & 2) = 2
      AND (t.tgtype & 4) = 4
      AND t.tgfoid = 'public.set_report_expiry()'::regprocedure
  ),
  'BEFORE ROW INSERT expiry trigger calls set_report_expiry'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger AS t
    WHERE t.tgrelid = 'public.reports'::regclass
      AND t.tgname = 'reports_rate_limit_lock'
      AND NOT t.tgisinternal
      AND t.tgtype = 6
      AND t.tgfoid = 'public.acquire_report_rate_limit_lock()'::regprocedure
  ),
  'BEFORE STATEMENT INSERT trigger calls the rate-limit lock function'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger AS t
    WHERE t.tgrelid = 'public.reports'::regclass
      AND t.tgname = 'reports_enforce_rate_limit'
      AND NOT t.tgisinternal
      AND t.tgtype = 5
      AND t.tgfoid = 'public.enforce_report_rate_limit()'::regprocedure
  ),
  'AFTER ROW INSERT trigger calls the rate-limit checker function'
);

-- Server-controlled report expiry. The delay distinguishes clock_timestamp()
-- from now(), which is fixed at transaction start for this test transaction.
SELECT pg_catalog.pg_sleep(3);
WITH inserted AS (
  INSERT INTO public.reports (reporter_id, category, location, note)
  VALUES (
    '11111111-1111-4111-8111-111111111111', 'police',
    extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
    'lifecycle-police'
  ) RETURNING created_at, expires_at
)
SELECT ok(
  (SELECT expires_at BETWEEN created_at + INTERVAL '29 minutes 59 seconds'
                         AND created_at + INTERVAL '30 minutes 1 second'
   FROM inserted),
  'police reports expire after approximately 30 minutes'
);
WITH inserted AS (
  SELECT created_at FROM public.reports WHERE note = 'lifecycle-police'
)
SELECT ok(
  (SELECT created_at > pg_catalog.transaction_timestamp() + INTERVAL '2 seconds' FROM inserted),
  'created_at uses wall-clock insert time, not the older transaction-start timestamp'
);
WITH inserted AS (
  INSERT INTO public.reports (reporter_id, category, location, note)
  VALUES (
    '11111111-1111-4111-8111-111111111111', 'hazard',
    extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
    'lifecycle-hazard'
  ) RETURNING created_at, expires_at
)
SELECT ok(
  (SELECT expires_at BETWEEN created_at + INTERVAL '59 minutes 59 seconds'
                         AND created_at + INTERVAL '60 minutes 1 second'
   FROM inserted),
  'hazard reports expire after approximately 60 minutes'
);
WITH inserted AS (
  INSERT INTO public.reports (reporter_id, category, location, note)
  VALUES (
    '11111111-1111-4111-8111-111111111111', 'camera',
    extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
    'lifecycle-camera'
  ) RETURNING expires_at
)
SELECT ok((SELECT expires_at IS NULL FROM inserted),
  'camera reports have no expiry');

-- Enforce policy through the authenticated role, not catalog inspection alone.
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub = '22222222-2222-4222-8222-222222222222';
SELECT lives_ok(
  $$INSERT INTO public.reports (category, note, location)
    VALUES ('police', 'auth-police-allowed',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography)$$,
  'authenticated user can submit a police report'
);
SELECT lives_ok(
  $$INSERT INTO public.reports (category, note, location)
    VALUES ('hazard', 'auth-hazard-allowed',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography)$$,
  'authenticated user can submit a hazard report'
);
SELECT throws_ok(
  $$INSERT INTO public.reports (category, note, location)
    VALUES ('camera', 'blocked-camera-fixture',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography)$$,
  '42501', NULL,
  'authenticated user cannot submit a permanent camera report'
);
SELECT throws_ok(
  $$INSERT INTO public.reports (reporter_id, category, location)
    VALUES ('11111111-1111-4111-8111-111111111111', 'police',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography)$$,
  '42501', NULL,
  'authenticated user cannot spoof reporter_id'
);
SELECT throws_ok(
  $$SELECT count(*) FROM public.reports$$,
  '42501', NULL,
  'authenticated user cannot read the reports table directly'
);
RESET ROLE;

SELECT is(
  (SELECT reporter_id FROM public.reports WHERE note = 'auth-police-allowed'),
  '22222222-2222-4222-8222-222222222222'::uuid,
  'reporter_id is supplied by auth.uid()'
);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.reports WHERE note = 'blocked-camera-fixture'),
  0::bigint,
  'rejected camera report was not stored'
);

SET LOCAL ROLE anon;
SELECT throws_ok(
  $$INSERT INTO public.reports (category, location)
    VALUES ('police', extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography)$$,
  '42501', NULL,
  'anon cannot submit reports'
);
SELECT lives_ok(
  $$SELECT pg_catalog.count(*) FROM public.nearby_reports(0, 0, 1000)$$,
  'anon can invoke the public nearby_reports RPC'
);
RESET ROLE;

-- Rolling-hour quota: exactly ten pass, the eleventh fails.
INSERT INTO public.reports (reporter_id, category, location, note)
SELECT
  '33333333-3333-4333-8333-333333333333'::uuid,
  'police',
  extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
  'rate-limit-' || g.n::text
FROM pg_catalog.generate_series(1, 10) AS g(n);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.reports
   WHERE reporter_id = '33333333-3333-4333-8333-333333333333'),
  10::bigint,
  'a multi-row insert of ten reports is accepted'
);
SELECT ok(
  NULLIF(pg_catalog.current_setting('roadwatch.rate_limit_reference_time', true), '') IS NOT NULL,
  'the statement lock captures a fixed post-lock rate-limit reference time'
);
SELECT throws_ok(
  $$INSERT INTO public.reports (reporter_id, category, location, note)
    VALUES ('33333333-3333-4333-8333-333333333333', 'police',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
      'rate-limit-eleventh')$$,
  'P0001', 'Too many reports. Try again later.',
  'the eleventh report in a rolling hour is rejected'
);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.reports
   WHERE reporter_id = '33333333-3333-4333-8333-333333333333'),
  10::bigint,
  'rejected eleventh report leaves the accepted count at ten'
);
UPDATE public.reports
SET created_at = pg_catalog.now() - INTERVAL '61 minutes'
WHERE reporter_id = '33333333-3333-4333-8333-333333333333';
SELECT lives_ok(
  $$INSERT INTO public.reports (reporter_id, category, location, note)
    VALUES ('33333333-3333-4333-8333-333333333333', 'police',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
      'rate-limit-window-reset')$$,
  'reports older than one hour no longer count toward the rolling limit'
);
SELECT throws_ok(
  $$INSERT INTO public.reports (reporter_id, category, location, note)
    SELECT '44444444-4444-4444-8444-444444444444'::uuid,
           'police',
           extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
           'bulk-over-limit-' || g.n::text
    FROM pg_catalog.generate_series(1, 11) AS g(n)$$,
  'P0001', 'Too many reports. Try again later.',
  'a multi-row insert exceeding ten is rejected as one statement'
);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.reports
   WHERE reporter_id = '44444444-4444-4444-8444-444444444444'),
  0::bigint,
  'an over-limit bulk insert is rolled back completely'
);

-- Privileged permanent camera catalog entries do not consume the community
-- police/hazard submission quota for the same reporter identity.
INSERT INTO public.reports (reporter_id, category, location, note)
VALUES (
  '99999999-9999-4999-8999-999999999999', 'camera',
  extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
  'camera-does-not-consume-quota'
);
INSERT INTO public.reports (reporter_id, category, location, note)
SELECT
  '99999999-9999-4999-8999-999999999999'::uuid,
  'police',
  extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
  'camera-quota-police-' || g.n::text
FROM pg_catalog.generate_series(1, 10) AS g(n);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.reports
   WHERE reporter_id = '99999999-9999-4999-8999-999999999999'
     AND category IN ('police', 'hazard')),
  10::bigint,
  'a privileged camera catalog row does not consume the user''s ten community submissions'
);
SELECT throws_ok(
  $$INSERT INTO public.reports (reporter_id, category, location, note)
    VALUES ('99999999-9999-4999-8999-999999999999', 'hazard',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
      'camera-quota-eleventh')$$,
  'P0001', 'Too many reports. Try again later.',
  'camera catalog row does not exempt the eleventh community submission'
);

-- Nearby RPC rounds output, uses snapped coordinates for the final radius test,
-- hides expired reports, and returns safely for invalid float inputs.
INSERT INTO public.reports (reporter_id, category, direction, note, location)
VALUES (
  '55555555-5555-4555-8555-555555555555', 'hazard', 'Northbound',
  'nearby-rounding-fixture',
  extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography
);
INSERT INTO public.reports (reporter_id, category, note, location)
VALUES (
  '55555555-5555-4555-8555-555555555555', 'hazard',
  'nearby-radius-cap-fixture',
  extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.672), 4326)::extensions.geography
);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.nearby_reports(37.422, -122.084, 50000)
   WHERE note = 'nearby-radius-cap-fixture'),
  0::bigint,
  'nearby RPC caps caller-supplied radius at 25 kilometres'
);
SELECT is(
  (SELECT lat FROM public.nearby_reports(37.421999, -122.084057, 5000)
   WHERE note = 'nearby-rounding-fixture'),
  37.422::double precision,
  'nearby RPC rounds latitude to three decimal places'
);
SELECT is(
  (SELECT lng FROM public.nearby_reports(37.421999, -122.084057, 5000)
   WHERE note = 'nearby-rounding-fixture'),
  -122.084::double precision,
  'nearby RPC rounds longitude to three decimal places'
);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.nearby_reports(37.422, -122.084, NULL)
   WHERE note = 'nearby-rounding-fixture'),
  1::bigint,
  'NULL radius uses the documented five-kilometre default'
);
SELECT lives_ok(
  $$SELECT pg_catalog.count(*) FROM public.nearby_reports(90, -180, 5000)$$,
  'north-pole and western date-line boundary coordinates are handled safely'
);
SELECT lives_ok(
  $$SELECT pg_catalog.count(*) FROM public.nearby_reports(-90, 180, 5000)$$,
  'south-pole and eastern date-line boundary coordinates are handled safely'
);
INSERT INTO public.reports (reporter_id, category, note, location)
VALUES (
  '55555555-5555-4555-8555-555555555555', 'hazard',
  'nearby-date-line-fixture',
  extensions.st_setsrid(extensions.st_makepoint(179.9999, 0), 4326)::extensions.geography
);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.nearby_reports(0, -180, 20)
   WHERE note = 'nearby-date-line-fixture'),
  1::bigint,
  'snapped nearby lookup handles the antimeridian consistently'
);
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.nearby_reports(37.422, -122.084, 0)
   WHERE note = 'nearby-rounding-fixture'),
  1::bigint,
  'radius below one metre is clamped to one metre and uses the snapped point'
);
UPDATE public.reports
SET expires_at = pg_catalog.now() - INTERVAL '1 minute'
WHERE note = 'nearby-rounding-fixture';
SELECT is(
  (SELECT pg_catalog.count(*) FROM public.nearby_reports(37.422, -122.084, 5000)
   WHERE note = 'nearby-rounding-fixture'),
  0::bigint,
  'nearby RPC excludes expired reports'
);
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports(NULL, -122.084, 5000)), 0::bigint,
  'NULL latitude returns no rows without a PostGIS error');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports(37.422, NULL, 5000)), 0::bigint,
  'NULL longitude returns no rows without a PostGIS error');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports(90.0001, 0, 5000)), 0::bigint,
  'out-of-range latitude returns no rows');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports(0, 180.0001, 5000)), 0::bigint,
  'out-of-range longitude returns no rows');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports('NaN'::double precision, 0, 5000)), 0::bigint,
  'NaN latitude returns no rows');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports(0, 'NaN'::double precision, 5000)), 0::bigint,
  'NaN longitude returns no rows');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports('Infinity'::double precision, 0, 5000)), 0::bigint,
  'positive infinity latitude returns no rows');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports('-Infinity'::double precision, 0, 5000)), 0::bigint,
  'negative infinity latitude returns no rows');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports(0, 'Infinity'::double precision, 5000)), 0::bigint,
  'positive infinity longitude returns no rows');
SELECT is((SELECT pg_catalog.count(*) FROM public.nearby_reports(0, '-Infinity'::double precision, 5000)), 0::bigint,
  'negative infinity longitude returns no rows');

-- Retention predicate behavior, independent of whether pg_cron is enabled.
INSERT INTO public.reports (reporter_id, category, location, note)
VALUES
  ('66666666-6666-4666-8666-666666666666', 'police',
   extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
   'retention-old-police'),
  ('66666666-6666-4666-8666-666666666666', 'hazard',
   extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
   'retention-recent-hazard'),
  ('66666666-6666-4666-8666-666666666666', 'camera',
   extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
   'retention-permanent-camera');
UPDATE public.reports SET expires_at = pg_catalog.now() - INTERVAL '25 hours'
WHERE note = 'retention-old-police';
UPDATE public.reports SET expires_at = pg_catalog.now() - INTERVAL '23 hours'
WHERE note = 'retention-recent-hazard';
DELETE FROM public.reports
WHERE expires_at < pg_catalog.now() - INTERVAL '24 hours';
SELECT is((SELECT pg_catalog.count(*) FROM public.reports WHERE note = 'retention-old-police'), 0::bigint,
  'retention predicate deletes reports expired more than 24 hours');
SELECT is((SELECT pg_catalog.count(*) FROM public.reports WHERE note = 'retention-recent-hazard'), 1::bigint,
  'retention predicate preserves reports expired less than 24 hours');
SELECT is((SELECT pg_catalog.count(*) FROM public.reports WHERE note = 'retention-permanent-camera'), 1::bigint,
  'retention predicate preserves camera reports with NULL expiry');

SELECT * FROM finish();
ROLLBACK;
