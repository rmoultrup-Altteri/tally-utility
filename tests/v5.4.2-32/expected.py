#!/usr/bin/env python3
"""v5.4.2-32: the rows the load must hold, worked out from the published files alone (never from the patch).
  expected.py [rows]      every row, as kind<TAB>fields
  expected.py digests     count and md5 per group: the figures battery-32 checks
Refuses (exit 1) when the published files disagree with each other in a way the design does not explain."""
import collections, datetime, hashlib, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'application/texas-places-build-2026-12-29/sources')
Q = '2026-10-01'                      # the quarter the rate file is for
def lines(n): return open(os.path.join(SRC, n), encoding='utf-8' if n.endswith('.tsv') else 'latin-1').read().splitlines()
def die(m): sys.exit('SOURCES DISAGREE: ' + m)
def norm(s):
    s = s.lower().replace('.', '').replace("'", '').replace('-', ' ')
    for a, b in (('st', 'saint'), ('mt', 'mount'), ('ft', 'fort')): s = re.sub(rf'\b{a}\b', b, s)
    return re.sub(r'\W+', '', s)
def pct(f): return format((round(float(f) * 100, 6)), 'g')
def words(s):                          # "1 1/2%", "½%"
    t = 0
    for p in s.replace('½', ' 1/2').replace('¼', ' 1/4').replace('¾', ' 3/4').replace('%', '').split():
        a, _, b = p.partition('/'); t += float(a) / float(b or 1)
    return round(t, 6)
def day(s):
    for f in ('%m/%d/%y', '%m/%d/%Y', '%B %d, %Y', '%b. %d, %Y'):
        try: d = datetime.datetime.strptime(s, f).date()
        except ValueError: continue
        return (d.replace(year=d.year - 100) if d.year > 2027 else d).isoformat()
    die('date ' + s)

R = [[x.strip() for x in l.split('\t')] for l in lines('comptroller-taxrates-2026q4.txt')]
STATE = pct(R[0][4]); R = [f for f in R[1:] if not re.match(r'^\d{5,6}$', f[0]) and not any(re.match('Error|Unspecified|Combined Error|Combined Unspec', f[i]) for i in (0, 3, 6, 9))]
fips = {norm(l.split('|')[4].replace(' County', '')): l.split('|')[1] + l.split('|')[2]
        for l in open(os.path.join(ROOT, 'application/places-sources/census-st48_tx_cou2020.txt'), encoding='latin-1').read().splitlines()[1:]}
rate, city, county, area_rows = {}, {}, {}, collections.defaultdict(list)
def put(c, r):
    if rate.setdefault(c, r) != r: die(f'{c} has two rates')
for f in R:
    if f[1][:1] == '2': put(f[1], f[2]); city.setdefault(f[1], (f[0], set()))[1].add(f[3])
    if f[1][:1] == '6': put(f[1], f[2]); area_rows[f[1]].append(f)
    if f[4] not in ('n/a', ''): put(f[4], f[5]); county[f[4]] = fips[norm(f[3])]
    for i in (6, 9):
        if f[i + 1] not in ('n/a', ''): put(f[i + 1], f[i + 2])

out = collections.defaultdict(list)
# ---- cities: every active incorporated city of the Census list, and every place that levies a city sales tax
G = [l.split('|') for l in lines('census-2025_gaz_place_48.txt')[1:]]
old = {l.split('|')[3]: {norm(c.replace(' County', '')) for c in l.split('|')[8].split('~~~')} for l in lines('census-st48_tx_place2020.txt')[1:]}
strip = lambda n: re.sub(r' (city|town|village)$', '', n)
places = {g[3]: (strip(g[4]), g[1][2:]) for g in G if not g[4].endswith(' CDP') and g[6] == 'A'}
extra = {'2184142': ('01378050', 'Brock', '10468'), '2235034': ('02832593', 'Bloomington', '08800'), '2175090': ('02413030', 'Mustang', '50184')}
alias = {'2183045': 'Gary City', '2101071': 'Spring Valley Village', '2150026': 'Sunrise Beach Village', '2227187': 'The Hills', '2152097': 'Buffalo Springs Lake'}
usgs = {l.split('|')[0].zfill(8) for l in lines('usgs-federal-codes-extract.txt')[1:]}
by = collections.defaultdict(list)
for k, (n, _) in places.items(): by[norm(n.replace('Town of ', ''))].append(k)
code_of = {}
for c, (n, cos) in city.items():
    if c in extra:
        k, nm, cen = extra[c]
        if k not in usgs or k in places: die(f'{nm}: not as the USGS extract has it')
        places[k] = (nm, cen); code_of[c] = k; continue
    m = by.get(norm(alias.get(c, n)), [])
    if len(m) > 1: m = [k for k in m if old.get(k, set()) & {norm(x) for x in cos}]
    if len(m) != 1 or m[0] in code_of.values(): die(f'{c} {n} matches {m}')
    code_of[c] = m[0]
