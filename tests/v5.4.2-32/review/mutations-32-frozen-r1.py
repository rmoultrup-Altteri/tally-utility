#!/usr/bin/env python3
"""Mutation run for v5.4.2-32: each mutation breaks one thing in the patch and must be caught where it names.
  a battery label (P14)      the mutated patch applies; battery-32 fails first there
  APPLY:<fragment>           the mutated patch itself refuses
  LOAD:<P1..P12>             load-rules-32.sh fails first at that case
A catch elsewhere, or an anchor that does not match exactly once, fails the run.
  mutations-32.py [label or name ...]   (databases m32, lr32m)
  mutations-32.py --half 0 | 1          half of them, on databases of its own; the two halves may run at once
Needs `tally` without -32.
"""
import os, re, subprocess, sys, tempfile, time
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
HERE = f'{ROOT}/tests/v5.4.2-32'
SRC = open(f'{ROOT}/sql/v5.4.2-32-texas-places.sql').read()
PSQL = ['docker', 'exec', 'tally-pg', 'psql', '-U', 'tally']
HALF = int(sys.argv[2]) if sys.argv[1:2] == ['--half'] else None
SUF = '' if HALF is None else f'h{HALF}'

def run(cmd, timeout=600, env=None):
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout, env=env)
    return p.returncode, p.stdout

M = []
def m(name, expect, *edits): M.append((name, expect, edits))
def line(start):  # one line of the lists, by its beginning
    g = re.findall('^' + re.escape(start) + '.*\n', SRC, re.M)
    assert len(g) == 1, (start, len(g)); return g[0]
def field(l, i, v):
    a = l.rstrip('\n').split('|'); a[i] = v; return '|'.join(a) + '\n'
def part(a, b):  # the patch's text from a to b
    i = SRC.index(a); return SRC[i:SRC.index(b, i)]
def within(block, old, new):  # an edit of a text that is unique only inside its block
    assert block.count(old) == 1, (old, block.count(old)); return (block, block.replace(old, new))

# --- the vocabulary
KIND = part("SELECT 'combined_tax_area', ARRAY['tax']", 'INSERT INTO public.place_fact_kinds')
m('an area on the regulatory axis too', 'V1', ("SELECT 'combined_tax_area', ARRAY['tax']", "SELECT 'combined_tax_area', ARRAY['tax', 'regulatory']"))
m('an area in no exclusive group', 'V1', ("ARRAY['tax'], 'municipal_status'", "ARRAY['tax'], NULL"))
m('an area under a county', 'V1', ("'municipal_status', ARRAY['municipality'], 22", "'municipal_status', ARRAY['municipality', 'county'], 22"))
m('sales tax not levied by an area', 'V2', ("UPDATE public.tax_kinds SET place_kinds = place_kinds || 'combined_tax_area'::text", "UPDATE public.tax_kinds SET place_kinds = place_kinds"))
m('an area takes no published rate', 'APPLY:sales_tax_rate', ("UPDATE public.place_fact_kinds SET place_kinds = place_kinds || 'combined_tax_area'::text", "UPDATE public.place_fact_kinds SET place_kinds = place_kinds"))
m("a district may carry the Comptroller's city code", 'V4', ("('tax_authority_code', 'text', false, NULL::numeric, NULL::numeric, ARRAY['municipality']", "('tax_authority_code', 'text', false, NULL::numeric, NULL::numeric, ARRAY['municipality', 'special_purpose_district']"))
m('a limit over 100', 'V4', ("('local_sales_tax_limit', 'number', false, 0, 100", "('local_sales_tax_limit', 'number', false, 0, 1000"))
m('the vocabulary guard left off', 'V5', ('ALTER TABLE public.place_fact_kinds ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable;\n', ''))
m('the vocabulary guard back on, but not always', 'V5', ('ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable', 'ENABLE TRIGGER a_enforce_place_vocabulary_immutable'))
m('the old comment on places', 'V6', ("a city''s permanent USGS number (v5.4.2-32)", "a city''s code (v5.4.2-32)"))

