# freeze-r7.py <battery count> <mutation result> <ci result>: copy the r7 files, diffs from r6, brief, md5, Codex prompt.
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
    d=R/f'{n}-frozen-r7{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r6{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r6-to-r7.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('-r1','-r7').replace('frozen r1','frozen r7')
brief=f"""# Review brief: v5.4.2-37 r7: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 7: a confirmation of one fix by Codex, and a reading of the few other changes since r6.
**Reviewer:** Codex, alone. All earlier reviews are open to you.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
"""+'\n'.join(t1)+"""

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
"""+'\n'.join(t2)+"""

The live copies are identical today. What changed since r6: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

On r6 Opus and Fable said "ready"; Codex said "not yet" with one should-fix, the days between two notices across a change of the clocks. Nothing was blocking. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r7-plan.md` lists each finding and the answer.** The r6 brief called Codex's round 5 "ready"; it ended "not yet" on checksum drift, and the r6 plan now says so. Limits L1-L13 are in the patch header. -32 (Texas places) is also pending in `tests/ci.sh`; it is not under review.

## The changes

- **`disconnect_notice_days`**, new: the most calendar dates between two sendings by the fixed offsets of r6 and by every time zone the places carry (`place_facts`); [R2k] reads it and says the count. It names no zone, because v5.4.2-28's battery (Z4b) forbids a function to. **So your New York pair is still refused until a place in that zone is loaded; the Chicago pair is admitted.** That is stated in L1; say if you think it is not enough.
- **The Texas row's note** names four readings that await Kyle. The mirror waits for his answers; the note is then written again, and that edit is not under review here.
- Checks and planted faults for four untested cases, and wording.

## Results so far

- **`battery-37.sql`**: """+n256+""" checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **Is your r6 finding closed?** Spring and autumn, both sides of the least wait.
2. **Did the change break or loosen anything**, or refuse an honest act?
3. **Is anything fixed at the mirror (the law row's terms, the pledge terms, the new table's key and columns) still wrong?** Only that is blocking.

"""+probe
p=R/'review-brief-37-r7.md'; p.write_text(brief); (R/'review-brief-37-r7.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r6.md').read_text().replace('review round 6','review round 7').replace('-r6','-r7').replace('frozen r6','frozen r7')
(R/'codex-prompt-r7.md').write_text(c); (R/'codex-r7-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
