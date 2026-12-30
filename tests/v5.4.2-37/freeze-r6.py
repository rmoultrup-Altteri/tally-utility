# freeze-r6.py <battery count> <mutation result> <ci result>: copy the r6 files, diffs from r5, brief, md5, Codex prompt.
import sys,hashlib,shutil,subprocess,re
from pathlib import Path
n256,mut,ci=sys.argv[1:4]
T=Path('tests/v5.4.2-37'); R=T/'review'; md=lambda p:hashlib.md5(Path(p).read_bytes()).hexdigest()
F=[('sql/v5.4.2-37-cutoffs.sql','patch-37','.sql'),(T/'battery-37.sql','battery-37','.sql'),(T/'terms-37.py','terms-37','.py'),
(T/'races/disconnect-37.sh','disconnect-37','.sh'),(T/'mutations-37.py','mutations-37','.py'),(T/'fill-manifest.py','fill-manifest-37','.py'),
(T/'make-schemas.py','make-schemas-37','.py'),(T/'embed.py','embed-37','.py'),
('tests/v5.4.2-19/battery-19.sql','battery-19-for-37','.sql'),('tests/v5.4.2-24/battery-24.sql','battery-24-for-37','.sql'),
('tests/v5.4.2-24/races/suspense-24.sh','suspense-24-for-37','.sh'),('tests/v5.4.2-26/battery-26.sql','battery-26-for-37','.sql'),
('tests/v5.4.2-26/races/collections-26.sh','collections-26-for-37','.sh'),('tests/v5.4.2-33/battery-33.sql','battery-33-for-37','.sql'),
('tests/v5.4.2-34/battery-34.sql','battery-34-for-37','.sql'),('tests/v5.4.2-34/races/communications-34.sh','communications-34-for-37','.sh')]
t1=[];diffs=[]
for src,n,x in F:
    d=R/f'{n}-frozen-r6{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r5{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r5-to-r6.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('-r1','-r6').replace('frozen r1','frozen r6')
brief=f"""# Review brief: v5.4.2-37 r6: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 6: a check of the changes since r5, not a full review.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r6 files. All earlier reviews are open to you. **Keep your probes in a scratch folder of your own**: in round 4 two reviewers wrote over each other's.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
"""+'\n'.join(t1)+"""

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
"""+'\n'.join(t2)+"""

The live copies are identical today. What changed since r5: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

On r5 Codex said "ready"; Opus and Fable said "not yet" with nothing blocking, and that no further full round was needed once their items were fixed. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r6-plan.md` lists each and the answer.** Read it first, then the diffs; review what changed and what it touches. Kyle's rulings are in GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`, batch 6. Limits L1-L13 are in the patch header. -32 (Texas places) is also pending in `tests/ci.sh`; it is not under review.

## The changes

- **The Texas law row's note** and the table comments: a short pledge nobody made up or accepted. The row is seeded once.
- **An agency's returned payment** [R2o]: bills compared by family; the ledger's day before the status's.
- **The days between two steps** [R2k]: the most any US zone counts.
- **The close floor**: one inert clause removed.

## Known limits, not findings

The header's L1 to L13, "Left as they are" in the r5 plan, and its two readings for Kyle (asked 2026-12-30). Also with Kyle since 2026-12-30, from the scenarios: whether the five working days after the due date and the notice's five may overlap (the Texas example's header says they may, the scenarios say not), the freeze forecast's high or low, and a broken plan's medical hold. The mirror may wait for those; the review does not.

## Results so far

- **`battery-37.sql`**: """+n256+""" checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **Is each r5 finding answered?**
2. **Did r6 break or loosen anything** r5 had right, or refuse an honest act?
3. **Is anything that is fixed at the mirror (the law row, the pledge terms, the new table's key and columns) still wrong?** Only that is blocking.

"""+probe
p=R/'review-brief-37-r6.md'; p.write_text(brief); (R/'review-brief-37-r6.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r5.md').read_text().replace('review round 5','review round 6').replace('-r5','-r6').replace('frozen r5','frozen r6')
(R/'codex-prompt-r6.md').write_text(c); (R/'codex-r6-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
