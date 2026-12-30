# R3 RoadWatch optional report retention

`20261228041000_report_retention.sql` intentionally lives outside
`supabase/migrations/`. A normal `supabase db reset` will not enable `pg_cron` or
create this job automatically.

## Required prerequisite

Before applying the scheduling SQL to any database, explicitly confirm that
`pg_cron` is available and approved for that database. Supabase's documented
installation sequence is in `enable_pg_cron.sql`:

1. `CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog`.
2. Grant `USAGE` on schema `cron` to `postgres`.
3. Grant privileges on the `cron` tables to `postgres`.

That file changes the target database. The CI workflow runs it only in its
throwaway local Supabase database. It must not be run against the hosted
RoadWatch project without a separately approved production change.

## Schedule

After the prerequisite has been verified, apply
`20261228041000_report_retention.sql` using the authorized database owner. It
checks for the extension, `cron.job`, `cron.schedule(text,text,text)`, and
`cron.unschedule(bigint)` before changing the schedule. It replaces only jobs
named `roadwatch-purge-expired-reports` in the current database and leaves unrelated cron
jobs untouched.

The job runs hourly at minute 17 and deletes rows only when `expires_at` is
more than 24 hours in the past. Police reports expire after 30 minutes, hazard
reports after 60 minutes, and camera reports have `expires_at IS NULL`; camera
rows are not deleted by this predicate. The hardening migration adds a partial
index on non-NULL `expires_at` values to support the cleanup range scan.

Finally apply `verify_retention_job.sql`. It fails unless exactly one job with that name exists for the current database and it is active with the expected schedule and command.

## Safety

- Confirm the target database before executing either SQL file.
- Do not use `supabase db query --remote` as part of the local CI workflow.
- Do not use `supabase test db --remote` for this test suite. The CLI enables
  pgTAP and drops it again after hosted test runs.
- Enabling pg_cron and scheduling the job are distinct database changes. Both
  require their own review and approval for a hosted database.