tax_code = {v: k for k, v in code_of.items()}
newer = {k for k in places if k not in old}
for k, (n, cen) in places.items():
    out['city'].append((k, n, '2025-01-01' if k in newer else '1900-01-01'))
    out['census_code'].append((k, cen))
    if k in tax_code: out['tax_code'].append(('municipality', k, tax_code[k])); out['rate'].append(('municipality', k, pct(rate[tax_code[k]])))
# ---- residential gas: a city or district with a rate; true when the published list has it
listed = {l.split('\t')[0] for l in lines('comptroller-util-cities-2026-12-29.tsv')} - {'City'}
fix = {'Fairview (Collin Co)': '2043063', 'Lowrey Crossing': 'Lowry Crossing', 'Shenadoah': 'Shenandoah'}
taxing, lost = set(), []
name_to = collections.defaultdict(set)
for c, (n, cos) in city.items(): name_to[norm(n)].add(c)
for l in listed:
    m = re.match(r'(.*?) \((.*) Co\)$', l); n, co = (m[1], m[2]) if m else (l, None)
    hit = name_to.get(norm(fix.get(l, n) if not m else n), set())
    if co: hit = {c for c in hit if norm(co) in {norm(x) for x in city[c][1]}} or hit
    if len(hit) > 1: die(f'residential list: {l} matches {hit}')
    if hit: taxing |= hit
    else: lost.append(l)
if sorted(lost) != ['Briar', 'Shoreacres', 'Westminster']: die(f'residential cities with no rate: {sorted(lost)}')
for c, k in code_of.items(): out['residential'].append(('municipality', k, str(c in taxing).lower()))
# ---- county, transit, districts
for c, k in county.items(): out['rate'].append(('county', k, pct(rate[c]))); out['tax_code'].append(('county', k, c))
T = [l.split('\t') for l in lines('comptroller-mta-2026-12-29.tsv')[1:]]
for n, c, r, d in T:
    if float(r) != float(rate[c]): die(f'transit {n}: page {r}, file {rate[c]}')
    out['transit'].append((c, n, day(d))); out['rate'].append(('transit_authority', c, pct(r)))
SP = {}
for l in lines('comptroller-spd-2026-12-29.tsv')[1:]:
    r = l.split('\t'); SP.setdefault(r[2], (r[1], r[3], day(r[4])))
SP['5129612'] = ('Forney Crime Control and Prevention District', '.0025', '2025-07-01')   # not on the district page. The name is the city page's; the date is the first quarter seen (the 2025 3rd-quarter file has it, the 2nd's does not: read 2026-12-29, not saved)
if not any(l.startswith(SP['5129612'][0] + '\t5129612\t') for l in lines('comptroller-city-2026-12-29.tsv')): die("Forney's crime district: not as the city page has it")
SP['5043553'] = ('Melissa Crime Control and Prevention District', '.0025', '2025-04-01')   # its date is on the residential list
SP['5043562'] = ('Melissa Fire Control, Prevention and EMS District', '.0025', '2025-04-01')
file_spd = {c for c in rate if c[0] == '5'}
if set(SP) != file_spd: die(f'districts on one list only: {set(SP) ^ file_spd}')
def key(n):                            # city + what it is: 'Corinth Fire Control, Prevention and Emergency Medical Services District' = 'corinth/fire'
    m = re.match(r'(.*?) (Crime|Fire) Control', n)
    return norm(m[1]) + '/' + m[2] if m else norm(n)
