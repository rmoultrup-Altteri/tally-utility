#!/usr/bin/env bash
# Freeze -32 round 4: copies, the diffs from round 3, and the hashes written into the brief.
set -euo pipefail
cd "$(dirname "$0")/../.."; T=tests/v5.4.2-32; R=$T/review; mkdir -p $R/codex-r4-probes
[ -e $R/patch-32-frozen-r4.sql ] && { echo "already frozen"; exit 1; }
cp sql/v5.4.2-32-texas-places.sql $R/patch-32-frozen-r4.sql
cp $T/battery-32.sql $R/battery-32-frozen-r4.sql
cp $T/mutations-32.py $R/mutations-32-frozen-r4.py
cp $T/load-rules-32.sh $R/load-rules-32-frozen-r4.sh
cp $T/expected.py $R/expected-32-frozen-r4.py
diff -u $R/patch-32-frozen-r3.sql $R/patch-32-frozen-r4.sql > $R/patch-32-r3-to-r4.diff || true
diff -u $R/battery-32-frozen-r3.sql $R/battery-32-frozen-r4.sql > $R/battery-32-r3-to-r4.diff || true
python3 - <<'P'
import hashlib
R='tests/v5.4.2-32/review/'; D='application/texas-places-build-2026-12-29/'; b=open(D+'review-brief-32-r4.draft.md').read()
t='\n'.join(f"| `{R}{f}` | `{hashlib.md5(open(R+f,'rb').read()).hexdigest()}` |" for f in ('patch-32-frozen-r4.sql','battery-32-frozen-r4.sql','mutations-32-frozen-r4.py','load-rules-32-frozen-r4.sh','expected-32-frozen-r4.py','patch-32-r3-to-r4.diff','battery-32-r3-to-r4.diff'))
assert '@HASHES@' in b and '@CI@' not in b and '@MUT@' not in b, 'fill in the results first'
b=b.replace('@HASHES@',t); open(R+'review-brief-32-r4.md','w').write(b)
open(R+'review-brief-32-r4.md5','w').write(hashlib.md5(b.encode()).hexdigest()+'\n')
s=open(R+'codex-prompt-r3.md').read(); s=s[:s.index('The published rows did not change')]
s=s.replace('codex-r3','codex-r4').replace('brief-32-r3','brief-32-r4').replace('review round 3','review round 4').replace('frozen r3','frozen r4').replace('`opus-r3.md` or `fable-r3.md` (the reviews of rounds one and two are open)','`opus-r4.md` or `fable-r4.md` (the reviews of rounds one to three are open)')
s+="The published rows did not change since round three; the word that a list is known changed its form (a date before which it holds). Your round-three probes ran as predicted (`codex-r3-probe-results.txt`), but for the calls without identity: a blank app.user_id raises 22P02. This is a confirming round: start from your B1.\n"
open(R+'codex-prompt-r4.md','w').write(s)
P
rm application/texas-places-build-2026-12-29/review-brief-32-r4.draft.md
cat $R/review-brief-32-r4.md5
