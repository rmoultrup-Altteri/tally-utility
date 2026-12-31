-- Run AS OWNER, on its own fresh clone with frozen r10 applied.
-- No role changes, COPY, external includes, or psql variable interpolation.
-- Codex r10 probe 02. NOT EXECUTED by reviewer.
-- Direct comparator observations; these do not claim tariff insertion success.
\set ON_ERROR_STOP on
BEGIN;
DO $probe$
DECLARE
  base jsonb;
  l jsonb;
  t jsonb;
  c record;
  result text[];
BEGIN
  SELECT terms INTO STRICT base FROM public.disconnect_rules
    WHERE state_code = 'TX' AND service_type = 'gas'
      AND owner_types = ARRAY['cooperative','investor_owned']::text[]
      AND customer_class = 'residential' AND ground = 'nonpayment'
      AND effective_from = DATE '2023-12-05';
  RAISE NOTICE 'SETUP COMPLETE: seeded residential terms found';
  FOR c IN SELECT * FROM (VALUES
    ('EARLIEST_CALENDAR_EQUIVALENT', 'earliest', 'calendar_days', 'after_due', 6, 'after_delinquent', 5),
    ('EARLIEST_CALENDAR_TOO_SHORT', 'earliest', 'calendar_days', 'after_due', 6, 'after_delinquent', 4),
    ('EARLIEST_ZERO_VS_ONE', 'earliest', 'calendar_days', 'after_due', 1, 'after_due', 0),
    ('EARLIEST_CALENDAR_SAME_COUNT', 'earliest', 'calendar_days', 'after_due', 5, 'after_delinquent', 5),
    ('EARLIEST_WORKING_SHORT', 'earliest', 'working_days', 'after_delinquent', 5, 'after_due', 5),
    ('EARLIEST_WORKING_SUFFICIENT', 'earliest', 'working_days', 'after_delinquent', 5, 'after_due', 6),
    ('EARLIEST_WORKING_REVERSE_SHORT', 'earliest', 'working_days', 'after_due', 6, 'after_delinquent', 5),
    ('MEDICAL_CALENDAR_EQUIVALENT', 'medical', 'calendar_days', 'due_date', 6, 'delinquent_day', 5),
    ('MEDICAL_CALENDAR_TOO_SHORT', 'medical', 'calendar_days', 'due_date', 6, 'delinquent_day', 4),
    ('MEDICAL_WORKING_REVERSE_SHORT', 'medical', 'working_days', 'due_date', 6, 'delinquent_day', 5),
    ('MEDICAL_WORKING_SHORT', 'medical', 'working_days', 'delinquent_day', 5, 'due_date', 5),
    ('MEDICAL_WORKING_SUFFICIENT', 'medical', 'working_days', 'delinquent_day', 5, 'due_date', 6),
    ('MEDICAL_CUTOFF_EQUAL', 'medical', 'calendar_days', 'cutoff_date', 2, 'cutoff_date', 2),
    ('MEDICAL_CUTOFF_LATER', 'medical', 'calendar_days', 'cutoff_date', 2, 'cutoff_date', 1),
    ('MEDICAL_CUTOFF_TOO_SHORT', 'medical', 'calendar_days', 'cutoff_date', 2, 'cutoff_date', 3),
    ('MEDICAL_UNTIL_CUTOFF', 'medical', 'calendar_days', 'delinquent_day', 5, 'cutoff_date', 0)
  ) AS cases(label, part, unit, law_anchor, law_count, tariff_anchor, tariff_count) LOOP
    BEGIN
      l := base;
      IF c.part = 'earliest' THEN
        l := jsonb_set(l, '{earliest}', jsonb_build_object('kind', c.law_anchor, 'count', c.law_count, 'unit', c.unit, 'citation', 'synthetic comparison control'));
        t := jsonb_set(l, '{earliest}', jsonb_build_object('kind', c.tariff_anchor, 'count', c.tariff_count, 'unit', c.unit));
      ELSE
        l := jsonb_set(l, '{medical,file_within}', jsonb_build_object('from', c.law_anchor, 'count', c.law_count, 'unit', c.unit));
        t := jsonb_set(l, '{medical,file_within}', jsonb_build_object('from', c.tariff_anchor, 'count', c.tariff_count, 'unit', c.unit));
      END IF;
      t := jsonb_set(t, '{notices,kind}', '"steps"');
      result := public.disconnect_tariff_compare(jsonb_build_object('terms', t), jsonb_build_array(jsonb_build_object('terms', l)));
      RAISE NOTICE '% SQLSTATE=00000 objections=%', c.label, result;
      IF c.label LIKE '%SHORT' OR c.label = 'EARLIEST_ZERO_VS_ONE' THEN
        IF NOT EXISTS (SELECT 1 FROM unnest(result) AS x(msg) WHERE msg LIKE c.part || ':%') THEN
          RAISE EXCEPTION 'FAIL %: expected % objection, got %', c.label, c.part, result;
        END IF;
      ELSIF result IS DISTINCT FROM ARRAY[]::text[] THEN
        RAISE EXCEPTION 'FAIL %: expected empty objections, got %', c.label, result;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE '% SQLSTATE=% MESSAGE=%', c.label, SQLSTATE, SQLERRM;
      RAISE;
    END;
  END LOOP;
  FOR c IN SELECT * FROM (VALUES (20, true), (21, false), (22, false)) AS cases(day, refused) LOOP
    l := jsonb_set(base, '{earliest}', '{"kind":"day_of_month","day":21,"citation":"synthetic control"}');
    t := jsonb_set(l, '{earliest}', jsonb_build_object('kind', 'day_of_month', 'day', c.day));
    t := jsonb_set(t, '{notices,kind}', '"steps"');
    result := public.disconnect_tariff_compare(jsonb_build_object('terms', t), jsonb_build_array(jsonb_build_object('terms', l)));
    RAISE NOTICE 'DAY_OF_MONTH % SQLSTATE=00000 objections=%', c.day, result;
    IF c.refused THEN
      IF NOT EXISTS (SELECT 1 FROM unnest(result) AS x(msg) WHERE msg LIKE 'earliest:%') THEN
        RAISE EXCEPTION 'FAIL day %: expected earliest objection, got %', c.day, result;
      END IF;
    ELSIF result IS DISTINCT FROM ARRAY[]::text[] THEN
      RAISE EXCEPTION 'FAIL day %: expected empty objections, got %', c.day, result;
    END IF;
  END LOOP;
  RAISE NOTICE 'CODEX R10 PROBE 02: ALL COMPARATOR ASSERTIONS PASSED';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'PROBE FAILED SQLSTATE=% MESSAGE=%', SQLSTATE, SQLERRM;
  RAISE;
END $probe$;
ROLLBACK;
