-- R3 RoadWatch optional report-retention schedule.
--
-- This file intentionally lives outside supabase/migrations/. It is not applied
-- by supabase db reset or normal migration replay. pg_cron must be installed,
-- its cron schema and API must exist, and the target database must be approved
-- before this file is run.

DO $migration$
DECLARE
  existing_job_id bigint;
  scheduled_job_id bigint;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron'
  ) OR pg_catalog.to_regclass('cron.job') IS NULL
    OR pg_catalog.to_regprocedure('cron.schedule(text,text,text)') IS NULL
    OR pg_catalog.to_regprocedure('cron.unschedule(bigint)') IS NULL
  THEN
    RAISE EXCEPTION
      'R3 RoadWatch retention is not enabled: install/enable pg_cron and verify cron.job, cron.schedule(text,text,text), and cron.unschedule(bigint) before applying this file.'
      USING ERRCODE = '55000';
  END IF;

  -- Serialize repeated operator runs so two concurrent applications cannot
  -- each create a duplicate RoadWatch job after observing the same old state.
  PERFORM pg_catalog.pg_advisory_xact_lock(1380123223, 410);

  -- Replace only this database's RoadWatch job to make this optional operation
  -- repeatable without removing unrelated cron jobs.
  FOR existing_job_id IN
    SELECT j.jobid
    FROM cron.job AS j
    WHERE j.jobname = 'roadwatch-purge-expired-reports'
      AND j.database = pg_catalog.current_database()
  LOOP
    PERFORM cron.unschedule(existing_job_id);
  END LOOP;

  SELECT cron.schedule(
    'roadwatch-purge-expired-reports',
    '17 * * * *',
    'DELETE FROM public.reports WHERE expires_at < now() - interval ''24 hours'''
  )
  INTO scheduled_job_id;

  IF scheduled_job_id IS NULL THEN
    RAISE EXCEPTION 'pg_cron did not return a job ID for roadwatch-purge-expired-reports.'
      USING ERRCODE = '55000';
  END IF;
END;
$migration$;
