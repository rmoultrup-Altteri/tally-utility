#!/usr/bin/env python3
"""Tables of the Comptroller's web pages, one TSV each. usage: extract.py <folder of saved .html> <out folder>"""
import html, os, re, sys
src, out = sys.argv[1:3]
for p in ('spd', 'county', 'city', 'util-cities', 'util-spd-levy', 'util-spd-eligible', 'util-spd-ineligible'):
    t = open(os.path.join(src, p + '.html'), encoding='utf-8', errors='replace').read()
    with open(os.path.join(out, f'comptroller-{p}-2026-12-29.tsv'), 'w') as f:
        tables = re.findall(r'<table.*?</table>', t, re.S)
        for m in tables[:1] if p == 'spd' else tables:   # spd: the first table is the whole list, the rest repeat it
            for r in re.findall(r'<tr.*?</tr>', m, re.S):
                c = [re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', x))).strip() for x in re.findall(r'<t[hd][^>]*>(.*?)</t[hd]>', r, re.S)]
                if c: f.write('\t'.join(c) + '\n')

# The combined-area page's rows are not all closed <tr>s: read its text. One line per row, an area's first.
t = open(os.path.join(src, 'combined-area.html'), encoding='utf-8', errors='replace').read()
t = re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', re.sub(r'(?s)<(script|style|svg).*?</\1>', '', t))))
with open(os.path.join(out, 'comptroller-combined-area-2026-12-29.tsv'), 'w') as f:
    for block in t.split('Combined Area Name Local Code Rate Effective Date ')[1:]:
        block = re.split(r' The [^.]*? combined area is ', block)[0]
        f.write('Combined Area Name\tLocal Code\tRate\tEffective Date\n')
        for m in re.finditer(r'(\S.*?) ([3-6]\d{6}) ((?:\d )?[\d/½¼¾]+ ?%)(?: (\d\d/\d\d/(?:\d{4}|\d\d)))?', block):
            f.write('\t'.join([m[1], m[2], m[3], m[4] or '']) + '\n')
