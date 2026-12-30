#!/usr/bin/env python3
"""Mutation run for v5.4.2-31: each mutation breaks one guard of the patch and must be caught where it names.
  a battery label (F14)      the mutated patch applies; battery-31 fails first there
  APPLY:<fragment>           the mutated patch itself refuses
  PRE:<P1|P2>                preconditions-31.sh fails that case
  RACE:<leg>:<how>           races/franchise-31.sh fails first at that leg with that bracket
A catch elsewhere, or an anchor that does not match exactly once, fails the run.
  mutations-31.py [label ...]     (databases m31, r31m, p31; one run at a time; needs `tally` without -31)
  mutations-31.py --half 0 | 1    half of them, on databases of its own; the two halves may run at once
"""
import os, re, subprocess, sys, tempfile
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SRC = open(f'{ROOT}/sql/v5.4.2-31-franchise-fees.sql').read()
HERE = f'{ROOT}/tests/v5.4.2-31'
PSQL = ['docker', 'exec', 'tally-pg', 'psql', '-U', 'tally']

HALF = int(sys.argv[2]) if sys.argv[1:2] == ['--half'] else None
SUF = '' if HALF is None else f'h{HALF}'

def run(cmd, timeout=600):
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout)
    return p.returncode, p.stdout

M = []
def m(name, expect, *edits): M.append((name, expect, edits))

# --- the document
m('rate 0 allowed', 'F12', ('"exclusiveMinimum": 0,', '"minimum": 0,'))
m('rate over 100 allowed', 'F13', ('"maximum": 100', '"maximum": 1000'))
m('an old base allowed', 'F15', ('            "gas_sales",\n', '            "gas_sales",\n            "total_bill",\n'))
for k in ('rate_percent', 'base', 'excluded_rate_items', 'exempt_programs', 'reference_date', 'source_kind', 'citation'):
    # the charged branch's own required list
    head = SRC[SRC.index('        "charged",\n        "rate_percent",'):]
    block = head[:head.index('      ]')]
    new = block.replace(f'        "{k}",\n', '').replace(f',\n        "{k}"\n', '\n')
    m(f'{k} not required', 'F16', (block, new))
m('a row charging none may state a rate', 'APPLY:an object schema must set "additionalProperties": false', ('    "fee_none": {\n      "type": "object",\n      "additionalProperties": false,', '    "fee_none": {\n      "type": "object",\n      "additionalProperties": true,'))
m('none needs no citation', 'F19', ('        "charged",\n        "source_kind",\n        "citation"\n      ]', '        "charged",\n        "source_kind"\n      ]'))
m('a blank citation', 'APPLY:pattern must be one of', ('    "citation": {\n      "type": "string",\n      "pattern": "[A-Za-z0-9]"', '    "citation": {\n      "type": "string",\n      "pattern": "."'))
m('a third reference date', 'F21', ('            "period_start"\n', '            "period_start",\n            "bill_date"\n'))
m('a fifth source kind', 'F22', ('        "agreement",\n', '        "agreement",\n        "custom",\n'))
m('an excluded item twice', 'F25', ('is out without being named.",\n          "type": "array",\n          "uniqueItems": true,', 'is out without being named.",\n          "type": "array",'))
m('programs unchecked', 'F26', ("'$.exempt_programs[*]', 'public.program_types', 'code', NULL,", "'$.exempt_programs[*]', NULL, NULL, NULL,"))
m('a program twice', 'F26b', ('customers are not charged. Empty: none.",\n          "type": "array",\n          "uniqueItems": true,', 'customers are not charged. Empty: none.",\n          "type": "array",'))
# --- the table and its insert check
m('large commercial left out', 'F4', ("        'large_commercial'::text, 'industrial'", "        'industrial'"))
m('an unknown customer type', 'F5', ("'wholesale'::text])))\n);", "'wholesale'::text, 'retail'::text])))\n);"))
m('customer type not in the key', 'O2', ("ARRAY['place_kind', 'place_code', 'customer_type'],\n", "ARRAY['place_kind', 'place_code'],\n"))
m("another utility's row", 'F30', ("IF NOT public.is_platform_admin() AND (p_row ->> 'tenant_id')", "IF false AND (p_row ->> 'tenant_id')"))
m('a platform administrator refused', 'F34', ('IF NOT public.is_platform_admin() AND', 'IF'))
m('any kind of place', 'F7', ("IF p_row ->> 'place_kind' <> 'municipality' THEN", 'IF false THEN'))
m('five decimals', 'F14', ('round(v_rate, 4)', 'round(v_rate, 5)'))
m('gas sales on water', 'F27', ("IF p_row -> 'terms' ->> 'base' = 'gas_sales' AND p_row ->> 'service_type' <> 'gas' THEN", 'IF false THEN'))
m('an unknown rate item', 'F23', ('IF v_missing IS NOT NULL THEN', 'IF false THEN'))
m("another utility's rate item", 'F24', ("WHERE i.tenant_id = (p_row ->> 'tenant_id')::uuid AND i.item_code = c", 'WHERE i.item_code = c'))
m('no city needed', 'F8', ('IF v_cover IS NULL OR NOT v_cover @> v_range THEN', 'IF false THEN'))
m('a city in force on some of the dates', 'F9', ('NOT v_cover @> v_range THEN', 'NOT v_cover && v_range THEN'))
m("the city's state ignored", 'F11',
  ("                    WHERE p.kind_code = p_row ->> 'place_kind' AND p.state_code = p_row ->> 'state_code' AND", "                    WHERE p.kind_code = p_row ->> 'place_kind' AND"),
  ("INTO v_now FROM public.places p\n     WHERE p.kind_code = p_row ->> 'place_kind' AND p.state_code = p_row ->> 'state_code' AND", "INTO v_now FROM public.places p\n     WHERE p.kind_code = p_row ->> 'place_kind' AND"))
