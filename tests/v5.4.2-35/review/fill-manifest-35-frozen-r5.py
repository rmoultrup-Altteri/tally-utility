#!/usr/bin/env python3
"""v5.4.2-35 — fill the invariant lists from the catalogue.

-35 owns assert_lateness_guard_invariants() and carries forward -26's
assert_collections_guard_invariants() and -33's assert_enrollment_guard_invariants()
(-35 adds triggers and columns on tables they pin). This script:

  1. applies -35, with its own lists emptied and every invariant call of the
     closing block removed, to a fresh clone of BASE (default tally: -35 not
     applied) named fill35;
  2. fills -35's own lists from that clone's catalogue;
  3. runs -26's and -33's own fill scripts against clones of fill35 (their
     patches are already applied there, so their apply step is a no-op and
     their lists are read from the catalogue as -35 leaves it), on temporary
     copies of their patches, and splices each refilled function into -35
     between its @@CARRIED name@@ and @@END CARRIED@@ markers.

Only the lists of a carried function may differ from its source (lesson
carried-invariant-shares-list-names); the script checks that.

    python3 tests/v5.4.2-35/fill-manifest.py [BASE]
"""
from __future__ import annotations

import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATCH = ROOT / "sql/v5.4.2-35-lateness.sql"
BASE = sys.argv[1] if len(sys.argv) > 1 else "tally"
DB = "fill35"
SELF = "assert_lateness_guard_invariants"
LISTS = ["TRIGGERS", "CONSTRAINTS", "TABLES", "FUNCS", "POLICIES", "COLUMNS", "INDEXES"]
NEW_TABLES = ["collections_customer_classes", "utility_calendar_weeks", "utility_calendar_days", "due_date_delay_requests",
              "due_date_delay_events", "collections_decision_rules"]
# The rule tables' own triggers are pinned by -17's and -21's invariants; their grants here.
RULE_TABLES = ["payment_due_rules", "payment_due_tariffs", "late_fee_rules", "late_fee_tariffs", "payment_plan_rules", "payment_plan_tariffs"]
# -35's triggers on older tables (pinned by name; those tables' other triggers are other patches').
OLD_TRIGGERS = ["z_enforce_late_fee_rules_cited", "b_enforce_payment_plan_rules", "d_require_payment_plan_rules"]
OLD_CONSTRAINTS = ["payment_due_rules_customer_class_fkey", "late_fee_rules_customer_class_fkey", "payment_plan_rules_customer_class_fkey",
                   "late_fee_tariffs_id_tenant_key", "payment_plan_tariffs_id_tenant_key", "payment_plan_terms_plan_rule_fkey",
                   "payment_plan_terms_plan_tariff_fkey", "payment_plan_terms_rules_check"]
OLD_COLS = ["payment_plan_terms.state_code", "payment_plan_terms.service_type", "payment_plan_terms.system_kind",
            "payment_plan_terms.customer_class", "payment_plan_terms.plan_rule_id", "payment_plan_terms.plan_tariff_id", "payment_plan_terms.rules_cited_on"]
# Earlier functions -35's guards rest on.
HELPER_FUNCS = ["enforce_append_only", "enforce_no_hard_delete", "stamp_log_created_at", "invoice_lineage_root", "rule_row_cite",
                "rule_law_row_as_of", "tenant_load_window_open", "is_invoice_issued", "assert_rule_read_committed", "enforce_payment_plan_row", "enforce_collections_decision"]
CARRIED = [("assert_collections_guard_invariants", "tests/v5.4.2-26/fill-manifest.py", "sql/v5.4.2-26-collections-decisions.sql"),
           ("assert_enrollment_guard_invariants", "tests/v5.4.2-33/fill-manifest.py", "sql/v5.4.2-33-program-enrollments.sql")]
ALL_CALLS = ["assert_lateness_guard_invariants", "assert_communication_guard_invariants", "assert_enrollment_guard_invariants", "assert_collections_guard_invariants"]


def psql(db: str, sql: str, *, stdin: str | None = None, opts: str | None = None) -> str:
    cmd = ["docker", "exec", "-i"]
    if opts:
        cmd += ["-e", f"PGOPTIONS={opts}"]
    cmd += ["tally-pg", "psql", "-U", "tally", "-d", db, "-v", "ON_ERROR_STOP=1", "-qAt"]
    if sql:
        cmd += ["-c", sql]
    r = subprocess.run(cmd, input=stdin, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"psql failed on {db}: {r.stderr.strip()}")
    return r.stdout


def own_function_span(text: str) -> tuple[int, int]:
    i = text.index(f"CREATE OR REPLACE FUNCTION public.{SELF}()")
    j = text.index("$fn$;", i)
    return i, j


def emptied(text: str) -> str:
    i, j = own_function_span(text)
    body = text[i:j]
    for name in LISTS:
        body, n = re.subn(r"ARRAY\[\n\s*-- @@%s@@\n.*?\s*\]::text\[\];" % name, "'{}'::text[];", body, flags=re.S)
        assert n == 1, f"list {name} not found once in {SELF}"
    text = text[:i] + body + text[j:]
    for f in ALL_CALLS:
        call = f"    PERFORM public.{f}();\n"
        assert text.count(call) == 1, f"call {f} not found once"
        text = text.replace(call, "")
    return text


def lit(s: str) -> str:
    return "'" + s.replace("'", "''") + "'"


def strip_lists(fn: str) -> str:
    return re.sub(r"(ARRAY\[\n\s*-- @@\w+@@\n).*?\s*\](::text\[\])?;", r"\1]\2;", fn, flags=re.S)


