# freeze2.py <mutation result> <ci result>: copy the r2 files, diffs from r1, brief, md5, Codex prompt.
import sys,hashlib,shutil,subprocess,re
from pathlib import Path
mut,ci=sys.argv[1:3]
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
    d=R/f'{n}-frozen-r2{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r1{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r1-to-r2.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('frozen-r1','frozen-r2').replace('codex-r1','codex-r2').replace('frozen r1','frozen r2').replace('<you>-r1','<you>-r2')
brief=f"""# Review brief: v5.4.2-37 r2: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 2.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r2 files. All three r1 reviews are open to you.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
"""+'\n'.join(t1)+"""

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
"""+'\n'.join(t2)+"""

The live copies are identical today. What changed since r1: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

The r1 brief (`review-brief-37-r1.md`) describes the patch, its base and Ryan's calls; they stand. All three r1 reviews said "not yet". **`application/collections-rules-build-2026-12-23/v5.4.2-37-r2-plan.md` lists every finding, the answer and its check**; read it first. The design is `v5.4.2-37-design.md` beside it. Limits L1-L9 are in the patch header. `tests/ci.sh`'s PENDING list also holds -32 (Texas places, another stream's patch); it is not under review.

## Calls to check in particular

- **Is each r1 finding closed**, by the rule stated and not only for the example given? Does its check fail without the fix?
- **A notice that named a day too soon** [R3f] is measured by the tariff its own notice decision cited. What if that decision cites none, or several, or the notice has no decision? Does Ryan's ruling (the rule of the day of the cut-off decides the wait) still hold for a tariff lengthened and one shortened in between?
- **Steps in order** [R2k]: several languages per step, several services with different step lists, equal days, a step cited twice.
- **`disconnect_services`**: NULL (bill and meter disagree) against empty (nobody says), in every caller. Bills with only general lines, consolidated bills, children at other premises.
- **A notice serves once** [R2m]: orders, blocked or superseded executions, location-wide and meter-level cut-offs, two at once.
- **A bill paid or void** [R2l]: a part payment, a payment reversed, a corrected bill.
- **The medical hold** [R6c, R6e, R6f, R6g]: the later of request and statement in the terms, the governing day and the close floors; a shorter hold only where law and tariff both allow it.
- **Weather** [R5c, R5g]: hours measured in UTC from the day's first moment; one station.
- **The stops list** [F1c]: is any honest tariff refused, or any promised protection still left out?
- **The law rows**: the senior's delay for city and district homes, the unread district rows, the city rows' start date.
- **The scenarios' note of 2026-12-30** (the plan's section of that name): is any of the three points left for later really blocking, above all the calendar-day count of a rule in working days (L2)?
- **The ports** of -19 and -33 changed again (stops lists, hold terms): same meaning, not weakened?

## Results so far (reproduce them)

- **`battery-37.sql`**: 256 checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **Is every r1 finding answered?** Name any that is half-done or wrong.
2. **Did r2 break or loosen anything** r1 had right, or refuse an honest act?
3. **Is there a path around any new rule?** Try each role, isolation level and statement shape, and a superuser history load.
4. **Concurrency.** Is any wait, retry or lock order wrong or missing in the new clauses?
5. **The tests.** Is any check weaker than its label? What is missing?
6. **Limits L1-L9** and the plan's "Limits kept": is any of them actually blocking?

"""+probe
p=R/'review-brief-37-r2.md'; p.write_text(brief); (R/'review-brief-37-r2.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r1.md').read_text().replace('review round 1','review round 2').replace('brief-37-r1','brief-37-r2').replace('codex-r1','codex-r2').replace('frozen r1','frozen r2').replace('Do not read `opus-*.md` or `fable-*.md`.','Do not read `opus-r2.md` or `fable-r2.md`; the r1 reviews are open to you.')
(R/'codex-prompt-r2.md').write_text(c); (R/'codex-r2-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
