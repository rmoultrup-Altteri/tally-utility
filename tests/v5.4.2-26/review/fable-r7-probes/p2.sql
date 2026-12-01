\echo == D R10: the stated worst case, and what then moves
SELECT pg_temp.try('D0 CH1 posted (dp)', pg_temp.post('dp','CH1',5.00), 'CH1');
SELECT pg_temp.try('D1 one INSERT: R1 +5 ->T, W1 -5 wo ->R1, R2 +5 ->T, W2 -5 wo ->R2, T -5 ->dp',
  pg_temp.rr('dr1','dt','5.00','adjustment','-','-', 'dw1','dr1','-5.00','write_off','-','-', 'dr2','dt','5.00','adjustment','-','-', 'dw2','dr2','-5.00','write_off','-','-', 'dt','dp','-5.00','adjustment','-','-'), 'CH1');
SELECT pg_temp.try('D2 recover W1 (+5 recovery)', pg_temp.undo('x','dw1',5.00,'write_off_recovery'), 'CH1');
SELECT pg_temp.try('D2b recover one cent of W1', pg_temp.undo('x','dw1',0.01,'write_off_recovery'), 'CH1');
SELECT pg_temp.try('D3 post CH1 again', pg_temp.post('x','CH1',5.00), 'CH1');
SELECT pg_temp.try('D4 bill CH1 on a line (draft bill 0a)', pg_temp.line('0a','CH1',81), 'CH1');
SELECT pg_temp.try('D5 one INSERT, out of order: (C +5 recovery ->N), (N -5 ->?) cannot hang under a write-off: (C +5 rec -> dw1) listed with a later sibling', 
  pg_temp.rr('dc1','dw1','5.00','write_off_recovery','-','-', 'dz','dr1','-0.00','adjustment','-','-'), 'CH1');
SELECT pg_temp.try('D6 a negative row under R1 (to lower the figure)', pg_temp.undo('x','dr1',-5.00), 'CH1');
SELECT pg_temp.try('D7 a negative row under dp', pg_temp.undo('x','dp',-0.01), 'CH1');
SELECT pg_temp.try('D8 a negative row under W1 (adjustment)', pg_temp.undo('x','dw1',-0.01), 'CH1');
SELECT pg_temp.try('D9 a positive write_off under W1', pg_temp.undo('x','dw1',5.00,'write_off'), 'CH1');
SELECT pg_temp.try('D10 a positive adjustment under W1', pg_temp.undo('x','dw1',5.00), 'CH1');
\echo == E R10: everything in one statement, recoveries too (tries to stand $10 or more)
SELECT pg_temp.try('E0 CH2 posted (ep)', pg_temp.post('ep','CH2',5.00), 'CH2');
SELECT pg_temp.try('E1 one INSERT: C1 +5 rec ->W1, C2 +5 rec ->W2, R1 +5 ->T, W1 -5 ->R1, R2 +5 ->T, W2 -5 ->R2, T -5 ->ep  (T would hold +5)',
  pg_temp.rr('ec1','ew1','5.00','write_off_recovery','-','-', 'ec2','ew2','5.00','write_off_recovery','-','-', 'er1','et','5.00','adjustment','-','-', 'ew1','er1','-5.00','write_off','-','-', 'er2','et','5.00','adjustment','-','-', 'ew2','er2','-5.00','write_off','-','-', 'et','ep','-5.00','adjustment','-','-'), 'CH2');
SELECT pg_temp.try('E2 one INSERT: C1 +5 rec ->W1, R1 +5 ->T, W1 -5 ->R1, R2 +5 ->T, W2 -5 ->R2, T -5 ->ep  (one recovered inside the statement)',
  pg_temp.rr('ec1','ew1','5.00','write_off_recovery','-','-', 'er1','et','5.00','adjustment','-','-', 'ew1','er1','-5.00','write_off','-','-', 'er2','et','5.00','adjustment','-','-', 'ew2','er2','-5.00','write_off','-','-', 'et','ep','-5.00','adjustment','-','-'), 'CH2');
SELECT pg_temp.try('E3 then recover W2', pg_temp.undo('x','ew2',5.00,'write_off_recovery'), 'CH2');
SELECT pg_temp.try('E4 then post CH2 again', pg_temp.post('x','CH2',5.00), 'CH2');
SELECT (SELECT sum(amount) FROM public.account_ledger l WHERE public.ledger_tree_root(l.id) = pg_temp.id('ep')) AS ch2_tree_sum;
\echo == F R10 with two postings: first taken back, second standing; raise the first out of order
SELECT pg_temp.try('F0 CH3 posted (fp1), taken back (ft1), restored (fx1), restoration taken back (fv1); posted again (fp2)', concat_ws('; ',
  pg_temp.post('fp1','CH3',5.00), pg_temp.undo('ft1','fp1',-5.00), pg_temp.undo('fx1','ft1',5.00), pg_temp.undo('fv1','fx1',-5.00), pg_temp.post('fp2','CH3',5.00)), 'CH3');
