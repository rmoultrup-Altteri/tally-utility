#!/usr/bin/env bash
# Freeze -32 round 2: copies, the diffs from round 1, and the hashes written into the brief.
set -euo pipefail
cd "$(dirname "$0")/../.."; T=tests/v5.4.2-32; R=$T/review; mkdir -p $R/codex-r2-probes
[ -e $R/patch-32-frozen-r2.sql ] && { echo "already frozen"; exit 1; }
cp sql/v5.4.2-32-texas-places.sql $R/patch-32-frozen-r2.sql
cp $T/battery-32.sql $R/battery-32-frozen-r2.sql
cp $T/mutations-32.py $R/mutations-32-frozen-r2.py
cp $T/load-rules-32.sh $R/load-rules-32-frozen-r2.sh
cp $T/expected.py $R/expected-32-frozen-r2.py
diff -u $R/patch-32-frozen-r1.sql $R/patch-32-frozen-r2.sql > $R/patch-32-r1-to-r2.diff || true
diff -u $R/battery-32-frozen-r1.sql $R/battery-32-frozen-r2.sql > $R/battery-32-r1-to-r2.diff || true
python3 - <<'P'
import hashlib
R='tests/v5.4.2-32/review/'; D='application/texas-places-build-2026-12-29/'; b=open(D+'review-brief-32-r2.draft.md').read()
t='\n'.join(f"| `{R}{f}` | `{hashlib.md5(open(R+f,'rb').read()).hexdigest()}` |" for f in ('patch-32-frozen-r2.sql','battery-32-frozen-r2.sql','mutations-32-frozen-r2.py','load-rules-32-frozen-r2.sh','expected-32-frozen-r2.py','patch-32-r1-to-r2.diff','battery-32-r1-to-r2.diff'))
assert '@HASHES@' in b and '@CI@' not in b, 'fill in the results first'
b=b.replace('@HASHES@',t); open(R+'review-brief-32-r2.md','w').write(b)
open(R+'review-brief-32-r2.md5','w').write(hashlib.md5(b.encode()).hexdigest()+'\n')
s=open(R+'codex-prompt-r1.md').read(); s=s[:s.index('Your first task is the independent check')]
s=s.replace('codex-r1','codex-r2').replace('brief-32-r1','brief-32-r2').replace('review round 1','review round 2').replace('frozen r1','frozen r2').replace('`opus-r1.md` or `fable-r1.md`','`opus-r2.md` or `fable-r2.md` (the round-one reviews are open)')
s+="Your round-one derivation is `codex-r1-probes/figures.py`; reuse it (from a copy under `/tmp/codex-32/`, run with `python3 -I`) to check what changed in the rows: the 125 county codes, the 71 places still charged, the 111 areas whose list is known.\n"
open(R+'codex-prompt-r2.md','w').write(s)
P
rm application/texas-places-build-2026-12-29/review-brief-32-r2.draft.md
cat $R/review-brief-32-r2.md5
