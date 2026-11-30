\echo == G4 NaN rows in a tree
SELECT pg_temp.try('G4d post CG4, write off', concat_ws('; ', pg_temp.post('g4p','CG4',5.00), pg_temp.undo('g4w','g4p',-5.00,'write_off')),'CG4');
SELECT pg_temp.try('G4e NaN recovery beneath the write-off', replace(pg_temp.undo('x','g4w',77.77,'write_off_recovery'),'77.77','''NaN'''),'CG4');
SELECT pg_temp.try('G4f NaN take-back on a posting', concat_ws('; ', pg_temp.post('g4q','CG5',5.00), replace(pg_temp.undo('x','g4q',77.77),'77.77','''NaN''')),'CG5');
SELECT pg_temp.try('G4g -5 take-back then NaN restore', concat_ws('; ', pg_temp.post('g4q','CG5',5.00), pg_temp.undo('g4u','g4q',-5.00), replace(pg_temp.undo('x','g4u',77.77),'77.77','''NaN''')),'CG5');
SELECT pg_temp.try('G4h NaN posting of a $5 charge', replace(pg_temp.post('x','CG5',77.77),'77.77','''NaN'''),'CG5');
\echo == G7 a tree at the 1000 bound
\timing on
DO $$
DECLARE i int; v_prev uuid := pg_temp.id('g7d1'); v_id uuid; t0 timestamptz := clock_timestamp();
BEGIN
  EXECUTE pg_temp.post('g7d1','CG1',5.00);
  FOR i IN 2..997 LOOP
    v_id := pg_temp.id('g7d' || i);
    EXECUTE pg_temp.undo('g7d' || i, 'g7d' || (i-1), CASE WHEN i % 2 = 0 THEN -5.00 ELSE 5.00 END);
  END LOOP;
  RAISE NOTICE 'PROBE G7a chain of 997 built in % (net %, off %)', clock_timestamp() - t0, public.collections_late_fee_net(pg_temp.id('CG1')), public.collections_late_fee_written_off(pg_temp.id('CG1'));
END $$;
SELECT pg_temp.try('G7b write_off -5 at depth 998', pg_temp.undo('g7d998','g7d997',-5.00,'write_off'),'CG1');
SELECT pg_temp.try('G7c post again', pg_temp.post('x','CG1',5.00),'CG1');
SELECT pg_temp.try('G7d line', pg_temp.line('0a','CG1',70),'CG1');
SELECT pg_temp.try('G7e recovery +5 at depth 999', pg_temp.undo('g7d999','g7d998',5.00,'write_off_recovery'),'CG1');
SELECT pg_temp.try('G7f adjustment -5 on the recovery at depth 1000', pg_temp.undo('g7d1000','g7d999',-5.00),'CG1');
SELECT pg_temp.try('G7g post again', pg_temp.post('x','CG1',5.00),'CG1');
SELECT pg_temp.try('G7h line', pg_temp.line('0a','CG1',71),'CG1');
SELECT pg_temp.try('G7i restore at depth 1001', pg_temp.undo('x','g7d1000',5.00),'CG1');
SELECT pg_temp.try('G7j second recovery at depth 999', pg_temp.undo('g7d999b','g7d998',5.00,'write_off_recovery'),'CG1');
SELECT pg_temp.try('G7k write_off -5 at depth 1000 on that recovery', pg_temp.undo('g7d1000b','g7d999b',-5.00,'write_off'),'CG1');
SELECT pg_temp.try('G7l post again', pg_temp.post('x','CG1',5.00),'CG1');
SELECT public.collections_late_fee_written_off(pg_temp.id('CG1')), public.collections_late_fee_net(pg_temp.id('CG1'));
SELECT public.collections_ledger_beneath_write_off(pg_temp.id('g7d1000')), public.collections_ledger_beneath_write_off(pg_temp.id('g7d997'));
\timing off
ROLLBACK;