# --- the lists
AM = line('02409694|'); D1 = line('5191508|'); AR = line('6191606|'); T1 = line('3057994|'); C1 = line('48217|'); AB = line('6109625|')
SH = [l for l in SRC.splitlines(True) if '|Shoreacres|' in l][0]
m('a city left out', 'L1', (SH, ''))
m('a city misnamed', 'L1', (AM, field(AM, 2, 'City of Amarillo')))
m('a city dated later', 'L1', (SH, field(SH, 3, '2025-01-01')))
m('a city dated after its area', 'APPLY:is not a municipality of state TX in force over', (AM, field(AM, 3, '2025-01-01')))
m("a city's Census code wrong", 'L9', (AM, field(AM, 1, '03001')))
m("a city's Comptroller code wrong", 'L8', (AM, field(AM, 4, '2188999')))
m("a city's rate wrong", 'L5', (AM, field(AM, 5, '1.5')))
m("a city's residential answer turned round", 'L6', (AM, field(AM, 6, 'false' if AM.rstrip().endswith('true') else 'true')))
m('an authority misnamed', 'L2', (T1, field(T1, 1, 'Dallas')))
m('a district left out', 'L3', (line('5109527|'), ''))
m("a district's type wrong", 'L7', (D1, field(D1, 3, 'other')))
m("a county's rate wrong", 'APPLY:adds to', (C1, field(C1, 1, '1')))
m("an area's rate wrong", 'APPLY:combined area 6191606 adds to 1.5', (AR, field(AR, 4, '1.5')))
m('an area names one place too few', 'APPLY:combined area 6109625 adds to', (AB, field(AB, 5, 'county:48217')))
m('an area names a place that does not exist', 'APPLY:combined area 6109625 adds to', (AB, field(AB, 5, 'county:48217,special_purpose_district:5999999')))
m('an area under another city', 'L4', (AR, field(AR, 2, '02410924')))
m('an area under a city that is not there', 'APPLY:parent', (AR, field(AR, 2, '02999999')))
m("the state's limit wrong", 'APPLY:not the limit', ("'local_sales_tax_limit', NULL, '2', c_on", "'local_sales_tax_limit', NULL, '3', c_on"))
m("the state's rate wrong", 'L5', ("'sales_tax_rate'::text AS fact, NULL::text AS key, '6.25'::jsonb", "'sales_tax_rate'::text AS fact, NULL::text AS key, '6.5'::jsonb"))

# --- the load
m('a fact dated a quarter early', 'L14', ("'local_sales_tax_limit', NULL, '2', c_on", "'local_sales_tax_limit', NULL, '2', DATE '2026-07-01'"))
m('the whole load judged a quarter early', 'APPLY:v5.4.2-32 postcondition', ("c_on   CONSTANT date := DATE '2026-10-01'", "c_on   CONSTANT date := DATE '2026-07-01'"))
m('districts dated by the load, their type from then', 'APPLY:not over the whole fact', ("to_jsonb(a[4]), a[3]::date,", "to_jsonb(a[4]), DATE '1900-01-01',"))
m('a citation without its patch', 'L15', ("'Comptroller transit list, read 2026-12-29 (v5.4.2-32).'", "'Comptroller transit list, read 2026-12-29.'"))
m('a city with no sales tax gets a false residential answer', 'L6', ("NULLIF(a[7], '')::jsonb", "coalesce(NULLIF(a[7], ''), 'false')::jsonb"))
m('any isolation level', 'LOAD:P4', ("IF current_setting('transaction_isolation') <> 'read committed' THEN", 'IF false THEN'))
m('a name already there not compared', 'LOAD:P1', ("WHERE p.name <> n.name OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')", "WHERE q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')"))
m('a parent already there not compared', 'LOAD:P12', ("WHERE p.name <> n.name OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')", 'WHERE p.name <> n.name'))
m('a fact already there not compared', 'LOAD:P2', ('         WHERE f.value <> n.value\n', '         WHERE false\n'))
m('a closed row not noticed', 'LOAD:P10', ("SELECT format('%s %s has rows, none in force on %s', n.kind, n.code, c_on) FROM p32_places n\n         WHERE EXISTS", "SELECT format('%s %s has rows, none in force on %s', n.kind, n.code, c_on) FROM p32_places n\n         WHERE false AND EXISTS"))
m('a place on no list let through', 'LOAD:P3', ("AND NOT EXISTS (SELECT 1 FROM p32_places n WHERE n.kind = p.kind_code AND n.code = p.place_code)", 'AND false'))
m('the lists compared with today, not the load date', 'LOAD:P7', ("           AND daterange(p.effective_from, p.effective_to, '[)') @> c_on\n           AND NOT EXISTS (SELECT 1 FROM p32_places n", "           AND p.effective_to IS NULL\n           AND NOT EXISTS (SELECT 1 FROM p32_places n"))
m('any earlier fact stands for the new one', 'LOAD:P11', ("AND f.fact_key IS NOT DISTINCT FROM n.key\n                                                            AND daterange(f.effective_from, f.effective_to, '[)') @> c_on)", 'AND f.fact_key IS NOT DISTINCT FROM n.key)'))
m('facts matched by their first day', 'LOAD:P8', ("AND f.fact_key IS NOT DISTINCT FROM n.key\n                                                            AND daterange(f.effective_from, f.effective_to, '[)') @> c_on)", 'AND f.fact_key IS NOT DISTINCT FROM n.key AND f.effective_from = n.since)'))
m('districts not inserted', 'APPLY:is missing, misnamed or misparented', ('WHERE n.city IS NULL AND NOT EXISTS', "WHERE n.city IS NULL AND n.kind <> 'special_purpose_district' AND NOT EXISTS"))
m('residential facts not inserted', 'APPLY:has no residential_gas_taxable', ("     WHERE NOT EXISTS (SELECT 1 FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = n.fact", "     WHERE n.fact <> 'residential_gas_taxable' AND NOT EXISTS (SELECT 1 FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = n.fact"))

