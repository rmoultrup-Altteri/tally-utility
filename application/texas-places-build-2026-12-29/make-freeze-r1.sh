#!/usr/bin/env bash
# Freeze -32 round 1: copies, the older-test diff, and the hashes written into the brief.
#   make-freeze-r1.sh <commit before -32's patch>
set -euo pipefail
cd "$(dirname "$0")/../.."; T=tests/v5.4.2-32; R=$T/review; D=application/texas-places-build-2026-12-29; mkdir -p $R/codex-r1-probes
[ -e $R/patch-32-frozen-r1.sql ] && { echo "already frozen"; exit 1; }
cp sql/v5.4.2-32-texas-places.sql $R/patch-32-frozen-r1.sql
cp $T/battery-32.sql $R/battery-32-frozen-r1.sql
cp $T/mutations-32.py $R/mutations-32-frozen-r1.py
cp $T/load-rules-32.sh $R/load-rules-32-frozen-r1.sh
cp $T/expected.py $R/expected-32-frozen-r1.py
git diff "$1" -- tests/ci.sh tests/v5.4.2-30/battery-30.sql > $R/older-tests-32-frozen-r1.diff
python3 - <<'P'
import hashlib
R='tests/v5.4.2-32/review/'; D='application/texas-places-build-2026-12-29/'; b=open(D+'review-brief-32-r1.draft.md').read()
t='\n'.join(f"| `{R}{f}` | `{hashlib.md5(open(R+f,'rb').read()).hexdigest()}` |" for f in ('patch-32-frozen-r1.sql','battery-32-frozen-r1.sql','mutations-32-frozen-r1.py','load-rules-32-frozen-r1.sh','expected-32-frozen-r1.py','older-tests-32-frozen-r1.diff'))
assert '@HASHES@' in b and '@RESULTS@' not in b, 'fill in the results first'
b=b.replace('@HASHES@',t); open(R+'review-brief-32-r1.md','w').write(b)
open(R+'review-brief-32-r1.md5','w').write(hashlib.md5(b.encode()).hexdigest()+'\n')
P
rm $D/review-brief-32-r1.draft.md
sed -e 's/v5\.4\.2-31/v5.4.2-32/g; s/brief-31/brief-32/g; s#franchise-build-2026-12-29#texas-places-build-2026-12-29#g' tests/v5.4.2-31/review/codex-prompt-r1.md > $R/codex-prompt-r1.md
cat >> $R/codex-prompt-r1.md <<'P'

Your first task is the independent check of the published figures (the brief's first drafting call). Write your own script under `/tmp/codex-32/` and run it with `python3 -I`; write it before reading `tests/v5.4.2-32/expected.py` or `build-patch-32.py`. Save a copy beside your probes as `codex-r1-probes/figures.py`.
P
cat $R/review-brief-32-r1.md5
