#!/usr/bin/env bash
# Freeze -32 round 3: copies, the diffs from round 2, and the hashes written into the brief.
set -euo pipefail
cd "$(dirname "$0")/../.."; T=tests/v5.4.2-32; R=$T/review; mkdir -p $R/codex-r3-probes
[ -e $R/patch-32-frozen-r3.sql ] && { echo "already frozen"; exit 1; }
cp sql/v5.4.2-32-texas-places.sql $R/patch-32-frozen-r3.sql
cp $T/battery-32.sql $R/battery-32-frozen-r3.sql
cp $T/mutations-32.py $R/mutations-32-frozen-r3.py
cp $T/load-rules-32.sh $R/load-rules-32-frozen-r3.sh
cp $T/expected.py $R/expected-32-frozen-r3.py
diff -u $R/patch-32-frozen-r2.sql $R/patch-32-frozen-r3.sql > $R/patch-32-r2-to-r3.diff || true
diff -u $R/battery-32-frozen-r2.sql $R/battery-32-frozen-r3.sql > $R/battery-32-r2-to-r3.diff || true
python3 - <<'P'
import hashlib
R='tests/v5.4.2-32/review/'; D='application/texas-places-build-2026-12-29/'; b=open(D+'review-brief-32-r3.draft.md').read()
t='\n'.join(f"| `{R}{f}` | `{hashlib.md5(open(R+f,'rb').read()).hexdigest()}` |" for f in ('patch-32-frozen-r3.sql','battery-32-frozen-r3.sql','mutations-32-frozen-r3.py','load-rules-32-frozen-r3.sh','expected-32-frozen-r3.py','patch-32-r2-to-r3.diff','battery-32-r2-to-r3.diff'))
assert '@HASHES@' in b and '@CI@' not in b and '@MUT@' not in b, 'fill in the results first'
b=b.replace('@HASHES@',t); open(R+'review-brief-32-r3.md','w').write(b)
open(R+'review-brief-32-r3.md5','w').write(hashlib.md5(b.encode()).hexdigest()+'\n')
s=open(R+'codex-prompt-r2.md').read(); s=s[:s.index('Your round-one derivation')]
s=s.replace('codex-r2','codex-r3').replace('brief-32-r2','brief-32-r3').replace('review round 2','review round 3').replace('frozen r2','frozen r3').replace('`opus-r2.md` or `fable-r2.md` (the round-one reviews are open)','`opus-r3.md` or `fable-r3.md` (the reviews of rounds one and two are open)')
s+="The published rows did not change, except that each area's word that its list is known now ends on 2027-01-01. Your probe 02 stopped at its last part because its helper was not granted to tally_app and tally_core: grant every pg_temp helper to both before SET ROLE.\n"
open(R+'codex-prompt-r3.md','w').write(s)
P
rm application/texas-places-build-2026-12-29/review-brief-32-r3.draft.md
cat $R/review-brief-32-r3.md5
