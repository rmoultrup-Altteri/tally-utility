\echo == A the negative branch [A15]
SELECT pg_temp.try('A0 CH1 posted (a1p), taken back -5 (a1u), restored +5 (a1x)', concat_ws('; ', pg_temp.post('a1p','CH1',5.00), pg_temp.undo('a1u','a1p',-5.00), pg_temp.undo('a1x','a1u',5.00)), 'CH1');
SELECT pg_temp.try('A1 -0.01 under a1p naming ordinary CO8', pg_temp.rr('x1','a1p','-0.01','adjustment','adhoc_charge','CO8'), 'CH1');
SELECT pg_temp.try('A2 -0.01 under a1p naming another late fee CH2', pg_temp.rr('x2','a1p','-0.01','adjustment','adhoc_charge','CH2'), 'CH1');
SELECT pg_temp.try('A3 -0.01 at level 4 (under a1x) naming ordinary CO8', pg_temp.rr('x3','a1x','-0.01','adjustment','adhoc_charge','CO8'), 'CH1');
SELECT pg_temp.try('A4 -0.01 under a1x naming adhoc_charge with NO id', pg_temp.rr('x4','a1x','-0.01','adjustment','adhoc_charge','-'), 'CH1');
SELECT pg_temp.try('A4p control: +0.01 under a1u naming adhoc_charge with NO id (after A4 there is a cent of room)', pg_temp.rr('x4p','a1u','0.01','adjustment','adhoc_charge','-'), 'CH1');
SELECT pg_temp.try('A5 -0.01 under a1x naming its own CH1', pg_temp.rr('x5','a1x','-0.01','adjustment','adhoc_charge','CH1'), 'CH1');
SELECT pg_temp.try('A6 -0.01 under a1x naming a bill (reference_type invoice)', format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'c', -0.01, 'invoice', %L, %L, 'c')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('7a'), pg_temp.id('a1x')), 'CH1');
SELECT pg_temp.try('A7 a write_off -1 under a1x naming CO8', pg_temp.rr('x7','a1x','-1.00','write_off','adhoc_charge','CO8'), 'CH1');
SELECT pg_temp.try('A8 a write_off -1 under a1x naming CH1 (w8)', pg_temp.rr('w8','a1x','-1.00','write_off','adhoc_charge','CH1'), 'CH1');
SELECT pg_temp.try('A9 a zero row under a1x naming CO8', pg_temp.rr('x9','a1x','0','adjustment','adhoc_charge','CO8'), 'CH1');
\echo == B outside any late-fee tree: ordinary charges
SELECT pg_temp.try('B0 a charge row naming ordinary CO8 (b0)', pg_temp.rr('b0','-','5.00','charge','adhoc_charge','CO8'));
SELECT pg_temp.try('B1 -1 under b0 naming CO8', pg_temp.rr('b1','b0','-1.00','adjustment','adhoc_charge','CO8'));
SELECT pg_temp.try('B2 -1 under b0 naming another ordinary charge CO9', pg_temp.rr('b2','b0','-1.00','adjustment','adhoc_charge','CO9'));
SELECT pg_temp.try('B3 -1 under b0 naming late fee CH1', pg_temp.rr('b3','b0','-1.00','adjustment','adhoc_charge','CH1'));
SELECT pg_temp.try('B4 +1 under b1 naming CO9', pg_temp.rr('b4','b1','1.00','adjustment','adhoc_charge','CO9'));
SELECT pg_temp.try('B5 a row with no link naming CO8, negative', pg_temp.rr('b5','-','-1.00','adjustment','adhoc_charge','CO8'));
SELECT pg_temp.try('B6 a row with no link naming late fee CH1, negative', pg_temp.rr('b6','-','-1.00','adjustment','adhoc_charge','CH1'));
SELECT pg_temp.try('B7 a plain charge row (no reference) b7, and -1 under it naming CO8', concat_ws('; ', pg_temp.rr('b7','-','5.00','charge','-','-'), pg_temp.rr('b8','b7','-1.00','adjustment','adhoc_charge','CO8')));
\echo == C the naming rule and the out-of-order shape (R10)
SELECT pg_temp.try('C0 CH2 posted (c2p), taken back (c2u)', concat_ws('; ', pg_temp.post('c2p','CH2',5.00), pg_temp.undo('c2u','c2p',-5.00)), 'CH2');
SELECT pg_temp.try('C1 one INSERT: (-1 naming P, naming CO8), (P: +1 under c2u)', pg_temp.rr('c1n','c1p','-1.00','adjustment','adhoc_charge','CO8', 'c1p','c2u','1.00','adjustment','-','-'), 'CH2');
SELECT pg_temp.try('C2 same, the first row naming its own CH2', pg_temp.rr('c2n','c2q','-1.00','adjustment','adhoc_charge','CH2', 'c2q','c2u','1.00','adjustment','-','-'), 'CH2');
SELECT pg_temp.try('C3 same, the first row naming another late fee CH3', pg_temp.rr('c3n','c3q','-1.00','adjustment','adhoc_charge','CH3', 'c3q','c2u','1.00','adjustment','-','-'), 'CH2');
SELECT pg_temp.try('C4 one INSERT: (+1 naming N, naming CO8), (N: -1 under c2p)', pg_temp.rr('c4x','c4n','1.00','adjustment','adhoc_charge','CO8', 'c4n','c2p','-1.00','adjustment','-','-'), 'CH2');
SELECT pg_temp.try('C5 same rows, entry first', pg_temp.rr('c5n','c2p','-1.00','adjustment','-','-', 'c5x','c5n','1.00','adjustment','adhoc_charge','CO8'), 'CH2');
SELECT count(*) AS rows_in_ch2_trees_naming_co8 FROM public.account_ledger l WHERE l.reference_type='adhoc_charge' AND l.reference_id = pg_temp.id('CO8') AND public.ledger_tree_root(l.id) = pg_temp.id('c2p');
ROLLBACK;