# --- what charges in an area
m('the state silenced in an area', 'P2', ("p_place_kind IN ('state', 'combined_tax_area')", "p_place_kind IN ('combined_tax_area')"))
m('the area silences itself', 'P2', ("p_place_kind IN ('state', 'combined_tax_area')", "p_place_kind IN ('state')"))
m('a county always charges', 'R1d', ("p_place_kind IN ('state', 'combined_tax_area')", "p_place_kind IN ('state', 'combined_tax_area', 'county')"))
m("another area's facts answer", 'R1d', ("WHERE f.place_id = p_area_id AND f.fact_code", "WHERE f.fact_code"))
m('the kind of place not compared', 'P16', ("f.fact_key = p_place_kind || ':' || p_place_code", "split_part(f.fact_key, ':', 2) = p_place_code"))
m('a false fact charges', 'P14', ("AND f.value = 'true'::jsonb", ''))
m('a fact recorded later charges', 'P12', ('                      AND f.created_at <= p_recorded_at\n', ''))
m('an end recorded later already counts', 'P13', ('public.end_as_known(f.effective_to, f.closed_at, p_recorded_at)', 'f.effective_to'))
m('a fact charges before it starts', 'P11', ("daterange(f.effective_from, public.end_as_known(", "daterange(NULL, public.end_as_known("))
m('a known end ignored', 'P13b', ("daterange(f.effective_from, public.end_as_known(f.effective_to, f.closed_at, p_recorded_at), '[)')", "daterange(f.effective_from, NULL, '[)')"))
m('the end day charges', 'P13b', ("public.end_as_known(f.effective_to, f.closed_at, p_recorded_at), '[)') @> p_on)\n$$", "public.end_as_known(f.effective_to, f.closed_at, p_recorded_at), '[]') @> p_on)\n$$"))
for a, l in (('p_service_location_id', 'P9'), ('p_on', 'P9b'), ('p_recorded_at', 'P9c')):
    c = 'IF p_service_location_id IS NULL OR p_on IS NULL OR p_recorded_at IS NULL THEN'
    m(f'the lookup runs with no {a}', l, (c, c.replace(f'{a} IS NULL', 'false')))
m('kinds that levy nothing are listed', 'P15c', (" AND w.kind_code = ANY (t.place_kinds)", ''))
m('a place the premise is outside charges', 'P6', ("         WHERE w.relation = 'within')\n", ')\n'))
m('the area silences nothing', 'P2', ("WHERE a.kind_code = 'combined_tax_area'\n                          AND NOT public.combined_area_admits", "WHERE false AND a.kind_code = 'combined_tax_area'\n                          AND NOT public.combined_area_admits"))
m("a city's facts silence", 'P1', ("WHERE a.kind_code = 'combined_tax_area'\n                          AND NOT", "WHERE a.kind_code IN ('combined_tax_area', 'municipality')\n                          AND NOT"))
m('the lookup reads the regulatory axis', 'P1', ("p_on, 'tax', p_recorded_at) w", "p_on, 'regulatory', p_recorded_at) w"))
m('memberships read as known now', 'P17', ("p_on, 'tax', p_recorded_at) w", "p_on, 'tax', 'infinity'::timestamptz) w"))
m('area facts read as known now', 'P12', ("i.kind_code, i.place_code, p_on, p_recorded_at)", "i.kind_code, i.place_code, p_on, 'infinity'::timestamptz)"))

