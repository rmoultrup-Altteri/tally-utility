#!/usr/bin/env python3
"""Mutation run for v5.4.2-32: each mutation breaks one thing in the patch and must be caught where it names.
  a battery label (P14)      the mutated patch applies; battery-32 fails first there
  APPLY:<fragment>           the mutated patch itself refuses
  LOAD:<P1..P18>             load-rules-32.sh fails first at that case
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
m("a district may carry the Comptroller's city code", 'V4', ("('tax_authority_code', 'text', false, NULL::numeric, NULL::numeric, ARRAY['municipality', 'county']", "('tax_authority_code', 'text', false, NULL::numeric, NULL::numeric, ARRAY['municipality', 'county', 'special_purpose_district']"))
m('100 cannot be recorded for no limit', 'V4', ("('local_sales_tax_limit', 'number', false, 0, 101", "('local_sales_tax_limit', 'number', false, 0, 100"))
m('one transit authority to a premise', 'APPLY:combined area 6163637 names transit_authority:3015664 and transit_authority:3015995', ("UPDATE public.place_kinds SET exclusivity_group = NULL", "UPDATE public.place_kinds SET exclusivity_group = exclusivity_group"))
m('one transit authority to a premise, the closing check gone too', 'V7', ("UPDATE public.place_kinds SET exclusivity_group = NULL", "UPDATE public.place_kinds SET exclusivity_group = exclusivity_group"), ("        HAVING count(*) > 1 OR t.grp =", "        HAVING false AND t.grp ="))
m('the guard on the kinds of place left off', 'V5', ('ALTER TABLE public.place_kinds ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable;\n', ''))
m('a premise recorded under the old group let through', 'LOAD:P18', ("m.place_kind = 'transit_authority' AND m.exclusivity_group IS NOT NULL", 'false'))
m('the vocabulary guard left off', 'V5', ('ALTER TABLE public.place_fact_kinds ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable;\n', ''))
m('the vocabulary guard back on, but not always', 'V5', ('place_fact_kinds ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable', 'place_fact_kinds ENABLE TRIGGER a_enforce_place_vocabulary_immutable'))
m('the old comment on places', 'V6', ("a city''s permanent USGS number (v5.4.2-32)", "a city''s code (v5.4.2-32)"))

# --- the lists
AM = line('02409694|'); D1 = line('5191508|'); AR = line('6191606|'); T1 = line('3057994|'); C1 = line('48217|'); AB = line('6109625|'); IT = line('6109616|')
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
m('an area names its own city', 'APPLY:names municipality:02409653, which one premise cannot', (AB, field(AB, 5, 'municipality:02409653')), ("SELECT format('combined area %s adds to %s, not the limit', t.code, t.total) FROM (", "SELECT format('combined area %s adds to %s, not the limit', t.code, t.total) FROM (SELECT 1 WHERE false) no, ("))
m('an area names a place that does not exist', 'APPLY:combined area 6109625 adds to', (AB, field(AB, 5, 'county:48217,special_purpose_district:5999999')))
m('an area under another city', 'L4', (AR, field(AR, 2, '02410924')))
m('an area under a city that is not there', 'APPLY:parent', (AR, field(AR, 2, '02999999')))
m("the state's limit wrong", 'APPLY:not the limit', ("'local_sales_tax_limit', NULL, '2', c_on", "'local_sales_tax_limit', NULL, '3', c_on"))
m("the state's rate wrong", 'L5', ("'sales_tax_rate'::text AS fact, NULL::text AS key, '6.25'::jsonb", "'sales_tax_rate'::text AS fact, NULL::text AS key, '6.5'::jsonb"))

m("a county's Comptroller code wrong", 'L8', (C1, field(C1, 2, '4109999')))
m("Itasca's list called known", 'APPLY:combined area 6109616 adds to 1.5', (IT, field(IT, 6, 'known')))
m("Itasca's county put back by inference", 'L10', (IT, field(field(IT, 5, 'county:48217'), 6, 'known')))
m("Itasca's county named, the list still not known", 'L10', (IT, field(IT, 5, 'county:48217')))
m("an area's list no longer called known", 'L10b', (AR, field(AR, 6, '')))

# --- the load
m('the lists known a quarter too long', 'L10b', ("c_end  CONSTANT text := '2027-01-01'", "c_end  CONSTANT text := '2027-04-01'"))
m('a fact dated a quarter early', 'L14', ("'local_sales_tax_limit', NULL, '2', c_on", "'local_sales_tax_limit', NULL, '2', DATE '2026-07-01'"))
m('the whole load judged a quarter early', 'APPLY:v5.4.2-32 postcondition', ("c_on   CONSTANT date := DATE '2026-10-01'", "c_on   CONSTANT date := DATE '2026-07-01'"))
m('districts dated by the load, their type from then', 'APPLY:not over the whole fact', ("to_jsonb(a[4]), a[3]::date,", "to_jsonb(a[4]), DATE '1900-01-01',"))
m('a citation without its patch', 'L15', ("'Comptroller transit list, read 2026-12-29 (v5.4.2-32).'", "'Comptroller transit list, read 2026-12-29.'"))
m('a city with no sales tax gets a false residential answer', 'L6', ("NULLIF(a[7], '')::jsonb", "coalesce(NULLIF(a[7], ''), 'false')::jsonb"))
m('any isolation level', 'LOAD:P4', ("IF current_setting('transaction_isolation') <> 'read committed' THEN", 'IF false THEN'))
m('a name already there not compared', 'LOAD:P1', ("WHERE p.name <> n.name OR p.effective_from <> n.since OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')", "WHERE p.effective_from <> n.since OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')"))
m('a parent already there not compared', 'LOAD:P12', ("WHERE p.name <> n.name OR p.effective_from <> n.since OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')", 'WHERE p.name <> n.name OR p.effective_from <> n.since'))
m('a start date already there not compared', 'LOAD:P15', ("WHERE p.name <> n.name OR p.effective_from <> n.since OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')", "WHERE p.name <> n.name OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')"))
EX = "AND NOT EXISTS (SELECT 1 FROM p32_facts n WHERE n.kind = p.kind_code AND n.code = p.place_code AND n.fact = f.fact_code AND n.key IS NOT DISTINCT FROM f.fact_key)"
m('a fact on no list let through', 'LOAD:P13', (EX, 'AND false'))
m('a fact on no list let through when its place has one of the kind', 'LOAD:P13', (EX, EX.replace(' AND n.key IS NOT DISTINCT FROM f.fact_key', '').replace("n.code = p.place_code AND ", "(n.code = p.place_code OR f.fact_code = 'sales_tax_also_charged') AND ")))
m('only what charges in an area checked against the lists', 'LOAD:P14', ("AND f.fact_code IN (SELECT n.fact FROM p32_facts n)", "AND f.fact_code IN ('sales_tax_also_charged', 'sales_tax_also_charged_known_before')"))
m('the word that a list is known not checked against the lists', 'LOAD:P16', ("AND f.fact_code IN (SELECT n.fact FROM p32_facts n)", "AND f.fact_code IN (SELECT n.fact FROM p32_facts n WHERE n.fact <> 'sales_tax_also_charged_known_before')"))
m('later facts checked against the lists', 'LOAD:P7', ("AND daterange(p.effective_from, p.effective_to, '[)') @> c_on AND daterange(f.effective_from, f.effective_to, '[)') @> c_on\n           AND NOT EXISTS (SELECT 1 FROM p32_facts n WHERE n.kind = p.kind_code", "AND daterange(p.effective_from, p.effective_to, '[)') @> c_on\n           AND NOT EXISTS (SELECT 1 FROM p32_facts n WHERE n.kind = p.kind_code"))
m('a fact already there not compared', 'LOAD:P2', ('         WHERE f.value <> n.value\n', '         WHERE false\n'))
m('a closed row not noticed', 'LOAD:P10', ("SELECT format('%s %s has rows, none in force on %s', n.kind, n.code, c_on) FROM p32_places n\n         WHERE EXISTS", "SELECT format('%s %s has rows, none in force on %s', n.kind, n.code, c_on) FROM p32_places n\n         WHERE false AND EXISTS"))
m('a place on no list let through', 'LOAD:P3', ("AND NOT EXISTS (SELECT 1 FROM p32_places n WHERE n.kind = p.kind_code AND n.code = p.place_code)", 'AND false'))
m('the lists compared with today, not the load date', 'LOAD:P7', ("           AND daterange(p.effective_from, p.effective_to, '[)') @> c_on\n           AND NOT EXISTS (SELECT 1 FROM p32_places n", "           AND p.effective_to IS NULL\n           AND NOT EXISTS (SELECT 1 FROM p32_places n"))
m('any earlier fact stands for the new one', 'LOAD:P11', ("AND f.fact_key IS NOT DISTINCT FROM n.key\n                                                            AND daterange(f.effective_from, f.effective_to, '[)') @> c_on)", 'AND f.fact_key IS NOT DISTINCT FROM n.key)'))
m('facts matched by their first day', 'LOAD:P8', ("AND f.fact_key IS NOT DISTINCT FROM n.key\n                                                            AND daterange(f.effective_from, f.effective_to, '[)') @> c_on)", 'AND f.fact_key IS NOT DISTINCT FROM n.key AND f.effective_from = n.since)'))
m('districts not inserted', 'APPLY:is missing, misnamed, misdated or misparented', ('WHERE n.city IS NULL AND NOT EXISTS', "WHERE n.city IS NULL AND n.kind <> 'special_purpose_district' AND NOT EXISTS"))
m('residential facts not inserted', 'APPLY:has no residential_gas_taxable', ("     WHERE NOT EXISTS (SELECT 1 FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = n.fact", "     WHERE n.fact <> 'residential_gas_taxable' AND NOT EXISTS (SELECT 1 FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = n.fact"))

# --- what charges in an area
m('the state silenced in an area', 'P2', ("RETURN p_place_kind = 'state'\n", "RETURN false\n"))
m('the area silences itself', 'P2', ("(p_place_kind = 'combined_tax_area' AND EXISTS", "(false AND EXISTS"))
m('a county always charges', 'K12', ("RETURN p_place_kind = 'state'\n", "RETURN p_place_kind IN ('state', 'county')\n"))
AD = part('CREATE OR REPLACE FUNCTION public.combined_area_admits', 'COMMENT ON FUNCTION public.combined_area_admits')
LK = part('CREATE OR REPLACE FUNCTION public.combined_area_list_known', 'COMMENT ON FUNCTION public.combined_area_list_known')
def a(name, expect, old, new): m(name, expect, within(AD, old, new))
def k(name, expect, old, new): m(name, expect, within(LK, old, new))
a("another area's facts answer", 'K12', "WHERE f.place_id = p_area_id AND f.fact_code", "WHERE f.fact_code")
a('the kind of place not compared', 'P16', "f.fact_key = p_place_kind || ':' || p_place_code", "split_part(f.fact_key, ':', 2) = p_place_code")
a('a false fact charges', 'P14', "AND f.value = 'true'::jsonb", '')
a('a fact recorded later charges', 'P12', '                      AND f.created_at <= p_recorded_at\n', '')
a('an end recorded later already counts', 'P13', 'public.end_as_known(f.effective_to, f.closed_at, p_recorded_at)', 'f.effective_to')
a('a fact charges before it starts', 'P11', "daterange(f.effective_from, public.end_as_known(", "daterange(NULL, public.end_as_known(")
a('a known end ignored', 'P13b', "daterange(f.effective_from, public.end_as_known(f.effective_to, f.closed_at, p_recorded_at), '[)')", "daterange(f.effective_from, NULL, '[)')")
a('the end day charges', 'P13b', "p_recorded_at), '[)') @> p_on)", "p_recorded_at), '[]') @> p_on)")
a('an area whose list is not known answers', 'K1', 'IF NOT public.combined_area_list_known(p_area_id, p_on, p_recorded_at) THEN', 'IF false THEN')
a('only a place that is not the area or the state is refused', 'K3c', 'IF NOT public.combined_area_list_known(p_area_id, p_on, p_recorded_at) THEN', "IF p_place_kind NOT IN ('state', 'combined_tax_area') AND NOT public.combined_area_list_known(p_area_id, p_on, p_recorded_at) THEN")
for v, l in (('p_area_id', 'K7a'), ('p_place_kind', 'K7b'), ('p_place_code', 'K7c'), ('p_on', 'K7d'), ('p_recorded_at', 'K7e')):
    a(f'the test of one place runs with no {v}', l, f'{v} IS NULL', 'false')
for v, l in (('p_area_id', 'K7f'), ('p_on', 'K7g'), ('p_recorded_at', 'K7h')):
    k(f'the test of the list runs with no {v}', l, f'{v} IS NULL', 'false')
k('any place may be asked about its list', 'K6', "AND p.kind_code = 'combined_tax_area'", '')
k("another area's word counts", 'K1', 'WHERE f.place_id = p_area_id AND f.fact_code', 'WHERE f.fact_code')
k('a list with no word on it is known when it names a place', 'K1', 'RETURN EXISTS', "RETURN p_area_id = (SELECT id FROM public.places WHERE place_code = '6109616' AND kind_code = 'combined_tax_area') OR EXISTS")
k('a list good for ever', 'K13', "THEN p_on < (f.value #>> '{}')::date", 'THEN true')
k('good for the day it names', 'K13', "THEN p_on < (f.value", "THEN p_on <= (f.value")
k('a word that names no date counts', 'K13b', 'ELSE false END', 'ELSE true END')
k('a word recorded later counts', 'K14', '                      AND f.created_at <= p_recorded_at\n', '')
k('a word counts before its first day', 'K2', "daterange(f.effective_from, public.end_as_known(", "daterange(NULL, public.end_as_known(")
k('the end of a word ignored', 'K15', 'public.end_as_known(f.effective_to, f.closed_at, p_recorded_at)', 'NULL')
k('the end of a word counts before it is recorded', 'K15b', 'public.end_as_known(f.effective_to, f.closed_at, p_recorded_at)', 'f.effective_to')
for a, l in (('p_service_location_id', 'P9'), ('p_on', 'P9b'), ('p_recorded_at', 'P9c')):
    c = 'IF p_service_location_id IS NULL OR p_on IS NULL OR p_recorded_at IS NULL THEN'
    m(f'the lookup runs with no {a}', l, (c, c.replace(f'{a} IS NULL', 'false')))
LU = part('CREATE OR REPLACE FUNCTION public.sales_tax_places_as_of', 'COMMENT ON FUNCTION public.sales_tax_places_as_of')
def u(name, expect, old, new): m(name, expect, within(LU, old, new))
u('kinds that levy nothing are listed', 'P15c', ' AND w.kind_code = ANY (t.place_kinds)', '')
u('a place the premise is outside charges', 'P4c', "     WHERE w.relation = 'within';", ';')
u('the area silences nothing', 'P2', 'CASE WHEN v_area IS NULL THEN true', 'CASE WHEN true THEN true')
u("a city's facts silence", 'P1', "p.kind_code = 'combined_tax_area');", "p.kind_code IN ('combined_tax_area', 'municipality'));")
u('the lookup reads the regulatory axis', 'P1', "p_on, 'tax', p_recorded_at) w", "p_on, 'regulatory', p_recorded_at) w")
u('memberships read as known now', 'P17', "p_on, 'tax', p_recorded_at) w", "p_on, 'tax', 'infinity'::timestamptz) w")
u('area facts read as known now', 'P12', 'p.place_code, p_on, p_recorded_at) END', "p.place_code, p_on, 'infinity'::timestamptz) END")
u('a short bill answered', 'P4', 'IF v_missing IS NOT NULL THEN', 'IF false THEN')
u('a place the area says does not charge must be recorded', 'P14b', " AND f.value = 'true'::jsonb", '')
u('a place it names from a later day must be recorded', 'P11c', 'daterange(f.effective_from, public.end_as_known(', 'daterange(NULL, public.end_as_known(')
u('a place it no longer names must be recorded', 'P13d', 'public.end_as_known(f.effective_to, f.closed_at, p_recorded_at)', 'NULL')
u('the end of its word on a place counts before it is recorded', 'P13c', 'public.end_as_known(f.effective_to, f.closed_at, p_recorded_at)', 'f.effective_to')
u('a place it names only later, as recorded, must be recorded', 'P12b', '               AND f.created_at <= p_recorded_at\n', '')
u("another area's list must be recorded", 'P2', 'WHERE f.place_id = v_area AND f.fact_code', 'WHERE f.fact_code')
u('any place with the code will do', 'P16b', "p.kind_code || ':' || p.place_code = f.fact_key", "p.place_code = split_part(f.fact_key, ':', 2)")
u('the state must be recorded everywhere', 'P1', 'CASE WHEN v_area IS NULL THEN true', 'CASE WHEN v_area IS NULL THEN false')

# --- the report of premises
OL = part('CREATE OR REPLACE FUNCTION public.sales_tax_premise_gaps', 'COMMENT ON FUNCTION public.sales_tax_premise_gaps')
def o(name, expect, *e):  # one edit (old, new) or several pairs
    t = OL
    for old, new in ([e] if isinstance(e[0], str) else e):
        assert t.count(old) == 1, (old, t.count(old)); t = t.replace(old, new)
    m(name, expect, (OL, t))
o('the report runs for no utility', 'X5', 'IF p_tenant_id IS NULL OR p_on IS NULL', 'IF p_on IS NULL')
o('the report runs for no date', 'X5b', 'IF p_tenant_id IS NULL OR p_on IS NULL', 'IF p_tenant_id IS NULL')
o("another utility's premises listed", 'X6', ("WHERE m.tenant_id = p_tenant_id AND m.axis", "WHERE m.axis"), ("WHERE l.tenant_id = p_tenant_id AND EXISTS", "WHERE EXISTS"))
o("another utility's levies counted", 'X9b', "ON t.tenant_id = p_tenant_id AND t.tax_kind", "ON t.tax_kind")
o('memberships of another day pick the premises', 'X15e', "           AND daterange(m.valid_from, m.valid_to, '[)') @> p_on\n", "           AND daterange(m.valid_from, m.valid_to, '[)') @> p_on - 1\n")
o('a voided record counts', 'X15f', ' AND m.voided_at IS NULL', '')
o('the regulatory axis counts as a tax record', 'X19', " AND m.axis = 'tax'", '')
o('one premise short ends the report', 'P18c', '\n                                    AND NOT EXISTS (SELECT 1 FROM missing n WHERE n.id = r.id)', '')
o('a place the premise is outside counts as recorded', 'X15c', " AND m.relation = 'within'", '')
o("the premise's state read as typed", 'X10', 'upper(btrim(l.state))', 'l.state')
o('another kind of place with the same code answers', 'X12b', ' AND t.place_kind = w.kind_code', '')
o('another place answers', 'X1', ' AND t.place_code = w.place_code', '')
o('a levy not in force counted', 'X7b', "AND daterange(t.effective_from, t.effective_to, '[)') @> p_on\n         WHERE", "\n         WHERE")
o("the state's own tax counted", 'X1', "WHERE w.kind_code <> 'state'", "WHERE true")
o('a home counts every tax', 'X1', "(r.ctype <> 'residential' OR (t.terms ->> 'reaches_residential')::boolean)", 'true')
o('a business counts only what reaches homes', 'X1', "(r.ctype <> 'residential' OR (t.terms ->> 'reaches_residential')::boolean)", "(t.terms ->> 'reaches_residential')::boolean")
o('exactly the limit is over', 'X1', 'OR sum(x.rate) > lim.pct', 'OR sum(x.rate) >= lim.pct')
o('services added together', 'X1', "t.service_type AS service", "'gas'::text AS service")
o('systems added together', 'X13b', "t.system_kind AS system", "'distribution'::text AS system")
o('places out of order', 'X2', 'array_agg(x.name ORDER BY x.name)', 'array_agg(x.name ORDER BY x.name DESC)')
o('a limit of another day read', 'X11', "'local_sales_tax_limit' AND daterange(f.effective_from, f.effective_to, '[)') @> p_on\n", "'local_sales_tax_limit'\n")
o("another state's limit read", 'X14', 'LEFT JOIN lim ON lim.state = x.state', 'LEFT JOIN lim ON true')
o('the lookup read as this transaction knows it, not as committed', 'P18c', "'infinity'::timestamptz) w", 'now()) w')
o('the list read as this transaction knows it, not as committed', 'K14b', "p_on, 'infinity'::timestamptz) AS known", 'p_on, now()) AS known')
o('no limit on the date passes in silence', 'X17b', ('LEFT JOIN lim ON', 'JOIN lim ON'))
o('no limit called over the limit', 'X17b', "CASE WHEN lim.pct IS NULL THEN 'limit_not_known' ELSE 'over_limit' END", "'over_limit'")
o('one premise not known ends the report', 'K9', 'WHERE NOT EXISTS (SELECT 1 FROM area a WHERE a.id = r.id AND NOT a.known)', 'WHERE true')
o('a premise not known is dropped in silence', 'K9', 'JOIN area a ON a.id = r.id AND NOT a.known', 'JOIN area a ON a.id = r.id AND false')
o('a place not recorded passes in silence', 'X9b', 'JOIN missing n ON n.id = r.id', 'JOIN missing n ON false')
o("another premise's record will do", 'P18c', "WHERE o.id = a.id AND o.kind", "WHERE o.kind")
o('a list naming no known place passes in silence', 'X16', 'LEFT JOIN public.places q', 'JOIN public.places q')
o('a place that does not charge must be recorded', 'X16b', "'sales_tax_also_charged' AND f.value = 'true'::jsonb", "'sales_tax_also_charged'")
o('a place that no longer charges must be recorded', 'X16c', "AND f.value = 'true'::jsonb\n                                   AND daterange(f.effective_from, f.effective_to, '[)') @> p_on", "AND f.value = 'true'::jsonb")

o('a place named from a later day must be recorded', 'X20', "daterange(f.effective_from, f.effective_to, '[)') @> p_on\n          LEFT JOIN", "daterange(NULL, f.effective_to, '[)') @> p_on\n          LEFT JOIN")
o('any place with the code is the place', 'X20b', "o.kind || ':' || o.code = f.fact_key", "o.code = split_part(f.fact_key, ':', 2)")

# --- the published-rate report
RG = part('CREATE OR REPLACE FUNCTION public.tax_levy_reference_gaps', 'COMMENT ON FUNCTION public.tax_levy_reference_gaps')
def g(name, expect, old, new): m(name, expect, within(RG, old, new))
g('a place the premise is outside is asked for', 'R8b', "                       AND m.relation = 'within'  -- v5.4.2-32: known to be outside is not in\n", '')
g('a silenced place is asked for', 'K14b', 'AND NOT EXISTS (SELECT 1 FROM public.premise_place_memberships a', 'AND NOT EXISTS (SELECT 1 FROM public.premise_place_memberships a JOIN public.places z ON false')
g("another premise's area silences", 'R9', 'WHERE a.service_location_id = m.service_location_id AND', 'WHERE')
g('an area the premise is outside silences', 'R4c', " AND a.relation = 'within' AND a.voided_at IS NULL", ' AND a.voided_at IS NULL')
g('a voided area silences', 'R5', " AND a.relation = 'within' AND a.voided_at IS NULL", " AND a.relation = 'within'")
g('an ended area silences', 'R6', " AND daterange(a.valid_from, a.valid_to, '[)') @> p_on", '')
g('an area silences every other place', 'R9', "THEN NOT public.combined_area_admits(a.place_id, p.kind_code, p.place_code, p_on, 'infinity'::timestamptz)", "THEN p.kind_code <> 'combined_tax_area'")
g('one area not known ends the report', 'K11', "WHEN public.combined_area_list_known(a.place_id, p_on, 'infinity'::timestamptz)", 'WHEN true')
g('an area not known silences every other place', 'K11', 'ELSE false END', "ELSE p.kind_code <> 'combined_tax_area' END")
g('any place a premise is in is asked for its list', 'R9', "CASE WHEN a.place_kind <> 'combined_tax_area' THEN false", 'CASE WHEN false THEN false')
g('the area facts read as this transaction knows them, not as committed', 'R9', "p.place_code, p_on, 'infinity'::timestamptz)", 'p.place_code, p_on, now())')
g('the word on the list read as this transaction knows it, not as committed', 'K14b', "combined_area_list_known(a.place_id, p_on, 'infinity'::timestamptz)", 'combined_area_list_known(a.place_id, p_on, now())')
# --- who may run what
for f in ('combined_area_list_known(uuid, date, timestamp with time zone)', 'combined_area_admits(uuid, text, text, date, timestamp with time zone)', 'sales_tax_places_as_of(uuid, date, timestamp with time zone)', 'sales_tax_premise_gaps(uuid, date)'):
    m(f'everyone may run {f.split("(")[0]}', 'S1', ('\nCOMMIT;', f'\nGRANT EXECUTE ON FUNCTION public.{f} TO PUBLIC;\nCOMMIT;'))
m('the core may not run them', 'S1', ('public.sales_tax_premise_gaps(uuid, date) TO tally_app, tally_core;', 'public.sales_tax_premise_gaps(uuid, date) TO tally_app;'))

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
