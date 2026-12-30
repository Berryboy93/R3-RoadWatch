-- Enable pg_cron only in a database where this operation is explicitly approved.
-- Supabase documents this extension installation and grants for its Cron module.
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
GRANT USAGE ON SCHEMA cron TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA cron TO postgres;
