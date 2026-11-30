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
\echo == G1 a write-off several levels down
SELECT pg_temp.try('G1a post', pg_temp.post('g1p','CG1',5.00),'CG1');
SELECT pg_temp.try('G1b take back -5', pg_temp.undo('g1u','g1p',-5.00),'CG1');
SELECT pg_temp.try('G1c restore +5', pg_temp.undo('g1x','g1u',5.00),'CG1');
SELECT pg_temp.try('G1d write_off -5 naming the restoring row', pg_temp.undo('g1w','g1x',-5.00,'write_off'),'CG1');
SELECT pg_temp.try('G1e post again', pg_temp.post('x1','CG1',5.00),'CG1');
SELECT pg_temp.try('G1f line', pg_temp.line('0a','CG1',60),'CG1');
SELECT pg_temp.try('G1g recovery +5', pg_temp.undo('g1r','g1w',5.00,'write_off_recovery'),'CG1');
SELECT pg_temp.try('G1h adjustment -5 on recovery', pg_temp.undo('g1a','g1r',-5.00),'CG1');
SELECT pg_temp.try('G1i post again', pg_temp.post('x2','CG1',5.00),'CG1');
SELECT pg_temp.try('G1j nsf +5 restoring that take-back (beneath write-off)', pg_temp.undo('g1b','g1a',5.00,'nsf'),'CG1');
SELECT pg_temp.try('G1k post again', pg_temp.post('x3','CG1',5.00),'CG1');
SELECT pg_temp.try('G1l second recovery +0.01 on the write-off', pg_temp.undo('x4','g1w',0.01,'write_off_recovery'),'CG1');
SELECT pg_temp.try('G1m adjustment -5 on g1b; then -5 on g1x?', pg_temp.undo('g1c','g1b',-5.00),'CG1');
SELECT pg_temp.try('G1n take back g1x again -5 (cap)', pg_temp.undo('x5','g1x',-5.00),'CG1');
\echo == G2 positive write-off, its negative recovery, and below
SELECT pg_temp.try('G2a post', pg_temp.post('g2p','CG2',5.00),'CG2');
SELECT pg_temp.try('G2b take back -5', pg_temp.undo('g2u','g2p',-5.00),'CG2');
SELECT pg_temp.try('G2c positive write_off +2 under take-back', pg_temp.undo('g2w','g2u',2.00,'write_off'),'CG2');
SELECT pg_temp.try('G2d negative write_off under the positive write_off', pg_temp.undo('x','g2w',-2.00,'write_off'),'CG2');
SELECT pg_temp.try('G2e negative recovery -2 under the positive write_off', pg_temp.undo('g2r','g2w',-2.00,'write_off_recovery'),'CG2');
SELECT pg_temp.try('G2f line now (nothing held)', pg_temp.line('0a','CG2',61),'CG2');
SELECT pg_temp.try('G2f2 remove that line', format('DELETE FROM public.invoice_line_items WHERE adhoc_charge_id = %L', pg_temp.id('CG2')),'CG2');
SELECT pg_temp.try('G2g positive adjustment +2 under that negative recovery', pg_temp.undo('g2a','g2r',2.00),'CG2');
SELECT pg_temp.try('G2h negative write_off -2 on g2a', pg_temp.undo('g2n','g2a',-2.00,'write_off'),'CG2');
SELECT pg_temp.try('G2i post again', pg_temp.post('x','CG2',5.00),'CG2');
SELECT pg_temp.try('G2j restore +3 of take-back', pg_temp.undo('g2x','g2u',3.00),'CG2');
SELECT pg_temp.try('G2k restore +0.01 more', pg_temp.undo('x','g2u',0.01),'CG2');
SELECT pg_temp.try('G2l recovery +2 of g2n', pg_temp.undo('g2rr','g2n',2.00,'write_off_recovery'),'CG2');
SELECT pg_temp.try('G2m recovery +0.01 more', pg_temp.undo('x','g2n',0.01,'write_off_recovery'),'CG2');
\echo == G3 two postings
SELECT pg_temp.try('G3a post', pg_temp.post('g3p','CG3',5.00),'CG3');
SELECT pg_temp.try('G3b take back', pg_temp.undo('g3u','g3p',-5.00),'CG3');
SELECT pg_temp.try('G3c post again', pg_temp.post('g3q','CG3',5.00),'CG3');
SELECT pg_temp.try('G3d write off -3 of second', pg_temp.undo('g3w','g3q',-3.00,'write_off'),'CG3');
SELECT pg_temp.try('G3e restore first +0.01', pg_temp.undo('x','g3u',0.01),'CG3');
SELECT pg_temp.try('G3f take back -2 of second', pg_temp.undo('g3v','g3q',-2.00),'CG3');
SELECT pg_temp.try('G3g restore first +2.01', pg_temp.undo('x','g3u',2.01),'CG3');
SELECT pg_temp.try('G3h restore first +2', pg_temp.undo('g3x','g3u',2.00),'CG3');
SELECT pg_temp.try('G3i recovery +3', pg_temp.undo('g3r','g3w',3.00,'write_off_recovery'),'CG3');
SELECT pg_temp.try('G3j adjustment -3 on recovery', pg_temp.undo('g3a','g3r',-3.00),'CG3');
SELECT pg_temp.try('G3k restore second take-back +2', pg_temp.undo('x','g3v',2.00),'CG3');
SELECT pg_temp.try('G3l third posting', pg_temp.post('x','CG3',5.00),'CG3');
SELECT pg_temp.try('G3m second recovery +3', pg_temp.undo('g3rb','g3w',3.00,'write_off_recovery'),'CG3');
SELECT pg_temp.try('G3n third recovery +0.01', pg_temp.undo('x','g3w',0.01,'write_off_recovery'),'CG3');
\echo == G4 NaN and friends
SELECT pg_temp.try('G4a NaN charge', format($q$INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id)
            VALUES (%L, 'B26-GNAN', %L, 'penalty', 'nan', 'NaN', 'regulated', DATE '2026-04-01', %L, %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('8c'), pg_temp.id('LG9')));
