#!/usr/bin/env python3
"""v5.4.2-34 — prove the -34 checks CATCH drift, not merely pass.

Each mutation alters a copy of the patch, applies it (strict: search_path ''
and function-body checking on) to a fresh clone of a base without -34
(M34_BASE, default tally), with TEMP revoked, and runs the script that owns the
named check:

  battery check (V T L E B N P M R2 H)  battery-34.sql
  CM1-CM16                              races/communications-34.sh
  APPLY:<phrase>                        the patch itself must refuse, with that phrase

CAUGHT only when the FIRST failure printed is the named check's (the -21
rule). A mutation an EARLIER check catches is reported as missed: its named
check is wrong, or a guard is redundant — fix the name or remove the
duplicate, never loosen the rule. Carried from mutations-33.py (engine,
classifier, self-test); the mutations are -34's, in round 1's reviewers'
order of need (r2 plan item 17).

    python3 tests/v5.4.2-34/mutations-34.py [--anchors] [M01 M12 ...]
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[2]
PATCH = Path(os.environ.get("PATCH34") or ROOT / "sql/v5.4.2-34-communications.sql")
HERE = ROOT / "tests/v5.4.2-34"
BASE = os.environ.get("M34_BASE", "tally")
DB = "m34mut"
INVARIANTS = ["assert_communication_guard_invariants", "assert_enrollment_guard_invariants", "assert_collections_guard_invariants"]


def rep(old: str, new: str) -> Callable[[str], str]:
    def m(s: str) -> str:
        assert s.count(old) == 1, f"mutation anchor not unique/found ({s.count(old)}): {old[:90]!r}"
        return s.replace(old, new, 1)
    return m


def both(*ms: Callable[[str], str]) -> Callable[[str], str]:
    def m(s: str) -> str:
        for f in ms:
            s = f(s)
        return s
    return m


def tail(sql: str) -> Callable[[str], str]:
    """Append statements just before the patch's own invariant run."""
    return rep("DO $$ BEGIN\n    PERFORM public.assert_communication_guard_invariants();",
               sql + "\nDO $$ BEGIN\n    PERFORM public.assert_communication_guard_invariants();")


VER_APPROVER = """IF NOT (v_u.id IS NOT NULL AND v_u.is_active AND v_u.role = 'tenant_admin' AND v_u.tenant_id = OLD.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('notice template version %s: approval"""
MSG_APPROVER = """IF NOT (v_u.id IS NOT NULL AND v_u.is_active AND v_u.role = 'tenant_admin' AND v_u.tenant_id = OLD.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('bill message %s: going active"""
ELECTION_WINDOW = """    -- with no grant invented; customers_electronic_without_consent lists them.
    IF public.tenant_load_window_open(NEW.tenant_id) THEN"""