# --- over the limit
OL = part('CREATE OR REPLACE FUNCTION public.sales_tax_over_limit', 'COMMENT ON FUNCTION public.sales_tax_over_limit')
def o(name, expect, old, new): m(name, expect, within(OL, old, new))
o('the report runs for no utility', 'X5', 'IF p_tenant_id IS NULL OR p_on IS NULL', 'IF p_on IS NULL')
o('the report runs for no date', 'X5b', 'IF p_tenant_id IS NULL OR p_on IS NULL', 'IF p_tenant_id IS NULL')
o("another utility's premises listed", 'X9b', "WHERE l.tenant_id = p_tenant_id\n", "WHERE true\n")
o("another utility's levies counted", 'X9b', "ON t.tenant_id = p_tenant_id AND t.tax_kind", "ON t.tax_kind")
o('memberships of the wrong day pick the premises', 'X4', "AND daterange(m.valid_from, m.valid_to, '[)') @> p_on)", "AND daterange(m.valid_from, m.valid_to, '[)') @> DATE '2026-11-15' AND m.place_kind = 'municipality')")
o("the premise's state read as typed", 'X10', 'upper(btrim(l.state))', 'l.state')
o('another kind of place with the same code answers', 'X12b', ' AND t.place_kind = w.kind_code', '')
o('another place answers', 'X1', ' AND t.place_code = w.place_code', '')
o('a levy not in force counted', 'X7b', "AND daterange(t.effective_from, t.effective_to, '[)') @> p_on\n         WHERE", "\n         WHERE")
o("the state's own tax counted", 'X1', "WHERE w.kind_code <> 'state'", "WHERE true")
o('a home counts every tax', 'X1', "(r.ctype <> 'residential' OR (t.terms ->> 'reaches_residential')::boolean)", 'true')
o('a business counts only what reaches homes', 'X1', "(r.ctype <> 'residential' OR (t.terms ->> 'reaches_residential')::boolean)", "(t.terms ->> 'reaches_residential')::boolean")
o('exactly the limit is over', 'X1', 'HAVING sum(x.rate) > lim.pct', 'HAVING sum(x.rate) >= lim.pct')
o('services added together', 'X1', "t.service_type AS service", "'gas'::text AS service")
o('systems added together', 'X13b', "t.system_kind AS system", "'distribution'::text AS system")
o('places out of order', 'X2', 'array_agg(x.name ORDER BY x.name)', 'array_agg(x.name ORDER BY x.name DESC)')
o('a limit of another day read', 'X11', " AND daterange(f.effective_from, f.effective_to, '[)') @> p_on\n", '\n')
o("another state's limit read", 'X14', 's.state_code = x.state AND', '')
o('the memberships read as the application transaction knows them', 'X1', "'infinity'::timestamptz) w", "now() - interval '1 day') w")

# --- the published-rate report
RG = part('CREATE OR REPLACE FUNCTION public.tax_levy_reference_gaps', 'COMMENT ON FUNCTION public.tax_levy_reference_gaps')
def g(name, expect, old, new): m(name, expect, within(RG, old, new))
g('a place the premise is outside is asked for', 'R8b', "                       AND m.relation = 'within'  -- v5.4.2-32: known to be outside is not in\n", '')
g('a silenced place is asked for', 'R1', 'AND NOT EXISTS (SELECT 1 FROM public.premise_place_memberships a', 'AND NOT EXISTS (SELECT 1 FROM public.premise_place_memberships a JOIN public.places z ON false')
g("another premise's area silences", 'R2b', 'WHERE a.service_location_id = m.service_location_id AND', 'WHERE')
g('an area the premise is outside silences', 'R4c', " AND a.relation = 'within' AND a.voided_at IS NULL", ' AND a.voided_at IS NULL')
g('a voided area silences', 'R5', " AND a.relation = 'within' AND a.voided_at IS NULL", " AND a.relation = 'within'")
g('an ended area silences', 'R6', " AND daterange(a.valid_from, a.valid_to, '[)') @> p_on", '')
g('an area silences every other place', 'R7', "AND NOT public.combined_area_admits(a.place_id, p.kind_code, p.place_code, p_on, 'infinity'::timestamptz)", "AND p.kind_code <> 'combined_tax_area'")
# --- who may run what
for f in ('combined_area_admits(uuid, text, text, date, timestamp with time zone)', 'sales_tax_places_as_of(uuid, date, timestamp with time zone)', 'sales_tax_over_limit(uuid, date)'):
    m(f'everyone may run {f.split("(")[0]}', 'S1', ('\nCOMMIT;', f'\nGRANT EXECUTE ON FUNCTION public.{f} TO PUBLIC;\nCOMMIT;'))
