"""Independent source derivation; authored before opening expected.py/build-patch-32.py.
Run: python3 -I /tmp/codex-32/figures.py [repository root]
No imports or execution of repository Python. Differences are printed exhaustively.
"""
import csv, re, sys
from pathlib import Path
from decimal import Decimal as D
from datetime import datetime
from collections import defaultdict
from fractions import Fraction
ROOT=Path(sys.argv[1] if len(sys.argv)>1 else '/Users/ryanscomputer/code/tally-utility-rates')
S=ROOT/'application/texas-places-build-2026-12-29/sources'
def rows(pattern, sep='\t'):
    return list(csv.reader(next(S.glob(pattern)).open(encoding='utf-8-sig'),delimiter=sep))
def dec(x): return format(D(x).normalize(),'f')
def pct(x): return dec(D(x)*100)
def clean(x):
    x=re.sub(r'\s*\([^)]*\).*','',x).strip()
    x=re.sub(r' (city|town|village|CDP)$','',x)
    return re.sub(r'[^a-z0-9]','',x.lower())
def dt(x):
    for fmt in ['%m/%d/%Y','%m/%d/%y','%B %d, %Y','%b %d, %Y']:
        try:return datetime.strptime(x.replace('.',''),fmt).date().isoformat()
        except ValueError:pass
    raise ValueError(x)
def percent(x):
    x=x.replace('%','').replace('½','1/2').replace('¼','1/4')
    return dec(D(sum(Fraction(v) for v in x.split()).numerator)/D(sum(Fraction(v) for v in x.split()).denominator))
raw=rows('comptroller-taxrates*')
rates={}; names=defaultdict(set)
for r in raw:
    if len(r)!=12:continue
    for i in [0,3,6,9]:
        code=r[i+1].strip()
        if not re.fullmatch('[23456][0-9]{6}',code) or code.endswith('9999') or 'error' in r[i].lower() or 'unspecified' in r[i].lower():continue
        val=pct(r[i+2]); assert code not in rates or rates[code]==val,(code,val,rates.get(code))
        rates[code]=val; names[code].add(r[i].strip())
gaz=list(csv.DictReader(next(S.glob('census-2025*')).open(),delimiter='|'))
old=list(csv.DictReader(next(S.glob('census-st48*')).open(),delimiter='|'))
oldids={r['PLACENS'] for r in old}
cities={r['ANSICODE']:[r['GEOID'][-5:],re.sub(r' (city|town|village)$','',r['NAME'])] for r in gaz if r['FUNCSTAT']=='A' and r['LSAD']!='57'}
print('active Census cities',len(cities))
for r in csv.DictReader(next(S.glob('usgs*')).open(encoding='utf-8-sig'),delimiter='|'):
    cities[r['feature_id'].zfill(8)]=[r['census_code'],re.sub(r'^(City|Town) of ','',r['feature_name'])]
byname=defaultdict(list)
for code,(census,name) in cities.items():byname[clean(name)].append(code)
# Published rename spellings and county qualifiers; county identities from 2020 Census.
# Join old names by stable USGS identity, retaining current names.
for r in old:
    if r['PLACENS'] in cities:
        key=clean(r['PLACENAME'])
        if r['PLACENS'] not in byname[key]: byname[key].append(r['PLACENS'])
for alias,canonical in {'gary':'Gary City','buffalosprings':'Buffalo Springs Lake','sainthedwig':'St. Hedwig','saintpaul':'St. Paul','springvalley':'Spring Valley Village','sunrisebeach':'Sunrise Beach Village','villageofthehills':'The Hills','lowreycrossing':'Lowry Crossing','shenadoah':'Shenandoah'}.items():byname[alias]=byname[clean(canonical)]
byname['hillcrest']=byname['hillcrestvillage']
byname['pecos']=byname[clean('Town of Pecos')]
county_by_id={r['PLACENS']:r['COUNTIES'].lower() for r in old}
def citymatch(name,taxcode=None):
    found=byname[clean(name)]
    if len(found)>1:
        county=re.search(r'\((\w+) Co',name)
        if county: found=[c for c in found if county.group(1).lower() in county_by_id.get(c,'')]
        elif taxcode:
            # Comptroller county component is a sequential county index; Census FIPS is odd.
            countyfips=str(2*int(taxcode[1:4])-1).zfill(3)
            county_names={r[3].strip().lower() for r in raw if len(r)==12 and r[1].strip()==taxcode}
            found=[c for c in found if any(n+' county' in county_by_id.get(c,'') for n in county_names)]
    if len(found)!=1: print('UNRESOLVED city',name,taxcode,found); return None
    return found[0]