MUTATIONS = [
    # ---- B2, B3: the bill's fence (Fable's first need)
    ("M01", "the bill fence's depth test at >= 1 (fences nothing)", "B2a",
     rep("IF pg_catalog.pg_trigger_depth() >= 2 THEN\n        RETURN NEW;", "IF pg_catalog.pg_trigger_depth() >= 1 THEN\n        RETURN NEW;")),
    ("M02", "a bill inserted already sent", "B2g",
     rep("IF NEW.status = 'sent' OR NEW.sent_at IS NOT NULL THEN", "IF false THEN")),
    ("M03", "status 'sent' written directly", "B2a",
     rep("IF (NEW.status = 'sent' AND OLD.status IS DISTINCT FROM 'sent') OR NEW.sent_at IS DISTINCT FROM OLD.sent_at THEN", "IF NEW.sent_at IS DISTINCT FROM OLD.sent_at THEN")),
    ("M04", "sent_at written directly", "B2b",
     rep("IF (NEW.status = 'sent' AND OLD.status IS DISTINCT FROM 'sent') OR NEW.sent_at IS DISTINCT FROM OLD.sent_at THEN", "IF (NEW.status = 'sent' AND OLD.status IS DISTINCT FROM 'sent') THEN")),
    ("M05", "delivery_attempts written directly", "B3a",
     rep("IF NEW.delivery_attempts IS DISTINCT FROM OLD.delivery_attempts OR NEW.delivery_failed_reason", "IF NEW.delivery_failed_reason")),
    # ---- B1: a bill's sending
    ("M06", "a held bill sent", "B1b", rep("IF v_inv.status IN ('draft', 'held', 'void') THEN", "IF v_inv.status IN ('draft', 'void') THEN")),
    ("M07", "the pre-delivery gate skipped", "B1c", rep("            IF v_crit IS NOT NULL THEN", "            IF false THEN")),
    ("M08", "a sending carrying another image", "B1d",
     rep("IF v_inv.pdf_sha256 IS NULL OR NEW.content_sha256 IS DISTINCT FROM v_inv.pdf_sha256 THEN", "IF v_inv.pdf_sha256 IS NULL THEN")),
    ("M09", "a bill sent before its issue", "R2-11", rep("IF NEW.sent_at < coalesce(v_inv.first_issued_at, v_inv.created_at) THEN", "IF false THEN")),
    ("M10", "a bill's sending takes no lock on the bill", "CM2",
     rep("SELECT * INTO v_inv FROM public.invoices i WHERE i.id = NEW.invoice_id FOR NO KEY UPDATE;", "SELECT * INTO v_inv FROM public.invoices i WHERE i.id = NEW.invoice_id;")),
    # ---- the projection
    ("M11", "the projection reads before it locks the bill", "CM13b",
     rep("SELECT i.status INTO v_status FROM public.invoices i WHERE i.id = p_invoice FOR NO KEY UPDATE;", "SELECT i.status INTO v_status FROM public.invoices i WHERE i.id = p_invoice;")),
    ("M12", "the projection writes onto a void bill", "R2-2b",
     rep("IF v_status IS NULL OR v_status = 'void' THEN\n        RETURN;", "IF v_status IS NULL THEN\n        RETURN;")),
    ("M13", "a copy's failure projected onto the bill", "R2-6c",
     rep("AND c.copies_communication_id IS NULL AND e.outcome IN ('bounced', 'returned')", "AND e.outcome IN ('bounced', 'returned')")),
    ("M14", "a copy's delivery projected onto the bill", "R2-6c",
     rep("AND c.copies_communication_id IS NULL AND e.outcome = 'delivered';", "AND e.outcome = 'delivered';")),
    ("M15", "a copy counted as an attempt", "R2-6c",
     rep("WHERE c.invoice_id = p_invoice AND c.kind = 'bill' AND c.copies_communication_id IS NULL;", "WHERE c.invoice_id = p_invoice AND c.kind = 'bill';")),
    # ---- consent (P2, P3)
    ("M16", "the election reads consent as of its transaction's start", "CM11",
     rep("IF TG_OP = 'INSERT' OR NOT public.customer_consent_live_now(NEW.id, v_channel, 'bills') THEN",
         "IF TG_OP = 'INSERT' OR NOT public.customer_consent_live(NEW.id, v_channel, 'bills', pg_catalog.now()) THEN")),
    ("M17", "the forced move to mail reads consent as of its transaction's start", "CM5c2",
     rep("AND NOT public.customer_consent_live_now(k.id, NEW.channel, 'bills');", "AND NOT public.customer_consent_live(k.id, NEW.channel, 'bills', pg_catalog.now());")),
    ("M18", "an electronic election under any isolation", "CM11c",
     rep("""    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('customer %s: an electronic election""", """    IF false THEN
        RAISE EXCEPTION USING
            MESSAGE = format('customer %s: an electronic election""")),
    ("M19", "a second live grant of one channel and scope", "R2-1a", rep("IF NEW.action = 'grant' AND EXISTS", "IF false AND EXISTS")),
    ("M20", "a withdrawal that moves nothing to mail", "P3d",
     rep("UPDATE public.customers k SET billing_delivery_method = 'mail'", "UPDATE public.customers k SET billing_delivery_method = k.billing_delivery_method")),
    ("M21", "electronic elections unguarded after go-live", "P3a", rep(ELECTION_WINDOW, ELECTION_WINDOW.replace("IF public.tenant_load_window_open(NEW.tenant_id) THEN", "IF true THEN"))),
    ("M22", "no grandfathered election before go-live", "R2-1k", rep(ELECTION_WINDOW, ELECTION_WINDOW.replace("IF public.tenant_load_window_open(NEW.tenant_id) THEN", "IF false THEN"))),
    ("M23", "a withdrawal naming another customer's grant", "P2d", rep("OR v_g.customer_id IS DISTINCT FROM NEW.customer_id OR v_g.tenant_id", "OR v_g.tenant_id")),
    ("M24", "a consent takes no lock on the customer", "CM5",
     rep("""    PERFORM 1 FROM public.customers k WHERE k.id = NEW.customer_id FOR NO KEY UPDATE;
    -- r2 (Ryan 2026-12-22)""", """    -- r2 (Ryan 2026-12-22)""")),
    # ---- wording (T2)
    ("M25", "a version updated under any isolation", "CM12",
     rep("""    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s: changed only""", """    IF false THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s: changed only""")),
    ("M26", "retirement leaves the bracket open", "R2-9c",
     rep("IF OLD.status = 'approved' AND NEW.status = 'retired'\n       AND (NEW.effective_end IS NULL", "IF false\n       AND (NEW.effective_end IS NULL")),
    ("M27", "the no-overlap rule for approved versions only", "R2-9g",
     rep("WHERE (status = 'approved' OR (status = 'retired' AND (effective_end IS NULL OR effective_end >= effective_start)))", "WHERE (status = 'approved')")),
    ("M28", "a sending before its wording's approval", "R2-9b", rep("IF NOT NEW.is_load AND v_day < (v_ver.approved_at", "IF false AND v_day < (v_ver.approved_at")),
    ("M29", "a retired version never cited", "R2-9f", rep("v_ver.status NOT IN ('approved', 'retired')", "v_ver.status <> 'approved'")),
    ("M30", "a sending takes no share lock on its version", "CM8",
     rep("WHERE x.id = v_var.version_id FOR SHARE;", "WHERE x.id = v_var.version_id;")),
    ("M31", "an end date before a sending's day (T2e dropped)", "T2e",
     rep("IF NEW.effective_end IS DISTINCT FROM OLD.effective_end AND NEW.effective_end IS NOT NULL\n       AND EXISTS", "IF false\n       AND EXISTS")),
    ("M32", "an operator approves wording", "T2b", rep(VER_APPROVER, VER_APPROVER.replace(" AND v_u.role = 'tenant_admin'", ""))),
    ("M33", "another utility's supervisor approves wording", "T2d3", rep(VER_APPROVER, VER_APPROVER.replace(" AND v_u.tenant_id = OLD.tenant_id", ""))),
    ("M34", "an inactive supervisor approves wording", "T2c3", rep(VER_APPROVER, VER_APPROVER.replace(" AND v_u.is_active", ""))),
    # ---- bill messages (T4)
    ("M35", "an operator puts a message on bills", "T4e", rep(MSG_APPROVER, MSG_APPROVER.replace(" AND v_u.role = 'tenant_admin'", ""))),
    ("M36", "a message inserted active", "T4g", rep("IF NEW.status IS DISTINCT FROM 'draft' OR NEW.approved_by IS NOT NULL OR NEW.approved_at IS NOT NULL THEN", "IF false THEN")),
    ("M37", "an approval written by hand", "T4f",
     rep("""        ELSIF NEW.approved_by IS DISTINCT FROM OLD.approved_by OR NEW.approved_at IS DISTINCT FROM OLD.approved_at THEN
            RAISE EXCEPTION USING
                MESSAGE = format('bill message""", """        ELSIF false THEN
            RAISE EXCEPTION USING
                MESSAGE = format('bill message""")),
    ("M38", "an active message editable", "T4a", rep("    IF OLD.status = 'draft' THEN\n        IF NEW.status = 'active' THEN", "    IF OLD.status IN ('draft', 'active') THEN\n        IF NEW.status = 'active' AND OLD.status = 'draft' THEN")),
    # ---- the record (L6, L9, L5, M) and the notice
    ("M39", "a bounce dated before a recorded delivery", "R2-14b",
     rep("       OR (NEW.outcome IN ('bounced', 'returned') AND EXISTS", "       OR (false AND EXISTS")),
    ("M40", "an outcome takes no lock on the customer", "CM4",
     rep("PERFORM 1 FROM public.customers k WHERE k.id = v_c.customer_id FOR NO KEY UPDATE;", "")),
    ("M41", "a disconnection notice does not lock its bill", "CM14",
     rep("IF (SELECT i.status FROM public.invoices i WHERE i.id = NEW.invoice_id FOR SHARE) = 'void' THEN", "IF (SELECT i.status FROM public.invoices i WHERE i.id = NEW.invoice_id) = 'void' THEN")),
    ("M42", "a bill not the customer's own", "L9a",
     rep("IF NEW.invoice_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.invoices i WHERE i.id = NEW.invoice_id AND i.tenant_id = NEW.tenant_id AND i.customer_id = NEW.customer_id) THEN", "IF false THEN")),
    ("M43", "a location not the customer's own", "L9b",
     rep("IF NEW.location_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.service_locations l WHERE l.id = NEW.location_id AND l.tenant_id = NEW.tenant_id AND l.customer_id = NEW.customer_id) THEN", "IF false THEN")),
    ("M44", "a contact not the customer's own", "L5a",
     rep("IF NEW.recipient_contact_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.customer_contacts k WHERE k.id = NEW.recipient_contact_id AND k.tenant_id = NEW.tenant_id AND k.customer_id = NEW.customer_id) THEN", "IF false THEN")),
    ("M45", "a copy of another customer's communication", "L5d", rep("OR v_orig.customer_id IS DISTINCT FROM NEW.customer_id\n", "\n")),
    ("M46", "loads after go-live", "M1b", rep("IF NEW.is_load AND NOT public.tenant_load_window_open(NEW.tenant_id) THEN", "IF false THEN")),
    # ---- acts that cite what was sent
    ("M47", "a step dated another day than its communication", "R2-5e",
     rep("IF (NEW.event_date AT TIME ZONE 'UTC')::date IS DISTINCT FROM (v_c.sent_at AT TIME ZONE 'UTC')::date THEN", "IF false THEN")),
    ("M48", "a late notice log checked live (r1, r2)", "R3-1c",
     rep("NOT (v_log OR (NEW.event_type = 'shutoff_notice_sent' AND NEW.communication_id IS NOT NULL\n", "NOT (v_log OR (false\n")),
    ("M49", "one mailing logged as two steps", "R2-5d",
     rep("CREATE UNIQUE INDEX dunning_events_one_per_communication ON public.dunning_events (communication_id) WHERE communication_id IS NOT NULL;", "")),
    ("M50", "a cycle read as the final read", "N2f4",
     rep("OR v_r.reading_purpose NOT IN ('final_read', 'turn_off') OR v_r.status", "OR v_r.status")),
    ("M51", "a final read of another day", "N2f3",
     rep("OR v_r.reading_date IS DISTINCT FROM (NEW.arrived_at AT TIME ZONE 'UTC')::date THEN", "THEN")),
    ("M52", "a copy of the door hanger as the notice left", "N2c3", rep("           OR v_c.copies_communication_id IS NOT NULL\n           OR (v_c.sent_at", "           OR (v_c.sent_at")),
    ("M53", "the notice-left setting written by hand after go-live", "R2-4a",
     rep("        IF pg_catalog.pg_trigger_depth() < 2 THEN\n            RAISE EXCEPTION USING\n                MESSAGE = 'tenant configuration:",
         "        IF false THEN\n            RAISE EXCEPTION USING\n                MESSAGE = 'tenant configuration:")),
    ("M54", "no setting history loaded before go-live", "R2-4b",
     rep("IF NEW.config_key = 'settings.disconnect_notice_left_required' AND NOT public.tenant_load_window_open(NEW.tenant_id) THEN",
         "IF NEW.config_key = 'settings.disconnect_notice_left_required' THEN")),
    ("M55", "a lapse notice older than its enrollment", "R2-13c", rep("           OR (v_c.sent_at AT TIME ZONE 'UTC')::date < v_e.effective_start_date THEN", "           THEN")),
    ("M56", "one lapse notice cited by two lapses", "R2-13d",
     rep("CREATE UNIQUE INDEX customer_program_enrollment_events_one_per_notice ON public.customer_program_enrollment_events (notice_communication_id) WHERE notice_communication_id IS NOT NULL;", "")),
    ("M57", "the fill reads under a malformed session user", "N3e3",
     rep("\n       OR NULLIF(pg_catalog.current_setting('app.user_id', true), '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN", " THEN")),
    ("M58", "a lapse citing another customer's notice", "N3e", rep("OR v_c.customer_id IS DISTINCT FROM v_e.customer_id\n", "\n")),
    # ---- r3: round 2's findings
    ("M80", "the setting stamped at its transaction's start (r2)", "R3-3d",
     rep("NEW.effective_from := pg_catalog.clock_timestamp();", "NEW.effective_from := pg_catalog.now();")),
    ("M81", "a visit reads the setting without locking its utility", "CM17",
     rep("PERFORM 1 FROM public.tenants t WHERE t.id = NEW.tenant_id FOR SHARE;", "")),
    ("M82", "a notice checked against its decision live, not as of its mailing (r2)", "R3-2a",
     rep("v_day, true, 'communication disconnection_notice', NEW.sent_at);", "v_day, true, 'communication disconnection_notice', NULL);")),
    ("M83", "a notice citing a decision recorded after its mailing", "R3-2b",
     rep("IF v_dec.created_at > NEW.sent_at THEN", "IF false THEN")),
    ("M84", "a successor begun before a mailing not retried", "R3-2d",
     rep("WHERE c.kind = 'disconnection_notice' AND c.sent_at >= pg_catalog.now()", "WHERE false")),
    ("M85", "the retry's boundary strict (misses a mailing at the same instant)", "R3-2d",
     rep("WHERE c.kind = 'disconnection_notice' AND c.sent_at >= pg_catalog.now()", "WHERE c.kind = 'disconnection_notice' AND c.sent_at > pg_catalog.now()")),
    ("M86", "an order naming no meter reads any meter (r2's NULL)", "R3-4b",
     both(rep("OR NOT coalesce(v_r.meter_id = v_o.meter_id", "OR NOT (v_r.meter_id = v_o.meter_id"),
          rep("m.location_id = v_o.location_id)), false)", "m.location_id = v_o.location_id)))"))),
    ("M87", "a version not yet in effect retires claiming its start day", "R3-5g",
     rep("NEW.effective_end <> OLD.effective_start - 1)) THEN", "NEW.effective_end > OLD.effective_start)) THEN")),
    ("M88", "retirement may not bring an end date earlier (r2)", "R3-5c",
     rep("           AND NOT (OLD.status = 'approved' AND NEW.status = 'retired'))", "           AND true)")),
    ("M89", "an empty retired bracket refused by the bracket check", "T2t",
     rep("                                                            OR (status = 'retired' AND effective_end = effective_start - 1)),", "),")),
    ("M90", "the no-overlap rule evaluates an empty bracket", "T2t",
     rep("WHERE (status = 'approved' OR (status = 'retired' AND (effective_end IS NULL OR effective_end >= effective_start)))", "WHERE (status IN ('approved', 'retired'))")),
    ("M91", "the backfill takes delivery history it cannot represent", "R3-6a",
     rep("     WHERE (coalesce(i.delivery_attempts, 0) > (i.sent_at IS NOT NULL)::int", "     WHERE (false AND coalesce(i.delivery_attempts, 0) > (i.sent_at IS NOT NULL)::int")),
    ("M92", "the backfill callable by the app", "R3-6b",
     rep("REVOKE ALL ON FUNCTION public.backfill_bill_sendings() FROM PUBLIC, tally_app, tally_core;", "")),
    # ---- coverage round 2 found missing (Codex S3, Fable S4)
    ("M93", "the failure reason written directly", "B3w",
     rep("IF NEW.delivery_attempts IS DISTINCT FROM OLD.delivery_attempts OR NEW.delivery_failed_reason IS DISTINCT FROM OLD.delivery_failed_reason\n",
         "IF NEW.delivery_attempts IS DISTINCT FROM OLD.delivery_attempts\n")),
    ("M94", "the confirmation written directly", "B3x",
     rep("       OR NEW.delivery_confirmed_at IS DISTINCT FROM OLD.delivery_confirmed_at THEN", "       THEN")),
    ("M95", "a bill inserted with attempts", "B3y",
     rep("IF NEW.delivery_attempts IS DISTINCT FROM 0 OR NEW.delivery_failed_reason IS NOT NULL OR NEW.delivery_confirmed_at IS NOT NULL THEN",
         "IF NEW.delivery_failed_reason IS NOT NULL OR NEW.delivery_confirmed_at IS NOT NULL THEN")),
    ("M96", "a bill inserted with a confirmation", "B3z",
     rep("IF NEW.delivery_attempts IS DISTINCT FROM 0 OR NEW.delivery_failed_reason IS NOT NULL OR NEW.delivery_confirmed_at IS NOT NULL THEN",
         "IF NEW.delivery_attempts IS DISTINCT FROM 0 OR NEW.delivery_failed_reason IS NOT NULL THEN")),
    ("M97", "a communication recorded under any isolation", "CM9a",
     rep("""    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication: recorded only""", """    IF false THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication: recorded only""")),
    ("M98", "an outcome recorded under any isolation", "CM9b",
     rep("""    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication event: recorded only""", """    IF false THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication event: recorded only""")),
    ("M99", "a consent recorded under any isolation", "CM9c",
     rep("""    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('delivery consent: recorded only""", """    IF false THEN
        RAISE EXCEPTION USING
            MESSAGE = format('delivery consent: recorded only""")),
    ("M100a", "a format need recorded under any isolation", "CM9d",
     rep("""    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('format need: recorded only""", """    IF false THEN
        RAISE EXCEPTION USING
            MESSAGE = format('format need: recorded only""")),
    ("M101", "a format need takes no lock on the customer", "CM19",
     rep("""    NEW.recorded_at := pg_catalog.now();
    PERFORM 1 FROM public.customers k WHERE k.id = NEW.customer_id FOR NO KEY UPDATE;
    SELECT * INTO v_last FROM public.customer_format_needs f""", """    NEW.recorded_at := pg_catalog.now();
    SELECT * INTO v_last FROM public.customer_format_needs f""")),
    ("M102", "a step needs no communication after go-live (load exemption always)", "N1e",
     rep("""    IF NEW.communication_id IS NULL THEN
        IF public.tenant_load_window_open(NEW.tenant_id) THEN""", """    IF NEW.communication_id IS NULL THEN
        IF true THEN""")),
    ("M103", "no step loaded without its communication before go-live", "R2-16h",
     rep("""    IF NEW.communication_id IS NULL THEN
        IF public.tenant_load_window_open(NEW.tenant_id) THEN""", """    IF NEW.communication_id IS NULL THEN
        IF false THEN""")),
    ("M104", "no lapse loaded with only a reference before go-live", "R2-16j",
     rep("IF v_e.expiry_type = 'calendar' AND coalesce(v_prot, true) AND NOT public.tenant_load_window_open(v_e.tenant_id) THEN",
         "IF v_e.expiry_type = 'calendar' AND coalesce(v_prot, true) THEN")),
    ("M105", "a step citing a notice under another decision", "R3-1c0",
     rep("       OR (v_kind = 'disconnection_notice' AND v_c.collections_decision_id IS DISTINCT FROM NEW.collections_decision_id) THEN",
         "       THEN")),
    ("M106", "a step citing a copy", "R3-1c1",
     rep("       OR v_c.invoice_id IS DISTINCT FROM NEW.invoice_id OR v_c.kind IS DISTINCT FROM v_kind OR v_c.copies_communication_id IS NOT NULL\n",
         "       OR v_c.invoice_id IS DISTINCT FROM NEW.invoice_id OR v_c.kind IS DISTINCT FROM v_kind\n")),
    ("M107", "a step citing a reminder of another bill", "R3-1c2",
     rep("       OR v_c.invoice_id IS DISTINCT FROM NEW.invoice_id OR v_c.kind IS DISTINCT FROM v_kind OR v_c.copies_communication_id IS NOT NULL\n",
         "       OR v_c.kind IS DISTINCT FROM v_kind OR v_c.copies_communication_id IS NOT NULL\n")),
    ("M108", "a final read under review", "R3-8a",
     rep("OR v_r.reading_purpose NOT IN ('final_read', 'turn_off') OR v_r.status IS DISTINCT FROM 'active'", "OR v_r.reading_purpose NOT IN ('final_read', 'turn_off')")),
    ("M109", "one door hanger cited by two visits", "R3-8b",
     rep("CREATE UNIQUE INDEX service_order_field_visits_one_per_notice_left ON public.service_order_field_visits (notice_left_communication_id) WHERE notice_left_communication_id IS NOT NULL;", "")),
    ("M110", "a door hanger at another premises", "R3-4c",
     rep("OR v_c.kind IS DISTINCT FROM 'door_hanger' OR v_c.location_id IS DISTINCT FROM v_o.location_id", "OR v_c.kind IS DISTINCT FROM 'door_hanger'")),
    # ---- r4: round 3's findings
    ("M111", "retirement moves an end already set later (r3)", "R4-1b",
     rep("            OR NEW.effective_end > OLD.effective_end\n", "")),
    ("M112", "a version in effect retires giving up its start day (r3)", "R4-1d",
     rep(" OR NEW.effective_end < OLD.effective_start))", "))")),
    ("M113", "the retry covers only a successor of the notice's decision (r3)", "R4-2a",
     rep("                   OR (x.tenant_id = NEW.tenant_id AND x.act = NEW.act", "                   OR (false AND x.tenant_id = NEW.tenant_id AND x.act = NEW.act")),
    ("M114", "the retry ignores a location-wide decision over a meter's notice", "R4-2a",
     rep("AND (x.meter_id IS NULL OR NEW.meter_id IS NULL OR x.meter_id = NEW.meter_id)", "AND (x.meter_id IS NULL OR x.meter_id = NEW.meter_id)")),
    ("M115", "a setting row loaded before go-live may be dated later (r3)", "R4-3a",
     rep("    ELSIF NEW.config_key = 'settings.disconnect_notice_left_required' AND NEW.effective_from > pg_catalog.clock_timestamp() THEN",
         "    ELSIF false THEN")),
    ("M116", "a step citing a loaded notice is a log line (r3)", "R4-4a",
     rep("\n                                                         AND EXISTS (SELECT 1 FROM public.communications c WHERE c.id = NEW.communication_id AND NOT c.is_load))),", ")),")),
    ("M117", "the backfill records a sent bill again (r3: a second call doubles the record)", "R4-5c",
     rep("""     WHERE i.sent_at IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM public.communications c WHERE c.invoice_id = i.id AND c.kind = 'bill');""", "     WHERE i.sent_at IS NOT NULL;")),
    ("M118", "the backfill leaves the projection off (zero attempts kept; r3)", "R4-5d",
     both(rep("    ALTER TABLE public.communications DISABLE TRIGGER a_enforce_communication;\n    INSERT",
              "    ALTER TABLE public.communications DISABLE TRIGGER a_enforce_communication;\n    ALTER TABLE public.communications DISABLE TRIGGER z_project_bill_sending;\n    INSERT"),
          rep("    ALTER TABLE public.communications ENABLE ALWAYS TRIGGER a_enforce_communication;\n    RETURN v_n;",
              "    ALTER TABLE public.communications ENABLE ALWAYS TRIGGER a_enforce_communication;\n    ALTER TABLE public.communications ENABLE ALWAYS TRIGGER z_project_bill_sending;\n    RETURN v_n;"))),
    ("M119", "the backfill takes a failure it cannot represent", "R4-5a",
     rep("            OR i.delivery_failed_reason IS NOT NULL OR i.delivery_confirmed_at IS NOT NULL)", "            OR i.delivery_confirmed_at IS NOT NULL)")),
    ("M120", "the backfill takes a confirmation it cannot represent", "R4-5b",
     rep("            OR i.delivery_failed_reason IS NOT NULL OR i.delivery_confirmed_at IS NOT NULL)", "            OR i.delivery_failed_reason IS NOT NULL)")),
    ("M121", "a bill inserted with a failure reason", "B3v",
     rep("IF NEW.delivery_attempts IS DISTINCT FROM 0 OR NEW.delivery_failed_reason IS NOT NULL OR NEW.delivery_confirmed_at IS NOT NULL THEN",
         "IF NEW.delivery_attempts IS DISTINCT FROM 0 OR NEW.delivery_confirmed_at IS NOT NULL THEN")),
    ("M122", "a step citing a communication of another kind", "R4-7a",
     rep("OR v_c.kind IS DISTINCT FROM v_kind OR v_c.copies_communication_id IS NOT NULL\n", "OR v_c.copies_communication_id IS NOT NULL\n")),
    # ---- r5: round 4's findings
    ("M123", "the retry ignores a meter decision under a location-wide notice", "R5-6a",
     rep("AND (x.meter_id IS NULL OR NEW.meter_id IS NULL OR x.meter_id = NEW.meter_id)", "AND (NEW.meter_id IS NULL OR x.meter_id = NEW.meter_id)")),
    ("M124", "a notice left of another kind", "N2c2",
     rep("OR v_c.kind IS DISTINCT FROM 'door_hanger' OR v_c.location_id IS DISTINCT FROM v_o.location_id", "OR v_c.location_id IS DISTINCT FROM v_o.location_id")),
    ("M125", "a door hanger left on another day", "R5-8a",
     rep("           OR (v_c.sent_at AT TIME ZONE 'UTC')::date IS DISTINCT FROM (NEW.arrived_at AT TIME ZONE 'UTC')::date THEN", "           THEN")),
    ("M126", "a final read of another utility", "R5-8b",
     rep("        IF v_r.tenant_id IS DISTINCT FROM NEW.tenant_id\n", "        IF false\n")),
    ("M127", "a final read of another meter when the order names one", "N2f",
     rep("OR NOT coalesce(v_r.meter_id = v_o.meter_id\n", "OR NOT coalesce(v_o.meter_id IS NOT NULL\n")),
    # ---- the invariant (apply)
    ("M70", "the setting's forward rule switched to ORIGIN only", "APPLY:a v5.4.2-34 trigger",
     tail("ALTER TABLE public.tenant_configuration_history ENABLE TRIGGER a_enforce_notice_left_setting_forward;")),
    ("M71", "a unique index added on communications", "APPLY:a v5.4.2-34 index",
     tail("CREATE UNIQUE INDEX m34_x ON public.communications (invoice_id, id);")),
    ("M72", "delivery defaulted to email again", "APPLY:default is not 'mail'",
     tail("ALTER TABLE public.customers ALTER COLUMN billing_delivery_method SET DEFAULT 'email';")),
    ("M73", "one step per mailing dropped", "APPLY:a v5.4.2-34 index",
     tail("DROP INDEX public.dunning_events_one_per_communication;")),
    ("M74", "wording made deletable", "APPLY:a v5.4.2-34 trigger",
     tail("DROP TRIGGER no_hard_delete ON public.notice_template_variants;")),
    ("M75", "-26's dunning guard changed under -34", "APPLY:a v5.4.2-34 function",
     tail("CREATE OR REPLACE FUNCTION public.enforce_dunning_event() RETURNS trigger LANGUAGE plpgsql SET search_path = public, pg_temp AS $m$ BEGIN RETURN NEW; END $m$;")),
    ("M76", "the projection granted to PUBLIC", "APPLY:a v5.4.2-34 function",
     tail("GRANT EXECUTE ON FUNCTION public.project_bill_sending(uuid) TO PUBLIC;")),
]

