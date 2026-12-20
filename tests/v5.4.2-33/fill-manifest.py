#!/usr/bin/env python3
"""v5.4.2-33 — fill assert_enrollment_guard_invariants()'s lists from the catalogue.

Applies the patch, with its lists emptied, to a fresh clone of BASE (default
tally: -33 not applied), reads back the catalogue's own text of every object
-33 pins, and writes it into the patch between each list's markers:

    ARRAY[ -- @@TRIGGERS@@ <entries> ]::text[];   (likewise CONSTRAINTS, TABLES, FUNCS, POLICIES)

Run after any change to a pinned object, then the battery, races and ci.sh.

    python3 tests/v5.4.2-33/fill-manifest.py [BASE]
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATCH = ROOT / "sql/v5.4.2-33-program-enrollments.sql"
BASE = sys.argv[1] if len(sys.argv) > 1 else "tally"
DB = "fill33"
LISTS = ["TRIGGERS", "CONSTRAINTS", "TABLES", "FUNCS", "POLICIES", "COLUMNS", "INDEXES"]

NEW_TABLES = ["customer_program_enrollment_events", "payment_plan_terms", "payment_plan_installments",
              # r4: M2 reads the closures table.
              "tenant_load_window_closures"]
PINNED_TABLES = ["customer_program_enrollments"] + NEW_TABLES
CONSTRAINTS_ON_OLD = ["customer_program_enrollments_status_check", "idx_cpe_one_active_per_type",
                      "customer_program_enrollments_installment_agreement_fkey",
                      # r2 (Codex S3): the older constraints the gates rely on.
                      "customer_program_enrollments_expiry_type_check", "customer_program_enrollments_supersedes_enrollment_id_fkey"]
# r2 (Fable S5): every gate reads program_types; its grants are pinned with the four tables'.
GRANT_TABLES = PINNED_TABLES + ["program_types"]
# The earlier functions the enrollment table's guards run (every trigger function on it).
HELPER_FUNCS = ["enforce_enrollment_attestation", "enforce_enrollment_not_pending_dispute", "enforce_enrollment_not_agency_pledge",
                "validate_enrollment_supersedes_chain", "enforce_enrollment_customer_immutable", "recompute_do_not_disconnect",
                "update_updated_at", "enforce_no_hard_delete",
                # r3: M2 reads the go-live history this function records.
                "record_tenant_configuration_change",
                # r4 (Fable N2): the closing trigger reads only recorder rows; the history's guards.
                "enforce_tenant_configuration_history_immutable", "guard_tenant_configuration_history_source",
                # r5 (Fable N4): -12's go-live rule on tenants, which the closing trigger follows.
                "enforce_tenant_cutover_date"]
GATE_COLS = ["tenant_id", "customer_id", "program_type", "status", "effective_start_date", "expiry_type"]
SELF = "assert_enrollment_guard_invariants"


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


def emptied(text: str) -> str:
    for name in LISTS:
        text, n = re.subn(r"ARRAY\[\n\s*-- @@%s@@\n.*?\s*\]::text\[\];" % name, "'{}'::text[];", text, flags=re.S)
        assert n == 1, f"list {name} not found once"
    call = f"    PERFORM public.{SELF}();\n"
    assert text.count(call) == 1, "invariant call not found once"
    return text.replace(call, "")


def lit(s: str) -> str:
    return "'" + s.replace("'", "''") + "'"


def main() -> None:
    text = PATCH.read_text()
    psql("postgres", f"DROP DATABASE IF EXISTS {DB}")
    psql("postgres", f"CREATE DATABASE {DB} TEMPLATE {BASE}")
    psql(DB, f"REVOKE TEMP ON DATABASE {DB} FROM PUBLIC, tally_app, tally_core")
    psql(DB, "", stdin=emptied(text), opts="-c search_path= -c check_function_bodies=on")
    arr = lambda xs: "ARRAY[" + ",".join(lit(x) for x in xs) + "]"
    funcs = re.findall(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", text)
    funcs = sorted(set(f for f in funcs if f != SELF) | set(HELPER_FUNCS))
    q = {
        "TRIGGERS": f"""SELECT pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid
                         WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace
                           AND (c.relname = ANY ({arr(PINNED_TABLES)})
                                OR (c.relname = 'tenants' AND t.tgname IN ('trg_record_tenant_configuration_change', 'b_close_tenant_load_window', 'a_enforce_tenant_cutover_date'))
                                OR c.relname = 'tenant_configuration_history')
                         ORDER BY 1""",
        "CONSTRAINTS": f"""SELECT k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_get_constraintdef(k.oid)
                            FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid
                           WHERE c.relnamespace = 'public'::regnamespace
                             AND (c.relname = ANY ({arr(NEW_TABLES)}) OR k.conname = ANY ({arr(CONSTRAINTS_ON_OLD)}))
                           ORDER BY 1""",
        "TABLES": f"""SELECT c.relname || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text
                       FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace AND c.relname = ANY ({arr(GRANT_TABLES)})
                      ORDER BY 1""",
        "FUNCS": f"""SELECT p.oid::regprocedure::text || ' | ' || p.prosecdef::text || ' | ' || p.provolatile::text || ' | ' || p.proisstrict::text
                            || ' | ' || coalesce(array_to_string(p.proconfig, ';'), '-')
                            || ' | ' || coalesce(p.proacl::text, '-') || ' | ' || md5(p.prosrc)
                       FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND p.proname = ANY ({arr(funcs)})
                      ORDER BY 1""",
        "POLICIES": f"""SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                               || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                          FROM pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY ({arr(PINNED_TABLES)}) ORDER BY 1""",
        # r2 (Codex S3): NOT NULL and column grants.
        "COLUMNS": f"""SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                         FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid
                        WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
                          AND (c.relname = ANY ({arr(NEW_TABLES)})
                               OR (c.relname = 'customer_program_enrollments' AND a.attname = ANY ({arr(GATE_COLS)}))
                               OR (c.relname IN ('customer_program_enrollments', 'program_types') AND a.attacl IS NOT NULL))
                        ORDER BY 1""",
        # r3 (Fable N2): the events' indexes.
        "INDEXES": """SELECT indexdef FROM pg_indexes WHERE schemaname = 'public' AND tablename = 'customer_program_enrollment_events' ORDER BY 1""",
    }
    for name in LISTS:
        rows = [r for r in psql(DB, q[name]).split("\n") if r]
        if name == "FUNCS":
            missing = set(funcs) - {r.split("(")[0] for r in rows}
            assert not missing, f"functions not found: {missing}"
        body = ",\n".join("        " + lit(r) for r in rows)
        text, n = re.subn(r"(ARRAY\[\n\s*-- @@%s@@\n).*?\s*\]::text\[\];" % name,
                          lambda m: m.group(1) + body + "\n    ]::text[];", text, flags=re.S)
        assert n == 1, name
        print(f"{name}: {len(rows)}")
    PATCH.write_text(text)
    psql("postgres", f"DROP DATABASE {DB}")


if __name__ == "__main__":
    main()
