BEGIN;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SET LOCAL search_path = extensions, public;
SELECT no_plan();

INSERT INTO auth.users (id, email)
VALUES ('88888888-8888-4888-8888-888888888888', 'rw-serializable@example.test')
ON CONFLICT (id) DO NOTHING;

SELECT throws_ok(
  $$INSERT INTO public.reports (reporter_id, category, location, note)
    VALUES (
      '88888888-8888-4888-8888-888888888888',
      'police',
      extensions.st_setsrid(extensions.st_makepoint(-122.084057, 37.421999), 4326)::extensions.geography,
      'serializable-must-fail'
    )$$,
  '0A000',
  'RoadWatch report rate limiting requires READ COMMITTED transaction isolation.',
  'report inserts fail closed under SERIALIZABLE isolation'
);

SELECT * FROM finish();
ROLLBACK;
