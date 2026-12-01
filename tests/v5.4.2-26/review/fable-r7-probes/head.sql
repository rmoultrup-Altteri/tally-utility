\set VERBOSITY terse
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u(x), 'B26-H' || x, pg_temp.u('c1'), pg_temp.u('d1'), true)
  FROM unnest(ARRAY['7a','7b','7c','7d','7e','7f','8a','8b','8c']) x;
CREATE FUNCTION pg_temp.try(p_label text, p_sql text, p_charge text DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    EXECUTE p_sql;
    v := 'admitted';
  EXCEPTION WHEN OTHERS THEN
    v := 'REFUSED ' || SQLSTATE || ' ' || left(SQLERRM, 210);
  END;
  IF p_charge IS NOT NULL THEN
    v := v || format('   [net %s off %s]', public.collections_late_fee_net(pg_temp.id(p_charge)), public.collections_late_fee_written_off(pg_temp.id(p_charge)));
  END IF;
  RAISE NOTICE 'PROBE %: %', p_label, v;
END $$;
-- rr(): several ledger rows in ONE statement, in the order given.
-- each element: name, entry it names (or -), amount, type, reference_type (or -), charge name (or -)
CREATE FUNCTION pg_temp.rr(VARIADIC p text[]) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason, reference_type, reference_id) VALUES '
         || string_agg(format('(%L, %L, %L, DATE ''2026-06-05'', %L, ''correction'', %s, %L, %L, %L, %L)',
                              pg_temp.id(p[i]), pg_temp.u('a1'), pg_temp.u('c1'), p[i + 3], p[i + 2],
                              pg_temp.id(nullif(p[i + 1], '-')), CASE WHEN p[i + 1] = '-' THEN NULL ELSE 'correction' END,
                              nullif(p[i + 4], '-'), pg_temp.id(nullif(p[i + 5], '-'))), ', ' ORDER BY i)
    FROM generate_series(1, cardinality(p), 6) i
$$;
GRANT EXECUTE ON FUNCTION pg_temp.try(text,text,text), pg_temp.rr(text[]) TO tally_app;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.try('H0 fixtures', concat_ws('; ', (SELECT string_agg(concat_ws('; ',
     pg_temp.dec('LH' || n, 'late_fee', 'c1', x, NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lh' || n),
     pg_temp.chg('CH' || n, 'c1', x, DATE '2026-04-01', 'LH' || n)), '; ' ORDER BY n)
     FROM unnest(ARRAY['7a','7b','7c','7d','7e','7f','8a','8b','8c']) WITH ORDINALITY AS u(x, n)),
   pg_temp.chg('CO8', 'c1', NULL, DATE '2026-04-01', NULL, 'miscellaneous'), pg_temp.chg('CO9', 'c1', NULL, DATE '2026-04-01', NULL, 'miscellaneous')));
