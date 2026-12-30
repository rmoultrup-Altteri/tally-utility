-- Source-only, not executed. Owner; fresh clone with frozen r4 applied.
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL READ COMMITTED;
DO $probe$
BEGIN
  BEGIN
    PERFORM public.assert_rule_read_committed('Codex r4 isolation probe');
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'isolation READ COMMITTED: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'isolation READ COMMITTED: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'acceptance isolation gate: ACCEPTED SQLSTATE=00000';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'acceptance isolation gate: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.collections_subject_lock(
      '00000000-0000-4000-8000-0000000037a1'::uuid,
      'disconnect_order', '00000000-0000-4000-8000-0000000037c1'::uuid,
      NULL, '00000000-0000-4000-8000-0000000037d1'::uuid, NULL,
      'Codex visit lock isolation probe');
    RAISE NOTICE 'visit subject lock: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'visit subject lock: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
END;
$probe$;
ROLLBACK;
BEGIN ISOLATION LEVEL REPEATABLE READ;
DO $probe$
BEGIN
  BEGIN
    PERFORM public.assert_rule_read_committed('Codex r4 isolation probe');
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'isolation REPEATABLE READ: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'isolation REPEATABLE READ: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'acceptance isolation gate: ACCEPTED SQLSTATE=00000';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'acceptance isolation gate: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.collections_subject_lock(
      '00000000-0000-4000-8000-0000000037a1'::uuid,
      'disconnect_order', '00000000-0000-4000-8000-0000000037c1'::uuid,
      NULL, '00000000-0000-4000-8000-0000000037d1'::uuid, NULL,
      'Codex visit lock isolation probe');
    RAISE NOTICE 'visit subject lock: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'visit subject lock: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
END;
$probe$;
ROLLBACK;
BEGIN ISOLATION LEVEL SERIALIZABLE;
DO $probe$
BEGIN
  BEGIN
    PERFORM public.assert_rule_read_committed('Codex r4 isolation probe');
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'isolation SERIALIZABLE: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'isolation SERIALIZABLE: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'acceptance isolation gate: ACCEPTED SQLSTATE=00000';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'acceptance isolation gate: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.collections_subject_lock(
      '00000000-0000-4000-8000-0000000037a1'::uuid,
      'disconnect_order', '00000000-0000-4000-8000-0000000037c1'::uuid,
      NULL, '00000000-0000-4000-8000-0000000037d1'::uuid, NULL,
      'Codex visit lock isolation probe');
    RAISE NOTICE 'visit subject lock: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'visit subject lock: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
END;
$probe$;
ROLLBACK;
BEGIN ISOLATION LEVEL READ UNCOMMITTED;
DO $probe$
BEGIN
  BEGIN
    PERFORM public.assert_rule_read_committed('Codex r4 isolation probe');
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'isolation READ UNCOMMITTED: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'isolation READ UNCOMMITTED: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.suspense_require_read_committed('Codex r4 acceptance isolation probe');
    RAISE NOTICE 'acceptance isolation gate: ACCEPTED SQLSTATE=00000';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'acceptance isolation gate: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  BEGIN
    PERFORM public.collections_subject_lock(
      '00000000-0000-4000-8000-0000000037a1'::uuid,
      'disconnect_order', '00000000-0000-4000-8000-0000000037c1'::uuid,
      NULL, '00000000-0000-4000-8000-0000000037d1'::uuid, NULL,
      'Codex visit lock isolation probe');
    RAISE NOTICE 'visit subject lock: ACCEPTED';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'visit subject lock: SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
END;
$probe$;
ROLLBACK;
