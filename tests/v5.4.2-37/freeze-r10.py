# freeze-r10.py <battery count> <mutation result> <ci result>: copy the r10 files, diffs from r9, brief, md5, Codex prompt.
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
    d=R/f'{n}-frozen-r10{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r9{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r9-to-r10.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('-r1','-r10').replace('frozen r1','frozen r10')
brief=f"""# Review brief: v5.4.2-37 r10: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 10: a check of the few changes since r9, not a full review.
**Reviewers:** Opus, Fable and Codex, each alone. All earlier reviews are open to you; the other two of this round are not.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
"""+'\n'.join(t1)+"""

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
"""+'\n'.join(t2)+"""

The live copies are identical today. What changed since r9: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

All three reviewers called r9 ready. r10 takes up their should-fix items, because two of them are in notes that cannot be edited after the mirror. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r10-plan.md` lists each and what r10 does with it.** Limits L1-L13 are in the patch header. -32 (Texas places) is also pending in `tests/ci.sh`; it is not under review.

## The changes

- **Both 7.45 notes**: "on the fifth working day after mailing".
- **[R2p]**: a bankruptcy spends a notice only if it was recorded since the notice went out.
- **The comment on `disconnect_rules`** defines the remaining counts; the Sealy example's day is 21. One refusal's grammar.

## Results so far

- **`battery-37.sql`**: """+n256+""" checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **The two 7.45 rows and their notes**: is every sentence right? This is the last look before they are permanent. Only this, and the new table's key and columns, can be blocking.
2. **The bankruptcy change**: does it admit a cut-off it should refuse, or still refuse an honest one?
3. **The comment's definitions**: do the code, the rows and the examples agree with them? Did r10 break or loosen anything else?

"""+probe
p=R/'review-brief-37-r10.md'; p.write_text(brief); (R/'review-brief-37-r10.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r6.md').read_text().replace('review round 6','review round 10').replace('-r6','-r10').replace('frozen r6','frozen r10')
(R/'codex-prompt-r10.md').write_text(c); (R/'codex-r10-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