m('no lock on the city', 'RACE:R1:nowait:damage', ('PERFORM pg_advisory_xact_lock_shared(public.place_lock_key(v_place));', 'NULL;'))
m('a row committed while waiting goes unnoticed', 'RACE:R3:waited:23514', ('IF v_now <> v_locked THEN', 'IF false THEN'))
# --- closing a city
m('the close check not ALWAYS', 'C0', ('ALTER TABLE public.places ENABLE ALWAYS TRIGGER z_check_place_franchise_coverage;', ''))
m('the close check at once', 'C0', ('    DEFERRABLE INITIALLY DEFERRED\n', '    DEFERRABLE INITIALLY IMMEDIATE\n'))
m('a city closed from under a row', 'C1', ('IF v_fee IS NOT NULL THEN', 'IF false THEN'))
m('covered on some of its dates is enough', 'C1', ("                        @> daterange(t.effective_from, t.effective_to, '[)'), false)", "                        && daterange(t.effective_from, t.effective_to, '[)'), false)"))
m('the close check blind to other utilities', 'C4', ('IF v_sees_all IS NOT TRUE THEN', 'IF false THEN'))
# --- the lookup
for col, lab in (('state_code', 'Q7b'), ('place_kind', 'Q7b'), ('place_code', 'Q1'), ('service_type', 'Q5'), ('system_kind', 'Q7b'), ('customer_type', 'Q1'), ('tenant_id', 'Q1b')):
    old = 't.tenant_id = p_tenant_id AND t.state_code = p_state_code' if col == 'tenant_id' else f't.{col} = p_{col}'
    m(f'the lookup ignores {col}', lab, (old, old.replace(f't.{col} = p_{col}', 'true')))
m('rows recorded later are seen', 'Q3', ('       AND t.created_at <= p_recorded_at\n', ''))
m('a close recorded later is seen', 'Q3', ('public.end_as_known(t.effective_to, t.closed_at, p_recorded_at)', 't.effective_to'))
m('the end day included', 'Q2', ("public.end_as_known(t.effective_to, t.closed_at, p_recorded_at), '[)') @> p_on", "public.end_as_known(t.effective_to, t.closed_at, p_recorded_at), '[]') @> p_on"))
m('two rows answered', 'Q10', ('IF v_n > 1 THEN', 'IF false THEN'))
for arg in ('tenant_id', 'state_code', 'place_kind', 'place_code', 'customer_type', 'service_type', 'system_kind', 'on'):
    head = SRC[SRC.index('    IF p_tenant_id IS NULL OR p_state_code IS NULL'):]
    cond = head[:head.index(' THEN')]
    m(f'{arg} may be missing', 'Q8', (cond, cond.replace(f'p_{arg} IS NULL', 'false', 1)))
