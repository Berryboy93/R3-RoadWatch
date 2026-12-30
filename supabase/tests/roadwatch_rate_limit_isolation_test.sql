BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL search_path = extensions, public;
SELECT no_plan();

INSERT INTO auth.users (id, email)
VALUES ('77777777-7777-4777-8777-777777777777', 'rw-isolation@example.test')
ON CONFLICT (id) DO NOTHING;

SELECT throws_ok(
  $$INSERT INTO public.reports (reporter_id, category, location, note)
    VALUES (
      '77777777-7777-4777-8777-777777777777',
      'police',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
      'repeatable-read-must-fail'
    )$$,
  '0A000',
  'RoadWatch report rate limiting requires READ COMMITTED transaction isolation.',
  'report inserts fail closed outside READ COMMITTED isolation'
);

SELECT * FROM finish();
ROLLBACK;