def carried_block(text: str, name: str) -> str:
    i = text.index(f"CREATE OR REPLACE FUNCTION public.{name}()")
    end = f"REVOKE ALL ON FUNCTION public.{name}() FROM PUBLIC;\n"
    j = text.index(end, i) + len(end)
    return text[i:j]


def main() -> None:
    text = PATCH.read_text()
    psql("postgres", f"DROP DATABASE IF EXISTS {DB}")
    psql("postgres", f"CREATE DATABASE {DB} TEMPLATE {BASE}")
    psql(DB, f"REVOKE TEMP ON DATABASE {DB} FROM PUBLIC, tally_app, tally_core")
    psql(DB, "", stdin=emptied(text), opts="-c search_path= -c check_function_bodies=on")

    arr = lambda xs: "ARRAY[" + ",".join(lit(x) for x in xs) + "]"
    funcs = re.findall(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", text)
    funcs = sorted(set(f for f in funcs if f != SELF and f not in dict((c[0], 1) for c in CARRIED)) | set(HELPER_FUNCS))
    q = {
        "TRIGGERS": f"""SELECT pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid
                         WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace
                           AND (c.relname = ANY ({arr(NEW_TABLES)}) OR t.tgname = ANY ({arr(OLD_TRIGGERS)}))
                         ORDER BY 1""",
        "CONSTRAINTS": f"""SELECT k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_get_constraintdef(k.oid)
                            FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid
                           WHERE c.relnamespace = 'public'::regnamespace
                             AND (c.relname = ANY ({arr(NEW_TABLES)}) OR k.conname = ANY ({arr(OLD_CONSTRAINTS)}))
                           ORDER BY 1""",
        "TABLES": f"""SELECT c.relname || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text
                       FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace AND c.relname = ANY ({arr(NEW_TABLES + RULE_TABLES)})
                      ORDER BY 1""",
        "FUNCS": f"""SELECT p.oid::regprocedure::text || ' | ' || p.prosecdef::text || ' | ' || p.provolatile::text || ' | ' || p.proisstrict::text
                            || ' | ' || coalesce(array_to_string(p.proconfig, ';'), '-')
                            || ' | ' || coalesce(p.proacl::text, '-') || ' | ' || md5(p.prosrc)
                       FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND p.proname = ANY ({arr(funcs)})
                      ORDER BY 1""",
        "POLICIES": f"""SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                               || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                          FROM pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY ({arr(NEW_TABLES)}) ORDER BY 1""",
        "COLUMNS": f"""SELECT c.relname || '.' || a.attname || ' | ' || format_type(a.atttypid, a.atttypmod) || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                         FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid
                        WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
                          AND (c.relname = ANY ({arr(NEW_TABLES)}) OR c.relname = ANY ({arr(RULE_TABLES)}) OR c.relname || '.' || a.attname = ANY ({arr(OLD_COLS)}))
                        ORDER BY 1""",
        "INDEXES": f"""SELECT indexdef FROM pg_indexes WHERE schemaname = 'public'
                       AND (tablename = ANY ({arr(NEW_TABLES)}) OR indexname IN ('payment_plan_terms_plan_rule_idx', 'payment_plan_terms_plan_tariff_idx'))
                     ORDER BY 1""",
    }
    i, j = own_function_span(text)
    body = text[i:j]
    for name in LISTS:
        rows = [r for r in psql(DB, q[name]).split("\n") if r]
        if name == "FUNCS":
            missing = set(funcs) - {r.split("(")[0] for r in rows}
            assert not missing, f"functions not found: {missing}"
        lines = ",\n".join("        " + lit(r) for r in rows)
        body, n = re.subn(r"(ARRAY\[\n\s*-- @@%s@@\n).*?\s*\]::text\[\];" % name,
                          lambda m: m.group(1) + lines + "\n    ]::text[];", body, flags=re.S)
        assert n == 1, name
        print(f"{SELF} {name}: {len(rows)}")
    text = text[:i] + body + text[j:]

    # The carried invariants, refilled by their own scripts against fill35.
    for name, script, src in CARRIED:
        source = (ROOT / src).read_text()
        with tempfile.TemporaryDirectory() as td:
            tmp_patch = Path(td) / Path(src).name
            tmp_patch.write_text(source)
            code = (ROOT / script).read_text()
            code = code.replace("ROOT = Path(__file__).resolve().parents[2]", f"ROOT = Path({str(ROOT)!r})")
            code = re.sub(r'PATCH = ROOT / "[^"]+"', f"PATCH = Path({str(tmp_patch)!r})", code, count=1)
            tmp_script = Path(td) / "fill.py"
            tmp_script.write_text(code)
            r = subprocess.run([sys.executable, str(tmp_script), DB], capture_output=True, text=True)
            if r.returncode != 0:
                sys.exit(f"{script} failed: {r.stdout}{r.stderr}")
            print(f"{name} ({script}):\n  " + r.stdout.strip().replace("\n", "\n  "))
            filled = carried_block(tmp_patch.read_text(), name)
        assert strip_lists(filled) == strip_lists(carried_block(source, name)), f"{name}: the carried body differs from its source outside its lists"
        start = f"-- @@CARRIED {name}@@\n"
        a = text.index(start) + len(start)
        b = text.index("-- @@END CARRIED@@", a)
        text = text[:a] + filled + text[b:]

    PATCH.write_text(text)
    psql("postgres", f"DROP DATABASE {DB}")


if __name__ == "__main__":
    main()
