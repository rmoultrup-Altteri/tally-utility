# freeze-r5.py <battery count> <mutation result> <ci result>: copy the r5 files, diffs from r4, brief, md5, Codex prompt.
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
    d=R/f'{n}-frozen-r5{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r4{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r4-to-r5.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('-r1','-r5').replace('frozen r1','frozen r5')
brief=f"""# Review brief: v5.4.2-37 r5: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 5.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r5 files. All earlier reviews are open to you. **Keep your probes in a scratch folder of your own**: in round 4 two reviewers wrote over each other's.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
"""+'\n'.join(t1)+"""

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
"""+'\n'.join(t2)+"""

The live copies are identical today. What changed since r4: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

The r1 brief (`review-brief-37-r1.md`) describes the patch, its base and Ryan's calls; they stand. On r4 all three said "not yet": Codex with one blocking finding, Opus and Fable with none. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r5-plan.md` lists every finding and the answer**; read it first, then the diffs. Kyle's rulings are in GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`, batch 6. Limits L1-L12 are in the patch header. -32 (Texas places, another stream's) is also pending in `tests/ci.sh`; it is not under review.

## Calls to check in particular

- **An agency's returned payment** [R2o], now read from the ledger too: partial returns, a return undone, the time compared, a payment meant for a bill or a line. Does it miss a return, or refuse an honest cut-off?
- **The days between two steps** [R2k]: evening and evening, evening and noon, just after midnight.
- **The close floor**: evenings, copies, notices brought over.
- **Drafts, discarded drafts and bills with no day of issue** inside a consolidated bill, in `disconnect_services` and [R2l]: do the two agree?
- **The pledge terms' meaning**, as now written in the law row's note and the comments: can they still be read two ways? This is the last cheap moment.

## Known limits, not findings

The header's L1 to L12, the plan's "Left as they are", and its two readings for Kyle. Say so if a reason given there is wrong.

## Results so far (reproduce them)

- **`battery-37.sql`**: """+n256+""" checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **Is every r4 finding answered?** Name any that is half-done or wrong.
2. **Did r5 break or loosen anything** r4 had right, or refuse an honest act?
3. **Is there a path around any changed rule?**
4. **The tests.** Is any check weaker than its label?
5. **What would be costly to change after the mirror** (formats, keys, columns, seeded rows), if anything here is wrong? Mark as blocking only what must change before the mirror.

"""+probe
p=R/'review-brief-37-r5.md'; p.write_text(brief); (R/'review-brief-37-r5.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r4.md').read_text().replace('review round 4','review round 5').replace('-r4','-r5').replace('frozen r4','frozen r5').replace('the r1, r2 and r3 reviews are open to you','all earlier reviews are open to you')
(R/'codex-prompt-r5.md').write_text(c); (R/'codex-r5-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