m('the instant may be missing', 'Q8', ('p_on IS NULL OR p_recorded_at IS NULL THEN', 'p_on IS NULL THEN'))
# --- the setup report
m('meters no longer active counted', 'G1', (" AND m.status IN ('active', 'failed', 'testing')", ''))
m('failed meters left out', 'G1', ("('active', 'failed', 'testing')", "('active', 'testing')"))
m('meters out for a test left out', 'G1', ("('active', 'failed', 'testing')", "('active', 'failed')"))
m('inactive meters counted', 'G1', ("('active', 'failed', 'testing')", "('active', 'failed', 'testing', 'inactive')"))
m("the premise's state read as typed", 'G1', ('upper(btrim(l.state))', 'l.state'))
m('a row for a system the utility does not run answers', 'G1f', (' AND u.system_kind = t.system_kind AND', ' AND'))
m('a voided profile counts', 'G1f', (' AND u.voided_at IS NULL', ''))
m('a profile of another state counts', 'G1f', ('u.state_code = t.state_code AND ', ''))
m('a profile of another service counts', 'G1i', (' AND u.service_type = t.service_type', ''))
m('a profile yet to start counts', 'G1f', ("daterange(u.effective_from, u.effective_to, '[)') @> p_on", "daterange(NULL, u.effective_to, '[)') @> p_on"))
m('an ended profile counts', 'G1f', ("AND daterange(u.effective_from, u.effective_to, '[)') @> p_on", ''))
m('the sales-tax axis counted', 'G1', (" AND pm.axis = 'regulatory'", ''))
m('"outside" read as within', 'G1', (" AND pm.relation = 'within'", ''))
m('a voided membership counted', 'G1', (' AND pm.voided_at IS NULL', ''))
m('a county taken for a city status', 'G1', ("                 AND pm.exclusivity_group = 'municipal_status'\n", ''))
m('an ended membership counted', 'G1', ("AND daterange(pm.valid_from, pm.valid_to, '[)') @> p_on) w", ') w'))
m('unincorporated ground reported as a city', 'G1', ("     WHERE x.kind = 'municipality'\n", '     WHERE x.kind IS NOT NULL\n'))
m('premises with no status not reported', 'G1', ('FROM status x WHERE x.kind IS NULL', 'FROM status x WHERE false'))
m("another city's row answers", 'G1', (' AND t.place_code = x.code', ''))
m("another state's row answers", 'G1', (' AND t.state_code = x.state', ''))
m("another service's row answers", 'G1', (' AND t.service_type = x.service\n', '\n'))
m("another type's row answers", 'G1', (' AND t.customer_type = x.ctype', ''))
m("another utility's row answers", 'G1c', ('t.tenant_id = p_tenant_id AND t.state_code = x.state', 't.state_code = x.state'))
m("another utility's premises reported", 'G1d', ('         WHERE l.tenant_id = p_tenant_id\n', ''))
m('a row not in force answers', 'G1', ("                          AND daterange(t.effective_from, t.effective_to, '[)') @> p_on\n", ''))
m('the report takes no date', 'G3', ('IF p_tenant_id IS NULL OR p_on IS NULL THEN', 'IF p_tenant_id IS NULL THEN'))
# --- citations
m('fee rows cannot be cited', 'S1', ("IF NEW.source_table = ANY (ARRAY['franchise_fee_tariffs', 'tax_levies'])", "IF NEW.source_table = ANY (ARRAY['tax_levies'])"))
m('tax levies cannot be cited', 'S2', ("IF NEW.source_table = ANY (ARRAY['franchise_fee_tariffs', 'tax_levies'])", "IF NEW.source_table = ANY (ARRAY['franchise_fee_tariffs'])"))
m('a row not in force is cited', 'S3', ('ELSIF NOT v_visible THEN', 'ELSIF false THEN'))
m('the period has no first day', 'S4', ('v_snap.recorded_at, v_inv.period_start, v_to', "v_snap.recorded_at, '-infinity'::date, v_to"))
m("another utility's row is cited", 'S8', ('WHERE r.id = $1 AND r.tenant_id = $2 AND r.created_at <= $3', 'WHERE r.id = $1 AND $2 IS NOT NULL AND r.created_at <= $3'))
m('a row recorded later is cited', 'S9', (' AND r.created_at <= $3', ''))
m('a close the bill did not know of refuses', 'S10', ('public.end_as_known(r.effective_to, r.closed_at, $3)', 'r.effective_to'))
m('the end day counted', 'S11', ("r.closed_at, $3), ''[)'') AS span", "r.closed_at, $3), ''[]'') AS span"))
m('the invoice date left out', 'S12', ('ELSE greatest(v_inv.period_end, v_inv.invoice_date) END', 'ELSE v_inv.period_end END'))
m('the day after the invoice date let in', 'S13', ('ELSE greatest(v_inv.period_end, v_inv.invoice_date) END', 'ELSE greatest(v_inv.period_end, v_inv.invoice_date) + 1 END'))
m('a correction\'s days run to its invoice date', 'K3', ("WHEN v_inv.invoice_type = 'correction' THEN v_inv.period_end", "WHEN v_inv.invoice_type = 'correction' THEN greatest(v_inv.period_end, v_inv.invoice_date)"))
m('the day after a correction\'s period let in', 'K7', ('v_inv.period_start, v_to, v_snap.valid_at;', "v_inv.period_start, v_to + (v_inv.invoice_type = 'correction')::integer, v_snap.valid_at;"))
m('a credit memo\'s and a copy\'s days end with their period', 'K12', ("WHEN v_inv.invoice_type = 'correction' THEN", "WHEN v_inv.invoice_type IN ('correction', 'credit_memo', 'duplicate') THEN"))
m('every bill that names another ends with its period', 'K12', ("WHEN v_inv.invoice_type = 'correction' THEN", "WHEN v_inv.replaces_invoice_id IS NOT NULL THEN"))
m('a late bill\'s days end with its period', 'K12', ("WHEN v_inv.invoice_type = 'correction' THEN", "WHEN v_inv.invoice_type = 'correction' OR v_inv.invoice_date > v_inv.period_end + 60 THEN"))
m('the refusal names the invoice date', 'K3', ("v_inv.period_start, v_to, v_snap.valid_at),", "v_inv.period_start, greatest(v_inv.period_end, v_inv.invoice_date), v_snap.valid_at),"))
m('a correction cites its elected date alone', 'K9', ('k.span && daterange($4, $5, \'\'[]\'\') OR k.span @> $6', "CASE WHEN $6 BETWEEN $4 AND $5 THEN k.span && daterange($4, $5, \'\'[]\'\') ELSE k.span @> $6 END"))
m('a known close ignored', 'S14', ('public.end_as_known(r.effective_to, r.closed_at, $3)', 'CASE WHEN r.closed_at IS NULL THEN r.effective_to END'))
m('the older tables refused', 'S15', ('    IF NOT v_visible THEN\n', '    IF true THEN\n'))
m('the older tables unchecked', 'S16', ('    IF NOT v_visible THEN\n', '    IF false THEN\n'))
m('a bill not found has no dates', 'S17', ('FOR SHARE;\n    IF NOT FOUND THEN', 'FOR SHARE;\n    IF false THEN'))
m('a period upside down unnamed', 'S18', ('IF v_inv.period_end < v_inv.period_start THEN', 'IF false THEN'))
m('the elected date ignored', 'K1', (' OR k.span @> $6', ' OR $6 IS NULL'))
m('everything up to the elected date', 'K5', ('k.span && daterange($4, $5, \'\'[]\'\') OR k.span @> $6', 'k.span && daterange(least($4, $6), greatest($5, $6), \'\'[]\'\')'))
m('the old comment kept', 'O3c', ('(franchise_fee_rules is gone)', '(and to franchise_fee_rules queries)'))
m('everyone may run the lookup', 'O3b', ('public.franchise_fee_setup_gaps(uuid, date) TO tally_app, tally_core;', 'public.franchise_fee_setup_gaps(uuid, date) TO PUBLIC, tally_app, tally_core;'))
# --- the old table, the preconditions
m('the old lookup kept', 'O1', ('DROP FUNCTION IF EXISTS public.franchise_fee_as_of(uuid, text, date, timestamp with time zone);\n', ''), ('DROP TABLE IF EXISTS public.franchise_fee_rules;\n', ''))
m('old rules thrown away', 'PRE:P1', ('        IF v > 0 THEN\n', '        IF false THEN\n'))
m('any isolation level', 'PRE:P2', ("IF current_setting('transaction_isolation') <> 'read committed' THEN", 'IF false THEN'))

