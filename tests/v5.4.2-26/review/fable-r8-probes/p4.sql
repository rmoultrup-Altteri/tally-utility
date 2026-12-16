\echo == J $15 from $5 (three pairs before the take-back)
SELECT pg_temp.try('J0 CH6 posted (jp)', pg_temp.post('jp','CH6',5.00), 'CH6');
SELECT pg_temp.try('J1 one INSERT: three (R +5 ->T, W -5 wo ->R), then T -5 ->jp',
  pg_temp.rr('jr1','jt','5.00','adjustment','-','-', 'jw1','jr1','-5.00','write_off','-','-', 'jr2','jt','5.00','adjustment','-','-', 'jw2','jr2','-5.00','write_off','-','-', 'jr3','jt','5.00','adjustment','-','-', 'jw3','jr3','-5.00','write_off','-','-', 'jt','jp','-5.00','adjustment','-','-'), 'CH6');
SELECT pg_temp.try('J2 recover one cent of W1', pg_temp.undo('x','jw1',0.01,'write_off_recovery'), 'CH6');
SELECT pg_temp.try('J3 post CH6 again', pg_temp.post('x','CH6',5.00), 'CH6');
SELECT pg_temp.try('J4 bill CH6 on a line', pg_temp.line('0a','CH6',83), 'CH6');
SELECT pg_temp.try('J5 +0.01 adjustment under jt', pg_temp.undo('x','jt',0.01), 'CH6');
\echo == K a write-off on a fee billed on a line
SELECT pg_temp.try('K0 CH7 posted (kp), taken back (ku), restored (kx), posting taken back again (kv); billed on draft 0a', concat_ws('; ',
  pg_temp.post('kp','CH7',5.00), pg_temp.undo('ku','kp',-5.00), pg_temp.undo('kx','ku',5.00), pg_temp.undo('kv','kp',-5.00), pg_temp.line('0a','CH7',84)), 'CH7');
SELECT pg_temp.try('K1 one INSERT: (R +5 ->N), (N -5 ->kx)', pg_temp.rr('kr','kn','5.00','adjustment','-','-', 'kn','kx','-5.00','adjustment','-','-'), 'CH7');
SELECT pg_temp.try('K2 one INSERT: (R1 +5 ->T), (W -5 wo ->R1), (R2 +5 ->T), (T -5 ->kr)', pg_temp.rr('kr1','kt','5.00','adjustment','-','-', 'kw1','kr1','-5.00','write_off','-','-', 'kr2','kt','5.00','adjustment','-','-', 'kt','kr','-5.00','adjustment','-','-'), 'CH7');
\echo == L the entry is written, its ancestor is later (root not found)
SELECT pg_temp.try('L0 CH8 posted (lp), taken back (lu)', concat_ws('; ', pg_temp.post('lp','CH8',5.00), pg_temp.undo('lu','lp',-5.00)), 'CH8');
SELECT pg_temp.try('L1 one INSERT: (M -1 ->N), (X +1 ->M naming CO8), (N +1 ->lu)', pg_temp.rr('lm','ln','-1.00','adjustment','-','-', 'lx','lm','1.00','adjustment','adhoc_charge','CO8', 'ln','lu','1.00','adjustment','-','-'), 'CH8');
SELECT pg_temp.try('L2 same, X naming the tree''s own CH8', pg_temp.rr('lm2','ln2','-1.00','adjustment','-','-', 'lx2','lm2','1.00','adjustment','adhoc_charge','CH8', 'ln2','lu','1.00','adjustment','-','-'), 'CH8');
SELECT pg_temp.try('L3 same, X negative naming CO8 under a positive M: (M +1 ->N), (X -1 ->M CO8), (N -1 ->lp)', pg_temp.rr('lm3','ln3','1.00','adjustment','-','-', 'lx3','lm3','-1.00','adjustment','adhoc_charge','CO8', 'ln3','lp','-1.00','adjustment','-','-'), 'CH8');
SELECT pg_temp.try('L4 same, X negative naming own CH8', pg_temp.rr('lm4','ln4','1.00','adjustment','-','-', 'lx4','lm4','-1.00','adjustment','adhoc_charge','CH8', 'ln4','lp','-1.00','adjustment','-','-'), 'CH8');
SELECT pg_temp.try('L5 control, in order: (N -1 ->lp), (M +1 ->N), (X -1 ->M naming CO8)', pg_temp.rr('ln5','lp','-1.00','adjustment','-','-', 'lm5','ln5','1.00','adjustment','-','-', 'lx5','lm5','-1.00','adjustment','adhoc_charge','CO8'), 'CH8');
\echo == M a void charge
SELECT pg_temp.try('M0 CH9 posted (mp), taken back (mu), restored (mx), taken back (mv); then void', concat_ws('; ',
  pg_temp.post('mp','CH9',5.00), pg_temp.undo('mu','mp',-5.00), pg_temp.undo('mx','mu',5.00), pg_temp.undo('mv','mp',-5.00),
  format($q$UPDATE public.adhoc_charges SET status = 'void', void_reason = 'probe' WHERE id = %L$q$, pg_temp.id('CH9'))), 'CH9');
SELECT pg_temp.try('M1 one INSERT: (R +5 ->N), (N -5 ->mx)', pg_temp.rr('mr','mn','5.00','adjustment','-','-', 'mn','mx','-5.00','adjustment','-','-'), 'CH9');
SELECT pg_temp.try('M2 one INSERT: (R1 +5 ->T), (W -5 wo ->R1), (R2 +5 ->T), (T -5 ->mr)', pg_temp.rr('mr1','mt','5.00','adjustment','-','-', 'mw1','mr1','-5.00','write_off','-','-', 'mr2','mt','5.00','adjustment','-','-', 'mt','mr','-5.00','adjustment','-','-'), 'CH9');
ROLLBACK;