def sh(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, input=inp, capture_output=True, text=True)


def sh_ordered(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    """stdout and stderr in one stream, in the order written."""
    return subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def runner(check: str) -> tuple[list[str], str | None, str]:
    """The command, its input, and the check's bare name."""
    if re.fullmatch(r"CM\d+[a-z0-9]*", check):
        return ["bash", str(HERE / "races/communications-34.sh"), DB], None, check
    # A mutation that loops must report, not hang: a timeout is a MISS (ERROR before the named FAIL).
    return ["docker", "exec", "-i", "-e", "PGOPTIONS=-c statement_timeout=300s", "tally-pg", "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-q", "-o", "/dev/null", "-f", "-"], \
        (HERE / "battery-34.sql").read_text(), check


def classify(text: str, name: str) -> tuple[bool, str]:
    """r3 (Codex r2 S2): the first line that reports any failure must be the
    named check's FAIL. A race prints FAIL only with its damage (B admitted
    where it must be refused, a guard's refusal where it must pass, or a
    readback); a timeout, a lost connection, a permission error, a failed
    session A or a right outcome with no wait seen is BROKEN, which is never a
    catch. Infrastructure errors (ERROR, FATAL, PANIC) count as the first
    failure too."""
    lines = [re.sub(r"^psql:[^:]+:\d+: ", "", l) for l in text.splitlines()]
    fails = [re.sub(r"^.*?\b(FAIL|BROKEN) ", r"\1 ", l) for l in lines if re.search(r"\b(FAIL|BROKEN)\b|ERROR|FATAL|PANIC", l)]
    first = fails[0][:160] if fails else ""
    return bool(fails) and re.match(rf"FAIL {re.escape(name)}[:\s]", fails[0]) is not None, first


SELFTEST = [
    # (literal output, check, caught?)
    ("BROKEN CR2 a late fee: B failed for another reason: ERROR:  57014: canceling statement due to statement timeout", "CR2", False),
    ("BROKEN CR3 a supersession: B failed for another reason: FATAL:  terminating connection", "CR3", False),
    ("BROKEN CR2 a late fee: B failed for another reason: ERROR:  42501: permission denied for table adhoc_charges", "CR2", False),
    ("BROKEN CR2 a late fee: session A itself failed: connection lost", "CR2", False),
    ("BROKEN CR2 a late fee: B was never seen waiting on a lock (outcome as expected: sequential, inconclusive)", "CR2", False),
    ("PASS CR1 x\nFAIL CR2 a late fee: no lock wait, and the damage: B was admitted, not refused with '[A4]'", "CR2", True),
    ("FAIL CR6b … : got [current/payment_plan], expected [reminder_sent/payment_plan]", "CR6b", True),
    ("PASS CR1 x\nERROR:  could not connect\nFAIL CR2 damage", "CR2", False),
    ("NOTICE:  PASS A1\nERROR:  FAIL A2 x: accepted", "A2", True),
    ("NOTICE:  PASS A1\nERROR:  FAIL A3 x: accepted", "A2", False),
    # r4 (Codex S1): what the race script's producers now print for an infrastructure failure.
    ("PASS CR6 x\nBROKEN CR7 a decision under REPEATABLE READ is refused: psql: error: connection to server failed: Connection refused", "CR7", False),
    ("BROKEN CR10 the crew acted: setup (the arrival): FATAL:  terminating connection due to administrator command", "CR10", False),
    ("BROKEN CR6b … : the readback failed: psql: error: connection to server failed", "CR6b", False),
    ("BROKEN CR9 an order: B succeeded and wrote nothing (a zero-row write is not an admission)", "CR9", False),
    ("PASS CR7b x\nFAIL CR7c a late-fee line under REPEATABLE READ is refused: damage: admitted (1 row read back)", "CR7c", True),
]


def selftest() -> int:
    bad = 0
    for text, name, want in SELFTEST:
        got, first = classify(text.replace("\\n", "\n"), name)
        if got != want:
            print(f"SELFTEST FAIL: {name} expected {'caught' if want else 'missed'}: {first}")
            bad += 1
    print(f"selftest: {len(SELFTEST) - bad}/{len(SELFTEST)}")
    # r5 (Codex r4 S3): a mutation names its check by label, so every
    # battery label is unique (r6: refuses_state included; the race
    # script's literal labels are listed, not checked: a race's PASS, FAIL
    # and BROKEN branches repeat its label by design).
    import collections
    import re as _re
    for f in ("battery-34.sql", "races/communications-34.sh"):
        text = (HERE / f).read_text()
        pat = r"pg_temp\.(?:ok|admits|refuses_at|refuses_state)\(\s*'([^ ']+)" if f.endswith(".sql") else r'echo "(?:PASS|FAIL|BROKEN) (CM[0-9]+[a-z0-9]*)[ :]'
        labels = _re.findall(pat, text)
        dup = sorted(k for k, v in collections.Counter(labels).items() if v > 1)
        if f.endswith(".sql") and dup:
            print(f"SELFTEST FAIL: duplicate battery labels: {dup}")
            bad += 1
        else:
            print(f"labels: {f} {len(labels)} checks, unique" if not dup else f"labels: {f}: {len(set(labels))} distinct")
    # r5 (Codex r4 S1): the race script's producers, fed literal psql outputs.
    r = sh_ordered(["bash", str(HERE / "races/communications-34.sh"), "--selftest"])
    last = (r.stdout.strip().splitlines() or [""])[-1]
    print(f"race producers {last}")
    if r.returncode != 0:
        print(r.stdout)
        bad += 1
    return 1 if bad else 0


def main() -> int:
    base = PATCH.read_text()
    args = sys.argv[1:]
    if "--selftest" in args:
        return selftest()
    if selftest():
        return 1
    anchors_only = "--anchors" in args
    only = {a for a in args if a != "--anchors"}
    missed = ran = 0
    for mid, what, check, mut in MUTATIONS:
        if only and mid not in only:
            continue
        ran += 1
        try:
            patched = mut(base)
            # -34's invariant (and the carried -26 and -33 ones) pin every
            # function body, constraint and index, and would refuse every
            # behavioural mutation at apply. Such a mutation drops those three
            # calls; the battery's V5, H4 and H5 still run them, after the
            # named checks, so a mutation only an invariant catches is missed.
            if not check.startswith("APPLY"):
                for f in INVARIANTS:
                    patched = patched.replace(f"    PERFORM public.{f}();\n", "", 1)
        except AssertionError as exc:
            print(f"{mid} ANCHOR-ERROR: {exc}")
            missed += 1
            continue
        if anchors_only:
            continue
        setup = [sh(["docker", "exec", "tally-pg", "psql", "-U", "tally", "-d", "postgres", "-v", "ON_ERROR_STOP=1", "-qc", q])
                 for q in (f"DROP DATABASE IF EXISTS {DB}", f"CREATE DATABASE {DB} TEMPLATE {BASE}")]
        # A TEMPLATE clone does not copy the database ACL: revoke TEMP again.
        setup.append(sh(["docker", "exec", "tally-pg", "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-qc", f"REVOKE TEMP ON DATABASE {DB} FROM PUBLIC, tally_app, tally_core"]))
        if any(x.returncode for x in setup):
            print(f"{mid} SETUP-ERROR: {next(x.stderr.strip() for x in setup if x.returncode)[:140]}")
            missed += 1
            continue
        a = sh(["docker", "exec", "-i", "-e", "PGOPTIONS=-c search_path= -c check_function_bodies=on", "tally-pg",
                "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-q", "-o", "/dev/null", "-f", "-"], patched)
        if a.returncode:
            last = a.stderr.strip().splitlines()[-1] if a.stderr.strip() else "?"
            phrase = check.split(":", 1)[1] if check.startswith("APPLY:") else None
            if phrase is not None and phrase in a.stderr:
                print(f"{mid} caught at apply: {what} ({phrase})")
            elif phrase is not None:
                print(f"{mid} MISSED (apply failed, but not on \"{phrase}\"): {what}: {last[:140]}")
                missed += 1
            else:
                print(f"{mid} APPLY-ERROR ({what}): {last[:140]}")
                missed += 1
            continue
        if check.startswith("APPLY"):
            print(f"{mid} MISSED (applied cleanly): {what}")
            missed += 1
            continue
        cmd, inp, name = runner(check)
        text = sh_ordered(cmd, inp).stdout
        caught, first = classify(text, name)
        if caught:
            print(f"{mid} caught at {check}: {what}")
        else:
            print(f"{mid} MISSED ({check}): {what}  [first: {first}]")
            missed += 1
    if anchors_only:
        print(f"{ran - missed}/{ran} anchors unique")
        return 1 if missed else 0
    print(f"{ran - missed}/{ran} caught")
    sh(["docker", "exec", "tally-pg", "psql", "-U", "tally", "-d", "postgres", "-qc", f"DROP DATABASE IF EXISTS {DB}"])
    return 1 if missed else 0


if __name__ == "__main__":
    sys.exit(main())
