#!/usr/bin/env python3
"""v5.4.2-37 — fill the invariant lists from the catalogue.

-37 owns assert_disconnect_guard_invariants() and carries forward -26's, -33's,
-34's and -35's (it adds triggers, a rule family and a column to tables they
pin). As tests/v5.4.2-35/fill-manifest.py: the patch is applied, with its own
lists emptied and the closing calls removed, to a fresh clone (fill37) of BASE;
its lists are read from there; each older invariant is refilled by its own
patch's script on a temporary copy, and spliced in between its markers. The
text outside the lists must be tu.sql's latest (lesson
carried-invariant-shares-list-names); every changed line is printed. -24's
invariant holds unchanged, so it is not carried.

    python3 tests/v5.4.2-37/fill-manifest.py [BASE]
"""
from __future__ import annotations

import difflib
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATCH = ROOT / "sql/v5.4.2-37-cutoffs.sql"
BASE = sys.argv[1] if len(sys.argv) > 1 else "tally"
DB = "fill37"
SELF = "assert_disconnect_guard_invariants"
LISTS = ["TRIGGERS", "CONSTRAINTS", "TABLES", "FUNCS", "POLICIES", "COLUMNS", "INDEXES"]
NEW_TABLES = ["disconnect_grounds", "notice_contents", "disconnect_notice_facts", "collections_decision_notices", "weather_station_readings",
              "weather_forecasts", "heat_advisories", "collections_decision_weather", "medical_hold_terms", "agency_pledge_acceptances", "notice_language_exemptions"]
# The rule tables' own triggers are pinned by -17's and -21's invariants; their grants here.
RULE_TABLES = ["disconnect_rules", "disconnect_tariffs"]
# -37's triggers on older tables (pinned by name; those tables' other triggers are other patches').
OLD_TRIGGERS = ["b_enforce_notice_contents", "zz_require_disconnect_notice_fact", "z_enforce_disconnect_rules_cited", "b_enforce_medical_hold_type",
                "e_require_medical_hold_terms", "enforce_agency_pledge_received", "c_enforce_visit_notice_unused"]
OLD_CONSTRAINTS = ["disconnect_rules_customer_class_fkey", "disconnect_rules_ground_fkey", "disconnect_tariffs_ground_fkey",
                   "disconnect_tariffs_id_tenant_key"]
OLD_COLS = ["notice_template_versions.contents", "agency_pledges.received_on"]
# Earlier functions -37's guards rest on.
HELPER_FUNCS = ["enforce_append_only", "enforce_no_hard_delete", "stamp_log_created_at", "stamp_lateness_recorder", "lateness_tenant_check", "rule_row_cite",
                "rule_law_row_as_of", "is_invoice_issued", "assert_rule_read_committed", "enforce_collections_decision", "enforce_communication"]
CARRIED = [("assert_lateness_guard_invariants", "tests/v5.4.2-35/fill-manifest.py", "sql/v5.4.2-35-lateness.sql"),
           ("assert_communication_guard_invariants", "tests/v5.4.2-34/fill-manifest.py", "sql/v5.4.2-34-communications.sql"),
           ("assert_enrollment_guard_invariants", "tests/v5.4.2-33/fill-manifest.py", "sql/v5.4.2-33-program-enrollments.sql"),
           ("assert_collections_guard_invariants", "tests/v5.4.2-26/fill-manifest.py", "sql/v5.4.2-26-collections-decisions.sql")]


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
    text, n = re.subn(r"DO \$\$ BEGIN\n(    PERFORM public\.assert_\w+\(\);\n)+END \$\$;\n", "", text)
    assert n == 1, "the closing block of invariant calls was not found once"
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
                       AND (tablename = ANY ({arr(NEW_TABLES)}) OR false)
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

    # The carried invariants, refilled by their own scripts against fill37.
    tu = (ROOT / "sql/tu.sql").read_text().split("-- MIRROR: PATCH v5.4.2-37")[0]
    for name, script, src in CARRIED:
        source = (ROOT / src).read_text()
        with tempfile.TemporaryDirectory() as td:
            tmp_patch = Path(td) / Path(src).name
            tmp_patch.write_text(source)
            code = (ROOT / script).read_text()
            code = code.replace("ROOT = Path(__file__).resolve().parents[2]", f"ROOT = Path({str(ROOT)!r})")
            code = code.replace("in CARRIED:", "in []:")    # each is refilled once, here
            if name == "assert_lateness_guard_invariants":    # -36 added one function to its list
                assert code.count('HELPER_FUNCS = [') == 1
                code = code.replace('HELPER_FUNCS = [', 'HELPER_FUNCS = ["invoice_lineage_first_issued", ')
            code = re.sub(r'PATCH = ROOT / "[^"]+"', f"PATCH = Path({str(tmp_patch)!r})", code, count=1)
            tmp_script = Path(td) / "fill.py"
            tmp_script.write_text(code)
            r = subprocess.run([sys.executable, str(tmp_script), DB], capture_output=True, text=True)
            if r.returncode != 0:
                sys.exit(f"{script} failed: {r.stdout}{r.stderr}")
            filled = carried_block(tmp_patch.read_text(), name)
        body_of = lambda t: t[:t.index("\n$fn$;\n") + 7]    # -36 reissued one without its comment and grants
        latest, filled_body = body_of(tu[tu.rindex(f"CREATE OR REPLACE FUNCTION public.{name}()"):]), body_of(filled)
        if strip_lists(filled_body) != strip_lists(latest):
            sys.exit(f"{name}: the carried body differs from tu.sql's outside its lists:\n" + "\n".join(difflib.unified_diff(strip_lists(latest).split("\n"), strip_lists(filled_body).split("\n"), lineterm="", n=0)))
        print(f"{name}: against tu.sql")
        old, new = ([x.strip().rstrip(",") for x in t.split("\n")] for t in (latest, filled_body))
        for x in sorted(set(old) - set(new)):
            print("  -", x[:230])
        for x in sorted(set(new) - set(old)):
            print("  +", x[:230])
        start = f"-- @@CARRIED {name}@@\n"
        a = text.index(start) + len(start)
        b = text.index("-- @@END CARRIED@@", a)
        text = text[:a] + filled + text[b:]

    PATCH.write_text(text)
    psql("postgres", f"DROP DATABASE {DB}")


if __name__ == "__main__":
    main()