levy = [l.split('\t') for l in lines('comptroller-util-spd-levy-2026-12-29.tsv')[1:]]
sk = collections.defaultdict(set)
for c, v in SP.items(): sk[key(v[0])].add(c)
spdtax = set()
for l in levy:
    h = sk.get(key(l[0]), set())
    if len(h) != 1: die(f'residential district {l[0]} matches {h}')
    spdtax |= h
def dtype(n):
    for t in ('Emergency Services', 'Crime Control', 'Fire Control', 'Municipal Development', 'Library', 'Hospital', 'Health Services', 'Assistance', 'Management', 'Improvement', 'Development'):
        if t.lower() in n.lower(): return t.lower()
    return 'other'
for c, (n, r, d) in SP.items():
    if float(r) != float(rate[c]): die(f'district {n}: page {r}, file {rate[c]}')
    out['district'].append((c, n, d)); out['rate'].append(('special_purpose_district', c, pct(r)))
    out['district_type'].append((c, dtype(n))); out['residential'].append(('special_purpose_district', c, str(c in spdtax).lower()))
# ---- combined areas: rate and county from the file; name, date and the other places that still charge from the page
A, new = {}, False
for l in lines('comptroller-combined-area-2026-12-29.tsv'):
    r = l.split('\t')
    if r[0].startswith('Combined Area Name'): new = True; continue
    if new:
        cur, new = r[1], False
        if cur == '6016627' and cur not in rate: rate[cur] = str(words(r[2]) / 100); area_rows[cur] = []   # Johnson City / ESD 1: on the page since 2021, never in the file
        A[cur] = [r[0], words(r[2]), day(r[3]), set()]
    elif cur: A[cur][3].add(r[1])
if set(A) != set(area_rows): die(f'areas on one list only: {set(A) ^ set(area_rows)}')
cn = {norm(places[k][0].replace('Town of ', '')): k for c, k in code_of.items()}
UNKNOWN, page_only = '6109616', set()
UNTIL = '2027-01-01'                       # the lists are the quarter's: known to its end (Ryan 2026-12-30)
for c, (n, r, d, also) in A.items():
    if abs(r - float(rate[c]) * 100) > 1e-9: die(f'area {n}: page {r}, file {rate[c]}')
    also = set(also)
    infile = {x for f in area_rows[c] for x in (f[4], f[7], f[10]) if x not in ('n/a', '')}
    if infile - also: die(f'area {n}: the rate file names {infile - also}, the page does not')
    if area_rows[c] and also - infile: page_only.add(c)        # the page names a place the rate file leaves out: the page is taken
    tot = float(rate[c]) + sum(float(rate[x]) for x in also)
    if c == UNKNOWN:                                           # Itasca: what still charges is not known (Ryan 2026-12-30); neither list names a place, and the rate falls short of the limit
        if also or abs(tot - .015) > 1e-9: die(f'area {n}: the lists now say {sorted(also)}, {tot}')
    elif abs(tot - .02) > 1e-9: die(f'area {n}: {tot} with {sorted(also)}')
    else: out['list_known'].append((c, UNTIL))
    par = cn.get(norm(n.split('/')[0]))
    if not par: die(f'area {n}: no city')
    out['area'].append((c, n, par, d)); out['rate'].append(('combined_tax_area', c, pct(rate[c])))
    for x in also: out['also'].append((c, {'4': 'county:' + county.get(x, '?'), '5': 'special_purpose_district:' + x, '3': 'transit_authority:' + x}[x[0]]))
if page_only != {'6011604', '6212610', '6089601', '6105040', '6109625', '6163637', '6227070', '6227677', '6246656', '6246674'}: die(f'areas whose two lists differ: {sorted(page_only)}')
out['rate'].append(('state', 'TX', STATE))
if __name__ == '__main__':
    for g in sorted(out):
        rows = sorted('|'.join(t) for t in out[g])
        if len(rows) != len(set(rows)): die(f'{g}: a row twice')
        if sys.argv[1:] == ['digests']: print(g, len(rows), hashlib.md5('\n'.join(rows).encode()).hexdigest())
        else: print('\n'.join(g + '\t' + r for r in rows))
