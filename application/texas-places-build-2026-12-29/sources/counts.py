#!/usr/bin/env python3
"""Reproduces the counts in source-inventory.md from the files beside it."""
import collections, os, re
H = os.path.dirname(os.path.abspath(__file__)); o = lambda n: open(os.path.join(H, n), encoding='utf-8' if n.endswith('tsv') else 'latin-1').read().splitlines()
norm = lambda s: re.sub(r'\W+', '', re.sub(r'\bmt\b', 'mount', re.sub(r'\bft\b', 'fort', re.sub(r'\bst\b', 'saint', s.lower().replace('.', '').replace("'", '').replace('-', ' ')))))
R = [[x.strip() for x in l.split('\t')] for l in o('comptroller-taxrates-2026q4.txt')[1:]]; R = [f for f in R if not re.match(r'^\d{5,6}$', f[0])]
bad = re.compile('Error|Unspecified'); city, spd, tr, cty, comb = {}, {}, {}, {}, {}
for f in R:
    if f[1][:1] == '2' and not bad.search(f[0]): city.setdefault(f[1], (f[0], f[2], set()))[2].add(f[3])
    if f[1][:1] == '6': comb[f[1]] = (f[0], f[2])
    for d, i in ((cty, 3), (spd, 6), (tr, 9)):
        if f[i+1] not in ('n/a', '') and not bad.search(f[i]): d.setdefault(f[i+1], (f[i], f[i+2]))
print('rate rows', len(R), '| cities', len(city), '| counties', len(cty), '| transit', len(tr), '| districts', len(spd), '| combined areas', len(comb))
print('place names with no city code', len({f[0] for f in R if f[1] == 'n/a'}))
over = [f for f in R if sum(float(f[i] or 0) for i in (2, 5, 8, 11)) > .0200001]
print('rows over 2% local', [(f[0], f[3], f[6], f[9]) for f in over])
G = [l.split('|') for l in o('census-2025_gaz_place_48.txt')[1:]]; I = [g for g in G if not g[4].endswith('CDP') and g[6] == 'A']
co = {l.split('|')[3]: {c.replace(' County', '') for c in l.split('|')[8].split('~~~')} for l in o('census-st48_tx_place2020.txt')[1:]}
alias = {'2183045': 'garycity', '2101071': 'springvalleyvillage', '2150026': 'sunrisebeachvillage', '2227187': 'thehills', '2129104': 'postoakbend', '2152097': 'buffalospringslake'}
N = collections.defaultdict(list)
for g in I: N[norm(re.sub(r' (city|town|village)$', '', g[4]).replace('Town of Pecos', 'Pecos'))].append(g)
hit, miss = {}, []
for c, (n, _, k) in city.items():
    m = N.get(alias.get(c, norm(n)), [])
    if len(m) > 1: m = [g for g in m if co.get(g[3], set()) & k]
    if len(m) == 1: hit.setdefault(m[0][3], []).append(c)
    else: miss.append((c, n))
print('active incorporated cities (Census 2025)', len(I), '| with a Comptroller code', len(hit), '| without', len(I) - len(hit), '| codes sharing a city', [v for v in hit.values() if len(v) > 1])
print('Comptroller cities not incorporated in the Census file', miss)
print('no code:', ', '.join(g[4] for g in I if g[3] not in hit))
S = {l.split('\t')[2]: l.split('\t') for l in o('comptroller-spd-2026-12-29.tsv')[1:]}
print('district page codes', len(S), '| in the rate file only', [(k, v[0]) for k, v in spd.items() if k not in S])
U = [l.split('\t') for l in o('comptroller-util-cities-2026-12-29.tsv')]; U = [u for u in U if u[0] != 'City']
print('cities taxing residential gas', len(U), '| not in the rate file', [u[0] for u in U if norm(u[0]) not in {norm(v[0]) for v in city.values()}])
