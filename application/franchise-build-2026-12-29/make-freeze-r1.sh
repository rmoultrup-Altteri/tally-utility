#!/usr/bin/env bash
# Freeze -31 round 1: copies, the older-test diff, and the hashes written into the brief.
#   make-freeze-r1.sh <commit before -31's patch>
set -euo pipefail
cd "$(dirname "$0")/../.."; R=tests/v5.4.2-31/review; mkdir -p $R/codex-r1-probes
[ -e $R/patch-31-frozen-r1.sql ] && { echo "already frozen"; exit 1; }
cp sql/v5.4.2-31-franchise-fees.sql $R/patch-31-frozen-r1.sql
cp tests/v5.4.2-31/battery-31.sql $R/battery-31-frozen-r1.sql
cp tests/v5.4.2-31/mutations-31.py $R/mutations-31-frozen-r1.py
cp tests/v5.4.2-31/preconditions-31.sh $R/preconditions-31-frozen-r1.sh
cp tests/v5.4.2-31/races/franchise-31.sh $R/franchise-31-frozen-r1.sh
git diff "$1" -- tests/ci.sh tests/v5.4.2-30/battery-30.sql > $R/older-tests-31-frozen-r1.diff
python3 - <<'P'
import hashlib
R='tests/v5.4.2-31/review/'; b=open('application/franchise-build-2026-12-29/review-brief-31-r1.draft.md').read()
t='\n'.join(f"| `{R}{f}` | `{hashlib.md5(open(R+f,'rb').read()).hexdigest()}` |" for f in ('patch-31-frozen-r1.sql','battery-31-frozen-r1.sql','mutations-31-frozen-r1.py','preconditions-31-frozen-r1.sh','franchise-31-frozen-r1.sh','older-tests-31-frozen-r1.diff'))
assert '@HASHES@' in b and '@RESULTS@' not in b, 'fill in the results first'
b=b.replace('@HASHES@',t); open(R+'review-brief-31-r1.md','w').write(b)
open(R+'review-brief-31-r1.md5','w').write(hashlib.md5(b.encode()).hexdigest()+'\n')
P
git rm -q --cached --ignore-unmatch application/franchise-build-2026-12-29/review-brief-31-r1.draft.md; rm application/franchise-build-2026-12-29/review-brief-31-r1.draft.md
cat $R/review-brief-31-r1.md5