m('the core may not run them', 'S1', ('public.sales_tax_over_limit(uuid, date) TO tally_app, tally_core;', 'public.sales_tax_over_limit(uuid, date) TO tally_app;'))

def clone(db):
    run(PSQL + ['-d', 'postgres', '-qc', f'DROP DATABASE IF EXISTS {db}'])
    for _ in range(30):  # refused while another stream is connected to `tally`
        st, out = run(PSQL + ['-d', 'postgres', '-qc', f'CREATE DATABASE {db} TEMPLATE tally'])
        if not st: break
        time.sleep(1)
    if st: sys.exit(f'SETUP: clone {db}: {out}')
    run(PSQL + ['-d', db, '-qc', f'REVOKE TEMP ON DATABASE {db} FROM PUBLIC, tally_app, tally_core'])

def catch(expect, path):
    if expect.startswith('LOAD:'):
        _, out = run([f'{HERE}/load-rules-32.sh', path], env={**os.environ, 'DB': 'lr32m' + SUF})
        x = re.search(r'^FAIL (P\d+)', out, re.M)
        return 'LOAD:' + x.group(1) if x else 'nothing: ' + out[-200:]
    db = 'm32' + SUF; clone(db)
    run(['docker', 'cp', path, f'tally-pg:/tmp/{db}.sql'])
    st, out = run(['docker', 'exec', '-e', 'PGOPTIONS=-c search_path= -c check_function_bodies=on', 'tally-pg', 'psql', '-U', 'tally', '-d', db, '-v', 'ON_ERROR_STOP=1', '-q', '-o', '/dev/null', '-f', f'/tmp/{db}.sql'])
    if st: return 'APPLY:' + ' '.join(re.findall(r'ERROR:.*', out)[:1])[:400]
    st, out = run(PSQL + ['-d', db, '-v', 'ON_ERROR_STOP=1', '-q', '-o', '/dev/null', '-f', f'/tmp/b32m{SUF}.sql'])
    x = re.search(r'FAIL ([A-Z]\d+[a-z]?)', out)
    return x.group(1) if x else ('nothing' if st == 0 else 'UNLABELLED: ' + ' '.join(re.findall(r'ERROR:.*', out)[:1])[:300])

def same(expect, got):
    return expect.startswith('APPLY:') and got.startswith('APPLY:') and expect[6:] in got[6:] or got == expect

def main():
    want = sys.argv[1:] if HALF is None else []
    run(['docker', 'cp', f'{HERE}/battery-32.sql', f'tally-pg:/tmp/b32m{SUF}.sql'])
    bad = n = 0
    with tempfile.TemporaryDirectory() as tmp:
        path = f'{tmp}/m.sql'; open(path, 'w').write(SRC)
        got = catch('', path)
        if got != 'nothing': sys.exit(f'SETUP: the unmutated patch does not pass its battery: {got}')
        for i, (name, expect, edits) in enumerate(M):
            if HALF is not None and HALF != i % 2: continue
            if want and expect not in want and name not in want: continue
            n += 1; s = SRC; err = None
            for old, new in edits:
                if s.count(old) != 1: err = f'anchor matched {s.count(old)} times: {old[:70]!r}'; break
                s = s.replace(old, new)
            if err or s == SRC: print(f'SETUP {name}: {err or "changes nothing"}', flush=True); bad += 1; continue
            open(path, 'w').write(s)
            got = catch(expect, path); ok = same(expect, got); bad += not ok
            print(f"{'caught' if ok else 'MISSED'} {name}: {got}" + ('' if ok else f' (wanted {expect})'), flush=True)
    for db in ('m32' + SUF, 'lr32m' + SUF): run(PSQL + ['-d', 'postgres', '-qc', f'DROP DATABASE IF EXISTS {db}'])
    print(f'mutations-32: {n - bad} of {n} caught where named')
    sys.exit(1 if bad else 0)
if __name__ == '__main__': main()
