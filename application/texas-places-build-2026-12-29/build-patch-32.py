#!/usr/bin/env python3
"""Writes sql/v5.4.2-32-texas-places.sql from patch-32.template.sql, the rows of tests/v5.4.2-32/expected.py, and
-30's tax_levy_reference_gaps() with the changes named below. Prints the md5."""
import collections, hashlib, os, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(H))
g = collections.defaultdict(list)
for l in subprocess.run([sys.executable, '-I', os.path.join(ROOT, 'tests/v5.4.2-32/expected.py')], capture_output=True, text=True, check=True).stdout.splitlines():
    k, v = l.split('\t'); g[k].append(v.split('|'))
two = lambda k: {r[0]: r[1] for r in g[k]}
rate = {(r[0], r[1]): r[2] for r in g['rate']}; res = {(r[0], r[1]): r[2] for r in g['residential']}
cen, tax, typ = two('census_code'), {(r[0], r[1]): r[2] for r in g['tax_code']}, two('district_type'); also = collections.defaultdict(list)
for a, k in g['also']: also[a].append(k)
known = {r[0] for r in g['list_known']}; assert {r[1] for r in g['list_known']} == {'2027-01-01'}   # the template's c_end
M, S = 'municipality', 'special_purpose_district'
L = {'CITIES': [[c, cen[c], n, d, tax.get((M, c), ''), rate.get((M, c), ''), res.get((M, c), '')] for c, n, d in g['city']],
     'COUNTIES': [[c, r, tax[k, c]] for (k, c), r in rate.items() if k == 'county'],
     'TRANSIT': [[c, n, d, rate['transit_authority', c]] for c, n, d in g['transit']],
     'DISTRICTS': [[c, n, d, typ[c], rate[S, c], res[S, c]] for c, n, d in g['district']],
     'AREAS': [[c, n, p, d, rate['combined_tax_area', c], ','.join(sorted(also[c])), 'known' if c in known else ''] for c, n, p, d in g['area']]}
t = open(os.path.join(H, 'patch-32.template.sql')).read()
def put(k, v):
    global t
    assert t.count(f'@{k}@') == 1, (k, t.count(f'@{k}@')); t = t.replace(f'@{k}@', v)
for k, v in L.items(): put(k, '\n'.join('|'.join(r) for r in sorted(v)))
for k, n in (('CITY', 'CITIES'), ('TRANSIT', 'TRANSIT'), ('DISTRICT', 'DISTRICTS'), ('AREA', 'AREAS'), ('COUNTY', 'COUNTIES')): put('N_' + k, f'{len(L[n]):,}')
md5 = lambda n: hashlib.md5(open(os.path.join(H, 'sources', n), 'rb').read()).hexdigest()
put('MD5_RATE', md5('comptroller-taxrates-2026q4.txt')); put('MD5_GAZ', md5('census-2025_gaz_place_48.txt')); put('STATE', rate['state', 'TX'])
s = open(os.path.join(ROOT, 'sql/v5.4.2-30-tax-levies-and-taxability.sql')).read()
i = s.index('CREATE OR REPLACE FUNCTION public.tax_levy_reference_gaps('); j = s.index('REVOKE ALL ON FUNCTION public.tax_levy_as_of(', i); f = s[i:j]
for a, b in (
    ("                     WHERE m.place_id = p.id AND m.tenant_id = p_tenant_id AND m.axis = 'tax' AND m.voided_at IS NULL\n                       AND daterange(m.valid_from, m.valid_to, '[)') @> p_on)\n",
     "                     WHERE m.place_id = p.id AND m.tenant_id = p_tenant_id AND m.axis = 'tax' AND m.voided_at IS NULL\n                       AND m.relation = 'within'  -- v5.4.2-32: known to be outside is not in\n                       AND daterange(m.valid_from, m.valid_to, '[)') @> p_on\n"
     "                       -- v5.4.2-32: a combined tax area the premise is in silences the places its facts do not name;\n                       -- one whose list is not known silences nothing (a false alarm, never a missed one)\n                       AND NOT EXISTS (SELECT 1 FROM public.premise_place_memberships a\n                                        WHERE a.service_location_id = m.service_location_id AND a.axis = 'tax' AND a.relation = 'within' AND a.voided_at IS NULL\n"
     "                                          AND daterange(a.valid_from, a.valid_to, '[)') @> p_on\n                                          AND CASE WHEN a.place_kind <> 'combined_tax_area' THEN false  -- first: the two below refuse any other place\n                                                   WHEN public.combined_area_list_known(a.place_id, p_on, 'infinity'::timestamptz)\n                                                   THEN NOT public.combined_area_admits(a.place_id, p.kind_code, p.place_code, p_on, 'infinity'::timestamptz) ELSE false END))\n"),
    ("that publishes a rate while the utility has no levy of it (levy_id and levy_rate_percent NULL).", "that publishes a rate while the utility has no levy of it (levy_id and levy_rate_percent NULL); since v5.4.2-32 not a place a combined tax area silences at every such premise, nor one the premises are known to be outside; an area whose list is not known silences nothing.")):
    assert f.count(a) == 1, a[:60]; f = f.replace(a, b)
put('GAPS', f.rstrip() + '\n')
out = os.path.join(ROOT, 'sql/v5.4.2-32-texas-places.sql'); open(out, 'w').write(t); print(hashlib.md5(t.encode()).hexdigest(), t.count('\n'), 'lines')
