-- Fails unless exactly one active RoadWatch retention job is registered in this DB.
DO $verification$
DECLARE
  total_named_jobs integer;
  matching_jobs integer;
BEGIN
  IF pg_catalog.to_regclass('cron.job') IS NULL THEN
    RAISE EXCEPTION 'cron.job is unavailable; pg_cron is not enabled.';
  END IF;

  SELECT pg_catalog.count(*)
  INTO total_named_jobs
  FROM cron.job AS j
  WHERE j.jobname = 'roadwatch-purge-expired-reports'
    AND j.database = pg_catalog.current_database();

  SELECT pg_catalog.count(*)
  INTO matching_jobs
  FROM cron.job AS j
  WHERE j.jobname = 'roadwatch-purge-expired-reports'
    AND j.database = pg_catalog.current_database()
    AND j.schedule = '17 * * * *'
    AND j.command = 'DELETE FROM public.reports WHERE expires_at < now() - interval ''24 hours'''
    AND j.active;

  IF total_named_jobs <> 1 OR matching_jobs <> 1 THEN
    RAISE EXCEPTION
      'Expected exactly one correctly configured active RoadWatch retention job for database %, found % named job(s) and % exact active match(es).',
      pg_catalog.current_database(), total_named_jobs, matching_jobs;
  END IF;
END;
$verification$;
