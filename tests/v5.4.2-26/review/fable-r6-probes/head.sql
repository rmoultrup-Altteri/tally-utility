RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u(x), 'B26-G' || x, pg_temp.u('c1'), pg_temp.u('d1'), true)
  FROM unnest(ARRAY['7a','7b','7c','7d','7e','7f','8a','8b','8c']) x;
CREATE FUNCTION pg_temp.try(p_label text, p_sql text, p_charge text DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    EXECUTE p_sql;
    v := 'admitted';
  EXCEPTION WHEN OTHERS THEN
    v := 'REFUSED ' || SQLSTATE || ' ' || left(SQLERRM, 170);
  END;
  IF p_charge IS NOT NULL THEN
    v := v || format('   [net %s off %s]', public.collections_late_fee_net(pg_temp.id(p_charge)), public.collections_late_fee_written_off(pg_temp.id(p_charge)));
  END IF;
  RAISE NOTICE 'PROBE %: %', p_label, v;
END $$;
CREATE FUNCTION pg_temp.undoref(p_name text, p_of text, p_amount numeric, p_type text, p_reftype text, p_ref uuid) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason, reference_type, reference_id)
                   VALUES (%L, %L, %L, DATE '2026-06-05', %L, 'correction', %s, %L, 'correction', %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u('c1'), p_type, p_amount, pg_temp.id(p_of), p_reftype, p_ref)
$$;
GRANT EXECUTE ON FUNCTION pg_temp.try(text,text,text), pg_temp.undoref(text,text,numeric,text,text,uuid) TO tally_app;
GRANT EXECUTE ON FUNCTION public.collections_late_fee_net(uuid) TO tally_app;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.try('G0 fixtures', (SELECT string_agg(concat_ws('; ',
     pg_temp.dec('LG' || n, 'late_fee', 'c1', x, NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lg' || n),
     pg_temp.chg('CG' || n, 'c1', x, DATE '2026-04-01', 'LG' || n)), '; ' ORDER BY n)
     FROM unnest(ARRAY['7a','7b','7c','7d','7e','7f','8a','8b','8c']) WITH ORDINALITY AS u(x, n)));
