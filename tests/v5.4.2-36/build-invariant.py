#!/usr/bin/env python3
"""v5.4.2-36 — carry assert_lateness_guard_invariants() forward from tu.sql.

-36 replaces due_date_delay_bill_day(), whose fingerprint -35's invariant pins.
This writes the function between the patch's @@CARRIED@@ markers: tu.sql's own
text with that one fingerprint changed, and nothing else (lesson
carried-invariant-shares-list-names). --check compares without writing.
"""
import hashlib, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
PATCH = ROOT / "sql/v5.4.2-36-void-under-any-plan.sql"
tu = (ROOT / "sql/tu.sql").read_text()
tu = tu.split("-- MIRROR: PATCH v5.4.2-36")[0]
p = PATCH.read_text()
m = re.findall(r"CREATE OR REPLACE FUNCTION public\.assert_lateness_guard_invariants\(\).*?\n\$fn\$;\n", tu, re.S)
assert len(m) == 1, len(m)
body = re.search(r"CREATE OR REPLACE FUNCTION public\.due_date_delay_bill_day\(.*?AS \$fn\$(.*?)\$fn\$;", p, re.S).group(1)
new_hash = hashlib.md5(body.encode()).hexdigest()
line = re.compile(r"('due_date_delay_bill_day\(uuid,uuid\) \|[^\n]*\| )([0-9a-f]{32})(',\n)")
assert len(line.findall(m[0])) == 1
out = line.sub(lambda x: x[1] + new_hash + x[3], m[0])
a, b = "-- @@CARRIED assert_lateness_guard_invariants@@\n", "-- @@END CARRIED@@\n"
i, j = p.index(a) + len(a), p.index(b)
if "--check" in sys.argv:
    sys.exit(0 if p[i:j] == out else "the carried invariant is stale: run build-invariant.py")
PATCH.write_text(p[:i] + out + p[j:])
print("carried;", new_hash)
