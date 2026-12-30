import os,re,sys
D=os.path.dirname(os.path.abspath(__file__))+'/'  # compares each combined area with its city's rate (v5.4.2-32-design.md 1)
R=[[x.strip() for x in l.split('\t')] for l in open(D+'comptroller-taxrates-2026q4.txt',encoding='latin-1').read().splitlines()[1:]]
R=[f for f in R if not re.match(r'^\d{5,6}$',f[0])]
city={f[0].lower().replace('.',''):float(f[2]) for f in R if f[1][:1]=='2'}
frac={'¼':.25,'¾':.75,'½':.5,'1/2':.5,'1/4':.25,'3/4':.75,'3/8':.375,'1/8':.125,'5/8':.625,'7/8':.875}
def pc(s):
    s=s.replace('%','').strip(); t=0
    for p in s.split(): t+=frac.get(p) if p in frac else float(p) if '/' not in p else 0
    return round(t,4)
A=[]
for l in open(D+'comptroller-combined-area-2026-12-29.tsv',encoding='utf-8').read().splitlines():
    c=l.split('\t')
    if c[0].startswith('Combined Area Name'): new=True; continue
    if new: A.append([c,[]]); new=False
    else: A[-1][1].append(c)
edi={f[1]:f for f in R if f[1][:1]=='6'}
print('page areas',len(A),'edi',len(edi),'page not edi',[a[0][:2] for a in A if a[0][1] not in edi],'edi not page',[(k,edi[k][0]) for k in edi if k not in {a[0][1] for a in A}])
diff=[];same=0;unk=[]
for a,comp in A:
    try: r=pc(a[2]); tot=r+sum(pc(c[2]) for c in comp)
    except Exception as e: print('PARSE',a,comp); continue
    n=a[0].split('/')[0].strip().lower(); cr=city.get(n)
    if a[1] in edi and abs(float(edi[a[1]][2])*100-r)>1e-9: print('rate differs page/edi',a,edi[a[1]][2])
    if abs(tot-2)>1e-9: print('total not 2% (page alone)',a[0],tot,comp)
    if cr is None: unk.append(a[0])
    elif abs(cr*100-r)>1e-9: diff.append((a[0],cr*100,r))
    else: same+=1
print('same as city',same,'different',len(diff)); [print('  ',d) for d in diff]; print('city not matched',unk)