def clone(db):
    run(PSQL + ['-d', 'postgres', '-qc', f'DROP DATABASE IF EXISTS {db}'])
    st, out = run(PSQL + ['-d', 'postgres', '-qc', f'CREATE DATABASE {db} TEMPLATE tally'])
    if st: sys.exit(f'SETUP: clone {db}: {out}')
    run(PSQL + ['-d', db, '-qc', f'REVOKE TEMP ON DATABASE {db} FROM PUBLIC, tally_app, tally_core'])

def apply(db, path):
    run(['docker', 'cp', path, f'tally-pg:/tmp/{db}.sql'])
    return run(['docker', 'exec', '-e', 'PGOPTIONS=-c search_path= -c check_function_bodies=on', 'tally-pg', 'psql', '-U', 'tally', '-d', db, '-v', 'ON_ERROR_STOP=1', '-q', '-o', '/dev/null', '-f', f'/tmp/{db}.sql'])

def catch(expect, path):
    if expect.startswith('PRE:'):
        _, out = run([f'{HERE}/preconditions-31.sh', path])
        g = re.search(r'^FAIL (P\d)', out, re.M)
        return 'PRE:' + g.group(1) if g else 'nothing: ' + out[-200:]
    race = expect.startswith('RACE:')
    db = ('r31m' if race else 'm31') + SUF
    clone(db)
    st, out = apply(db, path)
    if st:
        frag = expect[6:] if expect.startswith('APPLY:') else None
        return expect if frag and frag in out else 'APPLY: ' + ' '.join(re.findall(r'ERROR:.*', out)[:1])[:200]
    if race:
        _, out = run([f'{HERE}/races/franchise-31.sh', db])
        g = re.search(r'^FAIL (R\d) \[([^\]]+)\]', out, re.M)
        first = re.search(r'^(FAIL|BROKEN|SEQUENTIAL|SETUP).*', out, re.M)
        return f'RACE:{g.group(1)}:{g.group(2)}' if g and g.group(0) in first.group(0) else 'race: ' + (first.group(0)[:200] if first else 'nothing')
    st, out = run(PSQL + ['-d', db, '-v', 'ON_ERROR_STOP=1', '-q', '-o', '/dev/null', '-f', f'/tmp/b31m{SUF}.sql'])
    g = re.search(r'FAIL ([A-Z]\d+[a-z]?)', out)
    return g.group(1) if g else ('nothing' if st == 0 else 'UNLABELLED: ' + ' '.join(re.findall(r'ERROR:.*', out)[:1])[:200])