SELECT pg_temp.try('G4b Infinity charge', format($q$INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id)
            VALUES (%L, 'B26-GINF', %L, 'late_fee', 'inf', 'Infinity', 'regulated', DATE '2026-04-01', %L, %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('8c'), pg_temp.id('LG9')));
SELECT pg_temp.try('G4c amount of a pending late fee updated to NaN', format($q$UPDATE public.adhoc_charges SET amount = 'NaN' WHERE id = %L$q$, pg_temp.id('CG4')));
SELECT pg_temp.try('G4d post CG4, write off', concat_ws('; ', pg_temp.post('g4p','CG4',5.00), pg_temp.undo('g4w','g4p',-5.00,'write_off')),'CG4');
SELECT pg_temp.try('G4e NaN recovery beneath the write-off', pg_temp.undo('x','g4w','NaN','write_off_recovery'),'CG4');
SELECT pg_temp.try('G4f take-back of NaN on a posting', concat_ws('; ', pg_temp.post('g4q','CG5',5.00), pg_temp.undo('x','g4q','NaN')),'CG5');
SELECT pg_temp.try('G4g -5 take-back then NaN restore', concat_ws('; ', pg_temp.post('g4q','CG5',5.00), pg_temp.undo('g4u','g4q',-5.00), pg_temp.undo('x','g4u','NaN')),'CG5');
\echo == G5 the tree's own charge
SELECT pg_temp.try('G5a post CG6, take back', concat_ws('; ', pg_temp.post('g6p','CG6',5.00), pg_temp.undo('g6u','g6p',-5.00)),'CG6');
SELECT pg_temp.try('G5b restore naming CG7 (standing other late fee)', pg_temp.undoref('x','g6u',1.00,'adjustment','adhoc_charge',pg_temp.id('CG7')),'CG6');
SELECT pg_temp.try('G5c restore naming adhoc_charge with NULL id', pg_temp.undoref('x','g6u',1.00,'adjustment','adhoc_charge',NULL),'CG6');
SELECT pg_temp.try('G5d restore naming own charge', pg_temp.undoref('g6x','g6u',1.00,'adjustment','adhoc_charge',pg_temp.id('CG6')),'CG6');
SELECT pg_temp.try('G5e write off -1 naming own charge', pg_temp.undoref('g6w','g6x',-1.00,'write_off','adhoc_charge',pg_temp.id('CG6')),'CG6');
SELECT pg_temp.try('G5f recovery naming CG7', pg_temp.undoref('x','g6w',1.00,'write_off_recovery','adhoc_charge',pg_temp.id('CG7')),'CG6');
SELECT pg_temp.try('G5g recovery naming own charge', pg_temp.undoref('g6r','g6w',1.00,'write_off_recovery','adhoc_charge',pg_temp.id('CG6')),'CG6');
SELECT pg_temp.try('G5h negative row in tree naming CG7', pg_temp.undoref('x','g6r',-1.00,'adjustment','adhoc_charge',pg_temp.id('CG7')),'CG6');
SELECT pg_temp.try('G5i restore naming an invoice (another reference type)', pg_temp.undoref('g6y','g6u',1.00,'adjustment','invoice',pg_temp.u('7a')),'CG6');
\echo == G6 one statement, several rows
SELECT pg_temp.try('G6a two postings of CG7 in one INSERT', format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
   VALUES (%1$L, %3$L, %4$L, DATE '2026-06-05', 'late_fee', 'late fee', 5.00, 'adhoc_charge', %5$L), (%2$L, %3$L, %4$L, DATE '2026-06-05', 'late_fee', 'late fee', 5.00, 'adhoc_charge', %5$L)$q$,
   pg_temp.id('g7p1'), pg_temp.id('g7p2'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CG7')),'CG7');
SELECT pg_temp.try('G6b post CG7 once', pg_temp.post('g7p','CG7',5.00),'CG7');
SELECT pg_temp.try('G6c take-back -5 and two +5 restorations in one INSERT', format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason)
   VALUES (%1$L, %4$L, %5$L, DATE '2026-06-05', 'adjustment', 'c', -5.00, %6$L, 'c'), (%2$L, %4$L, %5$L, DATE '2026-06-05', 'adjustment', 'c', 5.00, %1$L, 'c'), (%3$L, %4$L, %5$L, DATE '2026-06-05', 'adjustment', 'c', 5.00, %1$L, 'c')$q$,
   pg_temp.id('g7u'), pg_temp.id('g7x1'), pg_temp.id('g7x2'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('g7p')),'CG7');
SELECT pg_temp.try('G6d waive CG8 after posting; then write-off and its recovery in one INSERT', concat_ws('; ', pg_temp.post('g8p','CG8',5.00),
   format($q$UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'probe' WHERE id = %L$q$, pg_temp.id('CG8')),
   format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason)
   VALUES (%1$L, %3$L, %4$L, DATE '2026-06-05', 'write_off', 'c', -5.00, %5$L, 'c'), (%2$L, %3$L, %4$L, DATE '2026-06-05', 'write_off_recovery', 'c', 5.00, %1$L, 'c')$q$,
   pg_temp.id('g8w'), pg_temp.id('g8r'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('g8p'))),'CG8');
SELECT pg_temp.try('G6e the recovery alone, for the waived charge', concat_ws('; ', pg_temp.undo('g8w2','g8p',-5.00,'write_off'), pg_temp.undo('x','g8w2',5.00,'write_off_recovery')),'CG8');
ROLLBACK;
