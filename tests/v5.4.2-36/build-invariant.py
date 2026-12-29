#!/usr/bin/env python3
"""v5.4.2-36 — carry assert_lateness_guard_invariants() forward from tu.sql.

-36 replaces three functions whose fingerprints -35's invariant pins, and adds one.
This writes the function between the patch's @@CARRIED@@ markers: tu.sql's own
text with those three fingerprints changed and one line added, and nothing else
(lesson carried-invariant-shares-list-names). --check compares without writing.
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


def md5(fn: str) -> str:
    b = re.findall(r"CREATE OR REPLACE FUNCTION public\." + fn + r"\(.*?AS \$fn\$(.*?)\$fn\$;", p, re.S)
    assert len(b) == 1, (fn, len(b))
    return hashlib.md5(b[0].encode()).hexdigest()


out = m[0]
for fn, sig in (("due_date_delay_bill_day", "uuid,uuid"), ("enforce_collections_decision_rule", ""), ("enforce_late_fee_rules_cited", "")):
    line = re.compile(r"('" + fn + r"\(" + sig + r"\) \|[^\n]*\| )([0-9a-f]{32})(',\n)")
    assert len(line.findall(out)) == 1, fn
    out = line.sub(lambda x: x[1] + md5(fn) + x[3], out)
at = "        'invoice_lineage_root(uuid) |"
assert out.count(at) == 1
out = out.replace(at, "        'invoice_lineage_first_issued(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | "
                  + md5("invoice_lineage_first_issued") + "',\n" + at)
a, b = "-- @@CARRIED assert_lateness_guard_invariants@@\n", "-- @@END CARRIED@@\n"
i, j = p.index(a) + len(a), p.index(b)
if "--check" in sys.argv:
    sys.exit(0 if p[i:j] == out else "the carried invariant is stale: run build-invariant.py")
PATCH.write_text(p[:i] + out + p[j:])
print("carried")