ctax={}
for code,rate in rates.items():
    if not code.startswith('2'):continue
    name=sorted(names[code])[0]
    c=citymatch(name,code)
    if c:ctax[c]=[code,rate]
res=set()
for r in rows('comptroller-util-cities*')[1:]:
    n=r[0]
    if n=='City' or clean(n) in ['briar','westminster','shoreacres']:continue
    if n=='Lakeside': n='Lakeside (Tarrant Co)'
    c=citymatch(n)
    if c:res.add(c)
derived={'cities':[],'counties':[],'transit':[],'districts':[],'areas':[]}
for c,(census,name) in cities.items():
    tax=ctax.get(c)
    derived['cities'].append([c,census,name,'1900-01-01' if c in oldids else '2025-01-01',*(tax if tax else ['','']),str(c in res).lower() if tax else ''])
county_names=sorted({c.removesuffix(' County') for r in old for c in r['COUNTIES'].split('~~~')},key=lambda n: n.lower().replace(' ','').replace('mc','mac',1) if n.startswith('Mc') else n.lower().replace(' ',''))
assert len(county_names)==254
fips={n:'48'+str(2*i+1).zfill(3) for i,n in enumerate(county_names)}
county_codes={code:fips[next(iter(names[code]))] for code in rates if code.startswith('4')}
for code,rate in rates.items():
    if code.startswith('4'):derived['counties'].append([county_codes[code],rate,code])
for r in rows('comptroller-mta*')[1:]:derived['transit'].append([r[1],r[0],dt(r[3]),pct(r[2])])
def dn(n):
    n=n.lower()
    if 'fire control' in n:return n.split('fire control')[0]+'firecontrol'
    return re.sub(r'[^a-z0-9]','',n.replace('and prevention','').replace('no.','').replace('number',''))
resd={dn(r[0]):r for r in rows('comptroller-util-spd-levy*')[1:]}
districts={}
for r in rows('comptroller-spd*')[1:]:
    if len(r)>4 and re.fullmatch('5[0-9]{6}',r[2]):districts.setdefault(r[2],[r[1],dt(r[4]),pct(r[3])])
for code in sorted(set(rates)-set(districts)):
    if not code.startswith('5'):continue
    name=sorted(names[code])[0]
    if 'Melissa' in name:
        rr=next(r for k,r in resd.items() if ('fire' in k)==('Fire' in name) and 'melissa' in k)
        districts[code]=[rr[0],dt(rr[3]),rates[code]]
    else:
        print('UNVERIFIABLE published date',code,name,'using disclosed 2025-07-01 Forney assumption')
        districts[code]=['Forney Crime Control District','2025-07-01',rates[code]]
for code,(name,date,rate) in districts.items():
    typ=next((t for t in ['crime control','fire control','emergency services','municipal development','management','health services','hospital','library','assistance','improvement','development'] if t in name.lower()),'other')
    derived['districts'].append([code,name,date,typ,rate,str(dn(name) in resd).lower()])
area=None
for r in rows('comptroller-combined-area*'):
    if len(r)<4 or not re.fullmatch('[3456][0-9]{6}',r[1]):continue
    if r[1].startswith('6'):
        c=citymatch(r[0].split('/')[0]); area=[r[1],r[0],c,dt(r[3]),percent(r[2]),[]]; derived['areas'].append(area)
    else:
        code=r[1]; kind={'3':'transit_authority','4':'county','5':'special_purpose_district'}[code[0]]
        if code.startswith('4'):code=county_codes[code]
        area[5].append(kind+':'+code)
for a in derived['areas']:
    a[5]=','.join(sorted(a[5]))
    a.append('' if a[0]=='6109616' else 'known')
patch=(ROOT/'tests/v5.4.2-32/review/patch-32-frozen-r2.sql').read_text()
for group,expected in derived.items():
    actual=[l.split('|') for l in patch.split('$'+group+'$')[1].strip().splitlines()]
    e={r[0]:r for r in expected}; a={r[0]:r for r in actual}
    print('\nGROUP',group,'source',len(expected),'patch',len(actual))
    diffs=0
    for code in sorted(e.keys()|a.keys()):
        if e.get(code)!=a.get(code):print('DIFF',code,'source=',e.get(code),'patch=',a.get(code));diffs+=1
    print('different rows',diffs)
