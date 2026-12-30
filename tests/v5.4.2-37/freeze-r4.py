# freeze-r4.py <battery count> <mutation result> <ci result>: copy the r4 files, diffs from r3, brief, md5, Codex prompt.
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
    d=R/f'{n}-frozen-r4{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r3{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r3-to-r4.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('-r1','-r4').replace('frozen r1','frozen r4')
brief=f"""# Review brief: v5.4.2-37 r4: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 4.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r4 files. All r1, r2 and r3 reviews are open to you.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
"""+'\n'.join(t1)+"""

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
"""+'\n'.join(t2)+"""

The live copies are identical today. What changed since r3: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

The r1 brief (`review-brief-37-r1.md`) describes the patch, its base and Ryan's calls; they stand. On r3, Opus and Codex said "not yet", Fable "ready" with four things to fix. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r4-plan.md` lists every finding and the answer, and what Kyle's rulings of 2026-12-02 changed**; read it first, then the diffs. The rulings are in GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`, batch 6. Limits L1-L12 are in the patch header. -32 (Texas places, another stream's) is also pending in `tests/ci.sh`; it is not under review.

## Calls to check in particular

- **The pledge terms, before the format is fixed at the mirror:** `protects` (three ends) and `short_pledge` (three answers), their comparison with the law, and the Texas residential row. Is each ruling said rightly? Can a term be read two ways? Is the ranking of `short_pledge` right?
- **`agency_pledge_acceptances`:** its key, columns, fences, tenancy, and the lock it shares with a pledge's events.
- **An agency's returned payment** [R2o]: which payments count, the time compared, the statuses a payment can pass through, a payment restricted to a bill or a line, and whether it refuses an honest cut-off.
- **The day a notice names** [R3f] and the days between steps [R2k], by each day an evening sending may have gone out.
- **Which bills inside a consolidated bill keep a notice alive** [R2l], and what a notice would stop (`disconnect_services`): several services, fees, drafts, other premises, a bill voided and issued again.
- **The close floor** now counts notices sent: does it hold a rule open that should close, or miss one?
- **The tests:** does each new check fail without its fix, for the reason its label gives?

## Known limits, not findings

L10 to L12 in the header, and "Left as they are" in the plan. Say so if a reason given there is wrong.

## Results so far (reproduce them)

- **`battery-37.sql`**: """+n256+""" checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes, DR10 new. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **Is every r3 finding answered?** Name any that is half-done or wrong.
2. **Did r4 break or loosen anything** r3 had right, or refuse an honest act?
3. **Is there a path around any new rule?** Try each role, isolation level and statement shape.
4. **Do the pledge terms and the bounced-payment rule say what Kyle ruled?**
5. **The tests.** Is any check weaker than its label?
6. **What would be costly to change after the mirror** (formats, keys, columns, seeded rows), if anything here is wrong?

"""+probe
p=R/'review-brief-37-r4.md'; p.write_text(brief); (R/'review-brief-37-r4.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r3.md').read_text().replace('review round 3','review round 4').replace('-r3','-r4').replace('frozen r3','frozen r4').replace('the r1 and r2 reviews are open to you','the r1, r2 and r3 reviews are open to you')
(R/'codex-prompt-r4.md').write_text(c); (R/'codex-r4-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