SELECT pg_temp.try('F1 one INSERT: (R +5 ->N), (N -5 ->fx1)  [fx1 has nothing left: N alone is over -23''s cap]', pg_temp.rr('fr','fn','5.00','adjustment','-','-', 'fn','fx1','-5.00','adjustment','-','-'), 'CH3');
SELECT pg_temp.try('F2 one INSERT: (R +5 ->L), (L +5 ->fv1)  [positive under positive]', pg_temp.rr('fr2','fl','5.00','adjustment','-','-', 'fl','fv1','5.00','adjustment','-','-'), 'CH3');
SELECT pg_temp.try('F3 one INSERT: (N -5 ->L), (L +5 ->fv1)  [L is judged]', pg_temp.rr('fn3','fl3','-5.00','adjustment','-','-', 'fl3','fv1','5.00','adjustment','-','-'), 'CH3');
SELECT pg_temp.try('F4 one INSERT: (R +5 ->N), (N -5 ->L), (L +5 ->fv1)', pg_temp.rr('fr4','fn4','5.00','adjustment','-','-', 'fn4','fl4','-5.00','adjustment','-','-', 'fl4','fv1','5.00','adjustment','-','-'), 'CH3');
SELECT pg_temp.try('F5 one INSERT: (R +5 ->N), (N -5 ->fp2), second posting standing: nets nothing', pg_temp.rr('fr5','fn5','5.00','adjustment','-','-', 'fn5','fp2','-5.00','adjustment','-','-'), 'CH3');
SELECT pg_temp.try('F6 one INSERT: (R +5.01 ->N), (N -5 ->fp2)', pg_temp.rr('fr6','fn6','5.01','adjustment','-','-', 'fn6','fp2','-5.00','adjustment','-','-'), 'CH3');
\echo == G R10 with the other route: a line on a bill, then out-of-order rows
SELECT pg_temp.try('G0 CH4 posted (gp), taken back (gu), restored (gx), posting taken back again (gv); billed on draft 0a', concat_ws('; ',
  pg_temp.post('gp','CH4',5.00), pg_temp.undo('gu','gp',-5.00), pg_temp.undo('gx','gu',5.00), pg_temp.undo('gv','gp',-5.00), pg_temp.line('0a','CH4',82)), 'CH4');
SELECT pg_temp.try('G1 control: +5 under gv (parent first)', pg_temp.undo('x','gv',5.00), 'CH4');
SELECT pg_temp.try('G2 one INSERT: (R +5 ->N), (N -5 ->gx)', pg_temp.rr('gr','gn','5.00','adjustment','-','-', 'gn','gx','-5.00','adjustment','-','-'), 'CH4');
SELECT pg_temp.try('G3 one INSERT: (R +5 ->N), (N -3 ->gr)', pg_temp.rr('gr3','gn3','5.00','adjustment','-','-', 'gn3','gr','-3.00','adjustment','-','-'), 'CH4');
\echo == H R10 on a waived charge
SELECT pg_temp.try('H1 CH5 posted (hp), taken back (hu), restored (hx), taken back (hv); then waived', concat_ws('; ',
  pg_temp.post('hp','CH5',5.00), pg_temp.undo('hu','hp',-5.00), pg_temp.undo('hx','hu',5.00), pg_temp.undo('hv','hp',-5.00),
  format($q$UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'probe' WHERE id = %L$q$, pg_temp.id('CH5'))), 'CH5');
SELECT pg_temp.try('H2 control: +5 under hv', pg_temp.undo('x','hv',5.00), 'CH5');
SELECT pg_temp.try('H3 one INSERT: (R +5 ->N), (N -5 ->hx)', pg_temp.rr('hr','hn','5.00','adjustment','-','-', 'hn','hx','-5.00','adjustment','-','-'), 'CH5');
SELECT pg_temp.try('H4 one INSERT: (R +5 ->T), (W -5 wo ->R), (R2 +5 ->T), (T -5 ->hr): written off on a waived charge', pg_temp.rr('hr1','ht','5.00','adjustment','-','-', 'hw1','hr1','-5.00','write_off','-','-', 'hr2','ht','5.00','adjustment','-','-', 'ht','hr','-5.00','adjustment','-','-'), 'CH5');
\echo == I isolation: an out-of-order group outside READ COMMITTED
ROLLBACK;