print('residential city matches',len(res),'tax cities',len(ctax),'residential districts',len(resd))
print('\nCROSS SOURCE CHECKS')
for group,idx in [('transit',3),('districts',4),('areas',4)]:
    for r in derived[group]:
        if r[0] in rates and r[idx]!=rates[r[0]]: print('RATE DISAGREEMENT',group,r[0],r[idx],rates[r[0]])
        elif r[0] not in rates: print('PAGE ONLY',group,r[0])
state=pct(raw[0][4]); print('state rate percent',state,'frozen literal present',"NULL::text AS key, '"+state+"'::jsonb" in patch)
print('city dates', {date:sum(r[3]==date for r in derived['cities']) for date in ['1900-01-01','2025-01-01']})
print('residential true cities/districts',sum(r[-1]=='true' for r in derived['cities']),sum(r[-1]=='true' for r in derived['districts']))
print('source also-charged entries',sum(len(r[5].split(',')) if r[5] else 0 for r in derived['areas']))
print('rate facts',1+sum(bool(r[5]) for r in derived['cities'])+sum(len(derived[g]) for g in ['counties','transit','districts','areas']))
# All companion taxes carried by a rate-file area must be listed on its page.
area_by_code={r[0]:r for r in derived['areas']}
for r in raw:
    if len(r)!=12 or r[1] not in area_by_code:continue
    for i in [3,6,9]:
        code=r[i+1].strip()
        if code not in rates:continue
        key={'3':'transit_authority:','4':'county:','5':'special_purpose_district:'}[code[0]]+(county_codes[code] if code.startswith('4') else code)
        if key not in area_by_code[r[1]][5].split(','):print('RATE FILE COMPANION MISSING FROM PAGE',r[1],key)
# Corroboration only, added AFTER the independent derivation: the existing
# published Census county file verifies the ordinal/name FIPS derivation.
county_reference=ROOT/'application/places-sources/census-st48_tx_cou2020.txt'
reference={r['COUNTYNAME'].removesuffix(' County'):r['STATEFP']+r['COUNTYFP'] for r in csv.DictReader(county_reference.open(),delimiter='|')}
print('county FIPS corroboration',fips==reference)

import hashlib
def digest(lines): return hashlib.md5('\n'.join(sorted(lines)).encode()).hexdigest()
print('county code digest',digest([r[0]+'|'+r[2] for r in derived['counties']]))
print('all remittance digest',digest(['county|'+r[0]+'|'+r[2] for r in derived['counties']]+['municipality|'+r[0]+'|'+r[4] for r in derived['cities'] if r[4]]))
print('companion digest',digest([r[0]+'|'+k for r in derived['areas'] for k in r[5].split(',') if k]))
print('known count/digest',sum(r[6]=='known' for r in derived['areas']),digest([r[0] for r in derived['areas'] if r[6]=='known']))
missing={}
for r in raw:
    if len(r)!=12 or r[1] not in area_by_code: continue
    keys=set()
    for i in [3,6,9]:
        code=r[i+1].strip()
        if code not in rates: continue
        keys.add({'3':'transit_authority:','4':'county:','5':'special_purpose_district:'}[code[0]]+(county_codes[code] if code.startswith('4') else code))
    diff=set(filter(None,area_by_code[r[1]][5].split(',')))-keys
    if diff: missing[r[1]]=sorted(diff)
print('page companions missing from rate-file rows',len(missing),missing)
lookup={('county',r[0]):D(r[1]) for r in derived['counties']}
lookup.update({('transit_authority',r[0]):D(r[3]) for r in derived['transit']})
lookup.update({('special_purpose_district',r[0]):D(r[4]) for r in derived['districts']})
totals={r[0]:D(r[4])+sum((lookup[tuple(k.split(':'))] for k in r[5].split(',') if k),D(0)) for r in derived['areas']}
print('known area totals exactly 2',sum(totals[r[0]]==2 for r in derived['areas'] if r[6]=='known'))
print('Itasca source total without inference',totals['6109616'])
