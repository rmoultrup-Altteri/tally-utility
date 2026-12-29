#!/usr/bin/env bash
# Freeze -31 round 3: copies, the older-test diff, and the hashes written into the brief.
#   make-freeze-r3.sh <commit before -31's patch>
set -euo pipefail
cd "$(dirname "$0")/../.."; R=tests/v5.4.2-31/review; mkdir -p $R/codex-r3-probes
[ -e $R/patch-31-frozen-r3.sql ] && { echo "already frozen"; exit 1; }
cp sql/v5.4.2-31-franchise-fees.sql $R/patch-31-frozen-r3.sql
cp tests/v5.4.2-31/battery-31.sql $R/battery-31-frozen-r3.sql
cp tests/v5.4.2-31/mutations-31.py $R/mutations-31-frozen-r3.py
cp tests/v5.4.2-31/preconditions-31.sh $R/preconditions-31-frozen-r3.sh
cp tests/v5.4.2-31/races/franchise-31.sh $R/franchise-31-frozen-r3.sh
cp application/franchise-build-2026-12-29/codex-prompt-r3.draft.md $R/codex-prompt-r3.md
for f in patch-31:sql battery-31:sql mutations-31:py preconditions-31:sh franchise-31:sh; do
  diff -u --label r2 --label r3 $R/${f%:*}-frozen-r2.${f#*:} $R/${f%:*}-frozen-r3.${f#*:} || true
done > $R/r2-to-r3.diff
git diff "$1" -- tests/ci.sh tests/v5.4.2-30/battery-30.sql > $R/older-tests-31-frozen-r3.diff
python3 - <<'P'
import hashlib
R='tests/v5.4.2-31/review/'; b=open('application/franchise-build-2026-12-29/review-brief-31-r3.draft.md').read()
t='\n'.join(f"| `{R}{f}` | `{hashlib.md5(open(R+f,'rb').read()).hexdigest()}` |" for f in ('patch-31-frozen-r3.sql','battery-31-frozen-r3.sql','mutations-31-frozen-r3.py','preconditions-31-frozen-r3.sh','franchise-31-frozen-r3.sh','older-tests-31-frozen-r3.diff','r2-to-r3.diff'))
assert '@HASHES@' in b and '@RESULTS@' not in b, 'fill in the results first'
b=b.replace('@HASHES@',t); open(R+'review-brief-31-r3.md','w').write(b)
open(R+'review-brief-31-r3.md5','w').write(hashlib.md5(b.encode()).hexdigest()+'\n')
P
git rm -q --cached --ignore-unmatch application/franchise-build-2026-12-29/review-brief-31-r3.draft.md; rm application/franchise-build-2026-12-29/review-brief-31-r3.draft.md
rm application/franchise-build-2026-12-29/codex-prompt-r3.draft.md
cat $R/review-brief-31-r3.md5
