# freeze-r9.py <battery count> <mutation result> <ci result>: copy the r9 files, diffs from r8, brief, md5, Codex prompt.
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
    d=R/f'{n}-frozen-r9{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r8{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r8-to-r9.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('-r1','-r9').replace('frozen r1','frozen r9')
brief=f"""# Review brief: v5.4.2-37 r9: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 9: a check of the changes since r8, not a full review.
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

The live copies are identical today. What changed since r8: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

r8 put Kyle's nine answers of 2026-12-30 (GBM `application/kyle-decisions-2026-12-30-cut-offs-and-pledges.md`) into the patch. Codex and Opus called it ready; Fable did not, for one blocking item in a permanent row. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r9-plan.md` lists every finding and what r9 does with it.** Limits L1-L13 are in the patch header. -32 (Texas places) is also pending in `tests/ci.sh`; it is not under review.

## The changes

- **The small commercial 7.45 row** no longer has a payment plan stop anything, as before r8. **Both 7.45 notes** give Kyle's worked dates.
- **How each count of days is read** is defined in the comment on `disconnect_rules`; `after_due` may be 0, and three city examples say so.
- **The comparison** gives a law on the due date one calendar day's credit against a tariff on delinquency.
- **[R2p]** allows for the hour a notice went out, and also reads a bankruptcy stay, a deployment and a moratorium.

## Results so far

- **`battery-37.sql`**: """+n256+""" checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **The two 7.45 rows and their notes**: are they right against `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt` and Kyle's answers? They cannot be edited after the mirror. Only this, and the new table's key and columns, can be blocking.
2. **The definitions in the table comment**: do the code, the refusals, every seeded row and every example agree with them?
3. **Is each finding answered**, and did r9 break or loosen anything else?

"""+probe
p=R/'review-brief-37-r9.md'; p.write_text(brief); (R/'review-brief-37-r9.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r6.md').read_text().replace('review round 6','review round 9').replace('-r6','-r9').replace('frozen r6','frozen r9')
(R/'codex-prompt-r9.md').write_text(c); (R/'codex-r9-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
