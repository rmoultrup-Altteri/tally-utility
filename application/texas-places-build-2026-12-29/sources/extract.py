#!/usr/bin/env python3
"""Tables of the Comptroller's web pages, one TSV each. usage: extract.py <folder of saved .html> <out folder>"""
import html, os, re, sys
src, out = sys.argv[1:3]
for p in ('spd', 'county', 'combined-area', 'city', 'util-cities', 'util-spd-levy', 'util-spd-eligible', 'util-spd-ineligible'):
    t = open(os.path.join(src, p + '.html'), encoding='utf-8', errors='replace').read()
    with open(os.path.join(out, f'comptroller-{p}-2026-12-29.tsv'), 'w') as f:
        tables = re.findall(r'<table.*?</table>', t, re.S)
        for m in tables[:1] if p == 'spd' else tables:   # spd: the first table is the whole list, the rest repeat it
            for r in re.findall(r'<tr.*?</tr>', m, re.S):
                c = [re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', x))).strip() for x in re.findall(r'<t[hd][^>]*>(.*?)</t[hd]>', r, re.S)]
                if c: f.write('\t'.join(c) + '\n')