def main():
    want = sys.argv[1:] if HALF is None else []
    run(['docker', 'cp', f'{HERE}/battery-31.sql', f'tally-pg:/tmp/b31m{SUF}.sql'])
    bad = n = 0
    with tempfile.TemporaryDirectory() as tmp:
        base = f'{tmp}/base.sql'; open(base, 'w').write(SRC)
        got = catch('', base)
        if got != 'nothing': sys.exit(f'SETUP: the unmutated patch does not pass its battery: {got}')
        for i, (name, expect, edits) in enumerate(M):
            # the precondition cases share one database name: half 0 has them all
            if HALF is not None and HALF != (0 if expect.startswith('PRE:') else i % 2): continue
            if want and expect not in want and name not in want: continue
            n += 1; s = SRC; err = None
            for old, new in edits:
                if s.count(old) != 1: err = f'anchor matched {s.count(old)} times: {old[:70]!r}'; break
                s = s.replace(old, new)
            if err: print(f'SETUP {name}: {err}', flush=True); bad += 1; continue
            path = f'{tmp}/m.sql'; open(path, 'w').write(s)
            got = catch(expect, path)
            ok = got == expect
            bad += not ok
            print(f"{'caught' if ok else 'MISSED'} {name}: {got}" + ('' if ok else f' (wanted {expect})'), flush=True)
    for db in ('m31' + SUF, 'r31m' + SUF): run(PSQL + ['-d', 'postgres', '-qc', f'DROP DATABASE IF EXISTS {db}'])
    print(f'mutations-31: {n - bad} of {n} caught where named')
    sys.exit(1 if bad else 0)
main() if __name__ == '__main__' else None
