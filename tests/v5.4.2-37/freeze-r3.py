# freeze-r3.py <battery count> <mutation result> <ci result>: copy the r3 files, diffs from r2, brief, md5, Codex prompt.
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
    d=R/f'{n}-frozen-r3{x}'; assert not d.exists(),d; shutil.copyfile(src,d); t1.append(f'| `{d}` | `{md(d)}` |')
    o=R/f'{n}-frozen-r2{x}'
    if o.exists() and o.read_bytes()!=d.read_bytes():
        g=R/f'{n}-r2-to-r3.diff'; g.write_text(subprocess.run(['diff','-u',str(o),str(d)],capture_output=True,text=True).stdout); diffs.append(g.name)
law=sorted([*Path('law/disconnect').glob('*.*'),*Path('law/disconnect/examples').glob('*.yaml'),*Path('law/fixtures/disconnect-states/examples').glob('*.yaml')])
t2=[f'| `{p}` | `{md(p)}` |' for p in law if p.is_file()]
b=(R/'review-brief-37-r1.md').read_text()
def cut(a,z): i=b.index(a); return b[i:b.index(z,i)] if z else b[i:]
probe=cut('## How to probe',None).replace('-r1','-r3').replace('frozen r1','frozen r3')
brief=f"""# Review brief: v5.4.2-37 r3: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 3.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r3 files. All r1 and r2 reviews are open to you.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
"""+'\n'.join(t1)+"""

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
"""+'\n'.join(t2)+"""

The live copies are identical today. What changed since r2: """+', '.join(f'`{d}`' for d in diffs)+""".

## Background

The r1 brief (`review-brief-37-r1.md`) describes the patch, its base and Ryan's calls; they stand. On r2, Opus and Codex said "not yet", Fable "ready" with five things to fix. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r3-plan.md` lists every finding and the answer**; read it first, then the diffs. The r2 plan and the design are beside it. Limits L1-L9 are in the patch header. -32 (Texas places, another stream's) is also pending in `tests/ci.sh`; it is not under review.

## Calls to check in particular

- **Is each r2 finding closed**, by the rule stated and not only for the example given?
- **The format gained a required term, `wait_until`** (`cutoff` or `next_step`), and the format is fixed at the mirror. Is it the right shape? Does the comparison with the law rank the two correctly? Does R2k do the right thing for a mix of both, for several sendings in a step, and for equal days?
- **The day a notice names** [R3f] is now measured by the utility's tariff in force on the day it went out. Look for a tariff row this misses or wrongly picks: a class or ground changed since, a rule entered late, one closed that day, several steps of one kind.
- **The day given to a sending before 10:00 UTC**: does it let a notice through that no US clock would allow?
- **One notice, one cut-off** [R2m], asked at the decision and at the visit (`disconnect_notice_used`, `enforce_visit_notice_unused`): trigger order against -26's and -34's visit guards, the lock it relies on, a meter swapped, removed or unnamed, several visits in one statement, a visit loaded or recorded late.
- **Consolidated bills** (`disconnect_services`, R2l): children void, paid, draft, at other premises, several at one premises.
- **`collections_decision_notices.service_type`**: every reader of the table, and the fences on it.
- **The tests:** does each new check fail without its fix, for the reason its label gives?

## Known and not yet answered in r3

Kyle's rulings of 2026-12-02 reached this repo after r3 was built (board, `HANDOFF.md`, scenarios to money, 2026-12-30; the files are GBM `application/kyle-decisions-2026-12-02-*.md`). The board note names three points for -37, to be weighed before the mirror:
- a pledge protects to the later of the billing period's end and the agency's pay-by date moved to a business day, and an operator may accept a short pledge: r3's pledge terms cannot say either;
- a candidate for held money is protected from the day the money arrives;
- an agency's bounced payment calls for a fresh notice of five working days.

Do not report these as new findings. Do say what else in -37 they touch, and what shape the pledge term should take if you see one.

## Results so far (reproduce them)

- **`battery-37.sql`**: """+n256+""" checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes, DR9 new. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** """+mut+"""
- **`tests/ci.sh`** with -32 and -37 pending: """+ci+"""

## What to answer

1. **Is every r2 finding answered?** Name any that is half-done or wrong.
2. **Did r3 break or loosen anything** r2 had right, or refuse an honest act?
3. **Is there a path around any new rule?** Try each role, isolation level and statement shape.
4. **Concurrency** of the new visit guard.
5. **The tests.** Is any check weaker than its label?
6. **What would be costly to change after the mirror** (formats, keys, columns), if anything here is wrong?

"""+probe
p=R/'review-brief-37-r3.md'; p.write_text(brief); (R/'review-brief-37-r3.md5').write_text(md(p)+'\n')
c=(R/'codex-prompt-r2.md').read_text().replace('review round 2','review round 3').replace('-r2','-r3').replace('frozen r2','frozen r3').replace('the r1 reviews are open to you','the r1 and r2 reviews are open to you')
c=c.replace('. The author will run them.','. The author will run them. Check your psql quoting: a probe file that stops halfway proves nothing.')
(R/'codex-prompt-r3.md').write_text(c); (R/'codex-r3-probes').mkdir(exist_ok=True)
print(len(t1),len(t2),diffs)
