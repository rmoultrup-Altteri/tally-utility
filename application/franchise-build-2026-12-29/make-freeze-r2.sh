#!/usr/bin/env bash
# Freeze -31 round 2: copies, the older-test diff, and the hashes written into the brief.
#   make-freeze-r2.sh <commit before -31's patch>
set -euo pipefail
cd "$(dirname "$0")/../.."; R=tests/v5.4.2-31/review; mkdir -p $R/codex-r2-probes
[ -e $R/patch-31-frozen-r2.sql ] && { echo "already frozen"; exit 1; }
cp sql/v5.4.2-31-franchise-fees.sql $R/patch-31-frozen-r2.sql
cp tests/v5.4.2-31/battery-31.sql $R/battery-31-frozen-r2.sql
cp tests/v5.4.2-31/mutations-31.py $R/mutations-31-frozen-r2.py
cp tests/v5.4.2-31/preconditions-31.sh $R/preconditions-31-frozen-r2.sh
cp tests/v5.4.2-31/races/franchise-31.sh $R/franchise-31-frozen-r2.sh
cp application/franchise-build-2026-12-29/codex-prompt-r2.draft.md $R/codex-prompt-r2.md
for f in patch-31:sql battery-31:sql mutations-31:py preconditions-31:sh franchise-31:sh; do
  diff -u --label r1 --label r2 $R/${f%:*}-frozen-r1.${f#*:} $R/${f%:*}-frozen-r2.${f#*:} || true
done > $R/r1-to-r2.diff
git diff "$1" -- tests/ci.sh tests/v5.4.2-30/battery-30.sql > $R/older-tests-31-frozen-r2.diff
python3 - <<'P'
import hashlib
R='tests/v5.4.2-31/review/'; b=open('application/franchise-build-2026-12-29/review-brief-31-r2.draft.md').read()
t='\n'.join(f"| `{R}{f}` | `{hashlib.md5(open(R+f,'rb').read()).hexdigest()}` |" for f in ('patch-31-frozen-r2.sql','battery-31-frozen-r2.sql','mutations-31-frozen-r2.py','preconditions-31-frozen-r2.sh','franchise-31-frozen-r2.sh','older-tests-31-frozen-r2.diff','r1-to-r2.diff'))
assert '@HASHES@' in b and '@RESULTS@' not in b, 'fill in the results first'
b=b.replace('@HASHES@',t); open(R+'review-brief-31-r2.md','w').write(b)
open(R+'review-brief-31-r2.md5','w').write(hashlib.md5(b.encode()).hexdigest()+'\n')
P
git rm -q --cached --ignore-unmatch application/franchise-build-2026-12-29/review-brief-31-r2.draft.md; rm application/franchise-build-2026-12-29/review-brief-31-r2.draft.md
rm application/franchise-build-2026-12-29/codex-prompt-r2.draft.md
cat $R/review-brief-31-r2.md5
