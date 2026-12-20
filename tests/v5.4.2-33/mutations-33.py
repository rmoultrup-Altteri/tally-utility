#!/usr/bin/env python3
"""v5.4.2-33 — prove the -33 checks CATCH drift, not merely pass.

Each mutation alters a copy of the patch, applies it (strict: search_path ''
and function-body checking on) to a fresh clone of a base without -33 (M33_BASE, default tally), with TEMP
revoked, and runs the script that owns the named check:

  battery check (V S F P M C H)        battery-33.sql
  ER1-ER8                              races/enrollments-33.sh
  APPLY:<phrase>                       the patch itself must refuse, with that phrase

CAUGHT only when the FIRST failure printed is the named check's (the -21
rule). A mutation an EARLIER check catches is reported as missed: its named
check is wrong, or a guard is redundant — fix the name or remove the
duplicate, never loosen the rule.

    python3 tests/v5.4.2-33/mutations-33.py [--anchors] [M01 M12 ...]
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[2]
PATCH = Path(os.environ.get("PATCH33") or ROOT / "sql/v5.4.2-33-program-enrollments.sql")
HERE = ROOT / "tests/v5.4.2-33"
BASE = os.environ.get("M33_BASE", "tally")
DB = "m33"


def rep(old: str, new: str) -> Callable[[str], str]:
    def m(s: str) -> str:
        assert s.count(old) == 1, f"mutation anchor not unique/found ({s.count(old)}): {old[:90]!r}"
        return s.replace(old, new, 1)
    return m


def tail(sql: str) -> Callable[[str], str]:
    """Append statements just before the patch's own invariant run."""
    return rep("DO $$ BEGIN\n    PERFORM public.assert_enrollment_guard_invariants();",
               sql + "\nDO $$ BEGIN\n    PERFORM public.assert_enrollment_guard_invariants();")



# M31: the predecessor superseded before the successor is activated (the flag flips).
SUCC_FIRST_OLD = """        UPDATE public.customer_program_enrollments SET status = 'active' WHERE id = v_e.id;
        IF v_p.status = 'active' THEN
            INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, is_load)
            VALUES (v_e.tenant_id, v_p.id, 'superseded',
                    CASE WHEN NEW.is_load THEN LEAST(NEW.effective_date, v_today) ELSE v_today END,
                    format('superseded by renewal %s (v5.4.2-33)', v_e.id), NEW.is_load);
        END IF;
"""
SUCC_FIRST_NEW = """        IF v_p.status = 'active' THEN
            INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, is_load)
            VALUES (v_e.tenant_id, v_p.id, 'superseded',
                    CASE WHEN NEW.is_load THEN LEAST(NEW.effective_date, v_today) ELSE v_today END,
                    format('superseded by renewal %s (v5.4.2-33)', v_e.id), NEW.is_load);
        END IF;
        UPDATE public.customer_program_enrollments SET status = 'active' WHERE id = v_e.id;
"""
# M34b: the r1 lock order: the predecessor locked only after the successor's update took the customer.
PRED_LATE_OLD1 = "WHERE p.id = v_e.supersedes_enrollment_id FOR UPDATE;"
PRED_LATE_NEW1 = "WHERE p.id = v_e.supersedes_enrollment_id;"
PRED_LATE_OLD2 = """        UPDATE public.customer_program_enrollments SET status = 'active' WHERE id = v_e.id;
        IF v_p.status = 'active' THEN"""
PRED_LATE_NEW2 = """        UPDATE public.customer_program_enrollments SET status = 'active' WHERE id = v_e.id;
        PERFORM 1 FROM public.customer_program_enrollments p WHERE p.id = v_p.id FOR UPDATE;
        IF v_p.status = 'active' THEN"""


# The supervisor and evidence checks appear twice (S4 and S6d/S6e): each
# mutation anchors on the block with its own message.
S4A = """            IF NOT (v_u.role = 'tenant_admin' AND v_u.tenant_id = v_e.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: ending a protection early"""
S4B = """            IF NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]' THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: ending a protection cites"""
S6D = """            IF NOT (v_u.role = 'tenant_admin' AND v_u.tenant_id = v_e.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: this renewal"""
S6E = """            IF NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]' THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: a renewal that ends"""


def both(*ms):
    def m(s):
        for f in ms:
            s = f(s)
        return s
    return m


MUTATIONS = [
    # ---- S2, F1, P6: the enrollment row
    ("M01", "an enrollment born active", "S2b",
     rep("IF NEW.status IS DISTINCT FROM 'pending_application' THEN", "IF false THEN")),
    ("M02", "a status written directly", "S2a",
     rep("IF NEW.status IS DISTINCT FROM OLD.status AND pg_catalog.pg_trigger_depth() < 2 THEN", "IF false THEN")),
    ("M03", "the depth fence at = 0 (fences nothing)", "S2a",
     rep("NEW.status IS DISTINCT FROM OLD.status AND pg_catalog.pg_trigger_depth() < 2", "NEW.status IS DISTINCT FROM OLD.status AND pg_catalog.pg_trigger_depth() < 1")),
    ("M04", "facts editable once active", "F1a",
     rep("OR (OLD.status <> 'pending_application'\n               AND (NEW.program_type", "OR (false\n               AND (NEW.program_type")),
    ("M05", "the tenant editable", "F1g",
     rep("IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id\n           OR NEW.customer_id", "IF false\n           OR NEW.customer_id")),
    ("M06", "an installment agreement changed after set", "P6g",
     rep("AND (OLD.installment_agreement_id IS NOT NULL OR OLD.status NOT IN ('pending_application', 'active')) THEN", "AND false THEN")),
    ("M07", "a plan naming a plan", "P6d",
     rep("IF NEW.program_type <> 'medical_certificate' OR NOT FOUND", "IF NOT FOUND")),
    ("M08", "a hold naming another customer's plan", "P6b",
     rep("OR v_t.customer_id IS DISTINCT FROM NEW.customer_id\n", "\n")),
    ("M09", "a hold naming a budget plan", "P6c",
     rep("           OR v_t.program_type <> 'payment_arrangement' THEN", "           THEN")),
    # ---- P3c, P3d: plan rows
    ("M10", "a plan row under REPEATABLE READ", "ER6",
     rep("IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s: a payment plan",
         "IF false THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s: a payment plan")),
    ("M11", "an installment moved to another plan", "P3c4",
     rep("IF TG_OP = 'UPDATE' AND (NEW.enrollment_id, NEW.tenant_id) IS DISTINCT FROM (OLD.enrollment_id, OLD.tenant_id) THEN", "IF false THEN")),
    ("M12", "terms on a medical hold", "P3d",
     rep("IF NOT FOUND OR v_e.program_type <> 'payment_arrangement' OR v_e.tenant_id IS DISTINCT FROM v_tenant THEN", "IF NOT FOUND OR v_e.tenant_id IS DISTINCT FROM v_tenant THEN")),
    ("M13", "a plan edited once active", "P3c",
     rep("IF v_e.status <> 'pending_application' THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s: plan", "IF false THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s: plan")),
    ("M14", "a plan row takes no lock on its plan", "ER3b",
     rep("WHERE id = v_enrollment FOR SHARE;", "WHERE id = v_enrollment;")),
    # ---- S1: the event record
    ("M15", "an event under REPEATABLE READ", "ER5",
     rep("IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('enrollment event:",
         "IF false THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('enrollment event:")),
    ("M16", "a caller's recorder kept", "S1c",
     rep("       OR (NEW.recorded_by IS NOT NULL AND NEW.recorded_by IS DISTINCT FROM v_user) THEN", "       THEN")),
    ("M17", "an event with no session user", "S1c2",
     rep("IF v_user IS NULL OR v_u.id IS NULL OR (v_u", "IF (v_u")),
    ("M18", "a reason of spaces", "S1a",
     rep("IF NEW.reason IS NULL OR NEW.reason !~ '[[:alnum:]]' THEN", "IF NEW.reason IS NULL THEN")),
    ("M19", "another utility's enrollment", "H1",
     rep("IF NOT FOUND OR v_e.tenant_id IS DISTINCT FROM NEW.tenant_id THEN", "IF false THEN")),
    ("M20", "a caller's from_status kept", "S1b",
     rep("IF NEW.from_status IS NOT NULL AND NEW.from_status IS DISTINCT FROM v_e.status THEN", "IF false THEN")),
    ("M21", "from_status not filled", "S1e",
     rep("    NEW.from_status := v_e.status;\n", "")),
    ("M22", "an event changed", "S1h",
     rep("""BEGIN
    RAISE EXCEPTION USING
        MESSAGE = format('customer_program_enrollment_events is add-only""", """BEGIN
    IF true THEN RETURN COALESCE(NEW, OLD); END IF;
    RAISE EXCEPTION USING
        MESSAGE = format('customer_program_enrollment_events is add-only""")),
    ("M23", "the app may update events", "V3",
     tail("GRANT UPDATE ON public.customer_program_enrollment_events TO tally_app;")),
    # ---- S3, S6: the moves
    ("M24", "a caller's superseded", "S6e",
     rep("IF NEW.to_status = 'superseded' AND pg_catalog.pg_trigger_depth() < 2 THEN", "IF false THEN")),
    ("M25", "pending to expired", "S3c",
     rep("(v_e.status = 'pending_application' AND NEW.to_status IN ('active', 'canceled'))", "(v_e.status = 'pending_application' AND NEW.to_status IN ('active', 'canceled', 'expired'))")),
    ("M26", "active to active", "S3h",
     rep("NEW.to_status IN ('expired', 'breached', 'completed', 'canceled', 'superseded'))", "NEW.to_status IN ('active', 'expired', 'breached', 'completed', 'canceled', 'superseded'))")),
    ("M27", "canceled not final", "S3k",
     rep("(v_e.status = 'pending_application' AND NEW.to_status IN", "(v_e.status IN ('pending_application', 'canceled') AND NEW.to_status IN")),
    ("M28", "an activation on another day", "S3b",
     rep("IF NEW.to_status = 'active' AND NEW.effective_date IS DISTINCT FROM v_e.effective_start_date THEN", "IF false THEN")),
    ("M29", "a renewal leaves its predecessor active", "S1l",
     rep("        IF v_p.status = 'active' THEN\n            INSERT", "        IF false THEN\n            INSERT")),
    ("M30", "the one-active rule not deferred across a renewal", "S1l",
     rep("        SET CONSTRAINTS public.idx_cpe_one_active_per_type DEFERRED;\n", "")),
    ("M31", "a renewal supersedes first (the flag flips)", "S6d",
     rep(SUCC_FIRST_OLD, SUCC_FIRST_NEW)),
    # r3: S6f now backs the exclusion constraint in every mode, so widening
    # the constraint alone is refused there (measured: ER1 refused [S6f]).
    # M32 removes both; M85 removes S6f alone (under replica mode, S6t).
    ("M32", "two renewals both active (constraint and S6f both gone)", "ER1",
     both(rep("program_type WITH =) WHERE (status = 'active')", "program_type WITH =, id WITH =) WHERE (status = 'active')"),
          rep("IF EXISTS (SELECT 1 FROM public.customer_program_enrollments o", "IF false AND EXISTS (SELECT 1 FROM public.customer_program_enrollments o"))),
    ("M33", "an event takes no lock on its enrollment", "ER2",
     rep("WHERE id = NEW.enrollment_id FOR UPDATE;", "WHERE id = NEW.enrollment_id;")),
    # r2 (Opus S1, Fable S3): M34 is back. The predecessor is now locked
    # before the successor's update takes the customer, so a writer holding
    # the predecessor and then ending it deadlocks without that lock (ER2d).
    ("M34", "a renewal reads its predecessor without FOR UPDATE", "ER2d",
     rep(PRED_LATE_OLD1, PRED_LATE_NEW1)),
    ("M34b", "the predecessor locked after the successor's update (r1's order)", "ER2d",
     both(rep(PRED_LATE_OLD1, PRED_LATE_NEW1), rep(PRED_LATE_OLD2, PRED_LATE_NEW2))),
    # ---- P4, P5: breach
    ("M35", "a breach of a program with no terms", "P5a",
     rep("IF NOT v_type.breach_applies THEN", "IF false THEN")),
    ("M36", "a breach with no cause", "P4a",
     rep("IF NEW.breach_cause IS NULL THEN", "IF false THEN")),
    ("M37", "a missed installment not named", "P4b",
     rep("IF (NEW.breach_cause = 'missed_installment') <> (NEW.installment_id IS NOT NULL)\n           OR", "IF false\n           OR")),
    ("M38", "a missed installment not yet due", "P4b2",
     rep("ELSE i.due_date < NEW.effective_date AND i.due_date >= v_recorded END", "ELSE true END")),
    ("M39", "another plan's installment", "P4b3",
     rep("WHERE i.id = NEW.installment_id AND i.enrollment_id = v_e.id\n", "WHERE i.id = NEW.installment_id\n")),
    ("M40", "a cause on a completion", "P4a3",
     rep("ELSIF NEW.breach_cause IS NOT NULL OR NEW.installment_id IS NOT NULL THEN", "ELSIF false THEN")),
    # ---- M2: loads
    ("M41", "loads still open after go-live", "M2e",
     rep("IF (v_cutover IS NOT NULL AND v_today > v_cutover)\n", "IF (false)\n")),
    ("M42", "loads closed on go-live day itself (boundary)", "M2i",
     rep("IF (v_cutover IS NOT NULL AND v_today > v_cutover)\n", "IF (v_cutover IS NOT NULL AND v_today >= v_cutover)\n")),
    ("M42b", "a load after live history", "M2j",
     rep("IF EXISTS (SELECT 1 FROM public.customer_program_enrollment_events x WHERE x.enrollment_id = v_e.id AND NOT x.is_load) THEN", "IF false THEN")),
    ("M43", "a load meets the supervisor gate", "M2a",
     rep("IF v_lifting AND NOT NEW.is_load THEN", "IF v_lifting THEN")),
    # ---- S4, S5: lifting
    ("M44", "an operator ends a protection", "S4a",
     rep(S4A, S4A.replace("IF NOT (v_u.role = 'tenant_admin' AND v_u.tenant_id = v_e.tenant_id) THEN", "IF false THEN"))),
    ("M45", "evidence of spaces", "S4b2",
     rep(S4B, S4B.replace("IF NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]' THEN", "IF NEW.evidence_ref IS NULL THEN"))),
    ("M46", "no evidence", "S4b",
     rep(S4B, S4B.replace("IF NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]' THEN", "IF false THEN"))),
    ("M47", "an event-terminated protection lapses like a dated one", "S4e",
     rep("IF NEW.to_status IN ('canceled', 'completed') OR (NEW.to_status = 'expired' AND v_e.expiry_type = 'event') THEN", "IF NEW.to_status IN ('canceled', 'completed') THEN")),
    ("M48", "a lapse on the end date (boundary)", "S4j",
     rep("NEW.effective_date <= v_e.effective_end_date THEN", "NEW.effective_date < v_e.effective_end_date THEN")),
    ("M49", "a lapse before the end date", "S4i",
     rep("IF v_e.effective_end_date IS NULL OR NEW.effective_date <= v_e.effective_end_date THEN", "IF v_e.effective_end_date IS NULL THEN")),
    ("M50", "a lapse with no end date", "S4r",
     rep("IF v_e.effective_end_date IS NULL OR NEW.effective_date <= v_e.effective_end_date THEN", "IF NEW.effective_date <= v_e.effective_end_date THEN")),
    ("M51", "a notice reference of spaces", "S4l",
     rep("IF NEW.notice_ref IS NULL OR NEW.notice_ref !~ '[[:alnum:]]' OR NEW.notice_sent_on IS NULL", "IF NEW.notice_ref IS NULL OR NEW.notice_sent_on IS NULL")),
    ("M52", "a notice with no date", "S4n",
     rep("OR NEW.notice_ref !~ '[[:alnum:]]' OR NEW.notice_sent_on IS NULL\n", "OR NEW.notice_ref !~ '[[:alnum:]]'\n")),
    ("M53", "a notice the same day (boundary)", "S4m",
     rep("OR NEW.notice_sent_on >= NEW.effective_date THEN", "OR NEW.notice_sent_on > NEW.effective_date THEN")),
    ("M54", "no lapse notice", "S4k",
     rep("IF NEW.notice_ref IS NULL OR NEW.notice_ref !~ '[[:alnum:]]' OR NEW.notice_sent_on IS NULL\n               OR NEW.notice_sent_on >= NEW.effective_date THEN", "IF false THEN")),
    ("M55", "a move out of active backdated", "S5a",
     rep("(NEW.effective_date < v_today AND NOT NEW.is_load)", "false")),
    ("M56", "a move out of active today refused (boundary)", "S1k",
     rep("(NEW.effective_date < v_today AND NOT NEW.is_load)", "(NEW.effective_date <= v_today AND NOT NEW.is_load)")),
    ("M55b", "a move out of active dated in the future (r2 item 2)", "S5d",
     rep("(NEW.effective_date > v_today OR ", "(")),
    ("M55c", "the future bound spares loads", "M2k",
     rep("(NEW.effective_date > v_today OR ", "((NEW.effective_date > v_today AND NOT NEW.is_load) OR ")),
    ("M57", "a completion is not a lift", "S4s",
     rep("AND NEW.to_status IN ('expired', 'breached', 'completed', 'canceled');", "AND NEW.to_status IN ('expired', 'breached', 'canceled');")),
    ("M57b", "a completion lifts with a reason alone (r2 item 3)", "S4s",
     rep("IF NEW.to_status IN ('canceled', 'completed') OR (NEW.to_status", "IF NEW.to_status IN ('canceled') OR (NEW.to_status")),
    ("M58", "every program gated as protective", "S1k",
     rep("v_lifting := v_type.is_disconnect_protective AND v_e.status = 'active'", "v_lifting := v_e.status = 'active'")),
    # ---- P3: a plan's schedule
    ("M59", "a plan with no terms", "P3a",
     rep("IF NEW.to_status = 'active' AND v_e.program_type = 'payment_arrangement' THEN", "IF false THEN")),
    ("M60", "a plan with terms and no installments", "P3a2",
     rep("IF v_covered IS NULL OR v_n = 0 THEN", "IF v_covered IS NULL THEN")),
    ("M61", "a plan off by a cent", "P3b",
     rep("IF v_sum <> v_covered THEN", "IF false THEN")),
    ("M62", "a gap in the numbers", "P3e",
     rep("IF v_max <> v_n OR v_disorder THEN", "IF v_disorder THEN")),
    ("M63", "dates out of order", "P3e2",
     rep("IF v_max <> v_n OR v_disorder THEN", "IF v_max <> v_n THEN")),
    ("M64", "two installments due the same day (boundary)", "P3e3",
     rep("bool_or(i.due_date <= coalesce(lag_due, i.due_date - 1))", "bool_or(i.due_date < coalesce(lag_due, i.due_date - 1))")),
    # ---- S7: the reader
    ("M65", "past its end on the end date itself (boundary)", "S7d",
     rep("AND e.effective_end_date < p_on", "AND e.effective_end_date <= p_on")),
    ("M66", "a lapsed enrollment still listed", "S4p",
     rep("WHERE e.tenant_id = p_tenant AND e.status = 'active' AND e.expiry_type = 'calendar'", "WHERE e.tenant_id = p_tenant AND e.expiry_type = 'calendar'")),
    # ---- r2: the event's id (item 1)
    ("M70", "the caller's event id kept (ON CONFLICT drops the event)", "S1j2",
     rep("    NEW.id := pg_catalog.gen_random_uuid();\n", "")),
    # ---- r2: the renewal (items 5, 6, 8)
    ("M74", "a renewal of another type (replica mode)", "S6r",
     rep("           OR v_p.program_type IS DISTINCT FROM v_e.program_type THEN", "           THEN")),
    ("M75", "an enrollment renews itself", "S6q",
     rep("IF v_p.id IS NOT DISTINCT FROM v_e.id\n           OR", "IF false\n           OR")),
    ("M76", "the customer movable under replica mode", "F1h",
     rep("           OR NEW.customer_id IS DISTINCT FROM OLD.customer_id\n", "")),
    ("M77a", "a shorter renewal by an operator", "S6j",
     rep(S6D, S6D.replace("IF NOT (v_u.role = 'tenant_admin' AND v_u.tenant_id = v_e.tenant_id) THEN", "IF false THEN"))),
    ("M77b", "a shorter renewal with no evidence", "S6k",
     rep(S6E, S6E.replace("IF NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]' THEN", "IF false THEN"))),
    ("M77c", "an earlier calendar end not seen as shorter", "S6j",
     rep(" OR v_e.effective_end_date < v_p.effective_end_date)", ")")),
    ("M77d", "an event-terminated predecessor not seen as longer", "S6n",
     rep("(v_p.expiry_type = 'event' OR ", "(")),
    ("M77e", "a predecessor with no end not seen as longer", "S6o",
     rep(" OR v_p.effective_end_date IS NULL OR ", " OR ")),
    ("M77f", "the same end seen as shorter (boundary)", "S6p",
     rep("v_e.effective_end_date < v_p.effective_end_date)", "v_e.effective_end_date <= v_p.effective_end_date)")),
    # ---- r2: a pending type fixed once something hangs on it (item 7)
    ("M78a", "a hold retyped with its link", "F2e",
     rep("AND (OLD.installment_agreement_id IS NOT NULL\n                OR EXISTS", "AND (false\n                OR EXISTS")),
    ("M78b", "a plan with terms retyped", "F2c",
     rep("OR EXISTS (SELECT 1 FROM public.payment_plan_terms t WHERE t.enrollment_id = OLD.id)", "OR false")),
    ("M78c", "a plan with installments retyped", "F2d",
     rep("OR EXISTS (SELECT 1 FROM public.payment_plan_installments i WHERE i.enrollment_id = OLD.id)", "OR false")),
    ("M78d", "a plan named by a hold retyped", "F2f",
     rep("OR EXISTS (SELECT 1 FROM public.customer_program_enrollments h WHERE h.installment_agreement_id = OLD.id)) THEN", "OR false) THEN")),
    # r3 (Fable S2): the pin's two halves, each with its own race leg.
    ("M79", "a retype under REPEATABLE READ", "ER8",
     rep("IF ((TG_OP = 'UPDATE' AND NEW.program_type IS DISTINCT FROM OLD.program_type)\n        OR", "IF (false\n        OR")),
    ("M79b", "a link under REPEATABLE READ", "ER8b",
     rep("        OR (NEW.installment_agreement_id IS NOT NULL\n            AND (TG_OP = 'INSERT' OR NEW.installment_agreement_id IS DISTINCT FROM OLD.installment_agreement_id)))\n       AND pg_catalog",
         "        OR false)\n       AND pg_catalog")),
    ("M80", "a link takes no lock on its plan", "ER7",
     rep("WHERE id = NEW.installment_agreement_id FOR SHARE;", "WHERE id = NEW.installment_agreement_id;")),
    # ---- r3 (review round 2)
    ("M85", "two actives of one type under replica mode", "S6t",
     rep("IF EXISTS (SELECT 1 FROM public.customer_program_enrollments o", "IF false AND EXISTS (SELECT 1 FROM public.customer_program_enrollments o")),
    # r4: the closure is a stored fact written by a trigger on tenants.
    ("M86", "a passed go-live moved later reopens loads (closure not read)", "M2l",
     rep("           OR EXISTS (SELECT 1 FROM public.tenant_load_window_closures w", "           OR false AND EXISTS (SELECT 1 FROM public.tenant_load_window_closures w")),
    # r5: the latest recorder row decides "set today".
    ("M86b", "every latest recorder row counts as set today (the main branch)", "M2x",
     rep("    SELECT (h.effective_from AT TIME ZONE 'UTC')::date >= v_today\n", "    SELECT true\n")),
    ("M86k", "a go-live recorded yesterday counts as set today (edge one day out)", "M2x1",
     rep("    SELECT (h.effective_from AT TIME ZONE 'UTC')::date >= v_today\n", "    SELECT (h.effective_from AT TIME ZONE 'UTC')::date >= v_today - 1\n")),
    ("M86i", "the oldest recorder row read, not the latest (an earlier date retyped)", "M2y",
     rep("     ORDER BY h.seq DESC\n", "     ORDER BY h.seq ASC\n")),
    ("M86j", "the latest row's value not compared (changed while the recorder was off)", "M2z",
     rep("\n           AND h.new_value = pg_catalog.to_jsonb(OLD.cutover_date)\n      INTO v_set_today", "\n      INTO v_set_today")),
    ("M86c", "a go-live moved on its own day counted as passed (boundary)", "M2o",
     rep("IF OLD.cutover_date IS NOT NULL AND OLD.cutover_date < v_today", "IF OLD.cutover_date IS NOT NULL AND OLD.cutover_date <= v_today")),
    ("M86d", "the closing trigger ORIGIN only (one statement under replica mode)", "M2t",
     rep("ALTER TABLE public.tenants ENABLE ALWAYS TRIGGER b_close_tenant_load_window;", "")),
    ("M86e", "the closing trigger believes typed history", "M2s",
     rep("       AND h.change_source IN ('onboarding', 'trigger')\n     ORDER BY h.seq DESC", "     ORDER BY h.seq DESC")),
    ("M86f", "any user writes a closure", "H5m",
     rep("IF TG_OP <> 'INSERT' OR pg_catalog.pg_trigger_depth() < 2 THEN", "IF TG_OP <> 'INSERT' THEN")),
    ("M86g", "a closure removed or changed", "H5n",
     rep("IF TG_OP <> 'INSERT' OR pg_catalog.pg_trigger_depth() < 2 THEN", "IF TG_OP = 'INSERT' AND pg_catalog.pg_trigger_depth() < 2 THEN")),
    ("M86h", "a go-live older than the recorder never closes", "M2l",
     rep("AND NOT coalesce(v_set_today, false) THEN", "AND NOT coalesce(v_set_today, true) THEN")),
    ("M87", "a breach for new arrears cites nothing", "P4e",
     rep("IF NEW.breach_cause IN ('new_arrears', 'late_payments') AND NOT NEW.is_load", "IF false AND NOT NEW.is_load")),
    ("M87b", "a breach's evidence of spaces", "P4f",
     rep("           AND (NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]') THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('enrollment %s: a breach for new arrears",
         "           AND (NEW.evidence_ref IS NULL) THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('enrollment %s: a breach for new arrears")),
    ("M87c", "a loaded breach must cite evidence", "M2r",
     rep("IF NEW.breach_cause IN ('new_arrears', 'late_payments') AND NOT NEW.is_load", "IF NEW.breach_cause IN ('new_arrears', 'late_payments')")),
    # r4 (Ryan 2026-12-19): missed only if due on or after the recorded day, before the breach.
    ("M88", "an installment due before the plan was recorded counted", "P4h",
     rep(" AND i.due_date >= v_recorded END", " END")),
    ("M88b", "an installment due on the recorded day not counted (boundary)", "P4j",
     rep("i.due_date >= v_recorded END", "i.due_date > v_recorded END")),
    ("M88c", "an installment due today counted as missed today", "P4i",
     rep("ELSE i.due_date < NEW.effective_date AND", "ELSE i.due_date <= NEW.effective_date AND")),
    ("M88e", "an installment due the day before the recorded day counted (boundary)", "P4k",
     rep("i.due_date >= v_recorded END", "i.due_date >= v_recorded - 1 END")),
    ("M88d", "a load's breach held to the live rule", "M2w",
     rep("CASE WHEN NEW.is_load THEN i.due_date <= NEW.effective_date", "CASE WHEN false THEN i.due_date <= NEW.effective_date")),
    ("M89", "a load renewal's superseded event not a load", "M2p",
     rep("format('superseded by renewal %s (v5.4.2-33)', v_e.id), NEW.is_load);", "format('superseded by renewal %s (v5.4.2-33)', v_e.id), false);")),
    ("M89b", "a load renewal's superseded event dated today", "M2q",
     rep("CASE WHEN NEW.is_load THEN LEAST(NEW.effective_date, v_today) ELSE v_today END", "v_today")),
    ("M90", "a load renewal meets the shortening gate", "M2p",
     rep("AND v_type.is_disconnect_protective AND NOT NEW.is_load\n", "AND v_type.is_disconnect_protective\n")),
    ("M91", "an event-terminated successor counted as shorter", "S6u",
     rep("AND v_e.expiry_type = 'calendar' AND v_e.effective_end_date IS NOT NULL", "AND v_e.effective_end_date IS NOT NULL")),
    ("M92", "a renewal across customers (replica mode)", "S6x",
     rep("           OR v_p.customer_id IS DISTINCT FROM v_e.customer_id\n", "")),
    ("M93", "a renewal across utilities (replica mode)", "S6y",
     rep("           OR v_p.tenant_id IS DISTINCT FROM v_e.tenant_id\n", "")),
    ("M94", "the shortening gate on an ended predecessor", "S6v",
     rep("IF v_p.status = 'active' AND v_type.is_disconnect_protective AND NOT NEW.is_load", "IF v_type.is_disconnect_protective AND NOT NEW.is_load")),
    ("M95", "the shortening gate on a type that protects nothing", "S6w",
     rep("IF v_p.status = 'active' AND v_type.is_disconnect_protective AND NOT NEW.is_load", "IF v_p.status = 'active' AND NOT NEW.is_load")),
    # ---- the invariant
    ("M67", "a guard switched to ORIGIN only", "APPLY:a v5.4.2-33 trigger",
     tail("ALTER TABLE public.customer_program_enrollment_events ENABLE TRIGGER a_enforce_enrollment_event;")),
    ("M68", "a grant added on terms", "APPLY:grants or row security",
     tail("GRANT DELETE ON public.payment_plan_terms TO tally_core;")),
    ("M69", "a trigger added to the enrollments", "APPLY:a v5.4.2-33 trigger",
     tail("CREATE TRIGGER zz_extra BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();")),
    # r2 item 10 (Codex S3, Opus S3, Fable S5).
    ("M81", "a column grant on events", "APPLY:column",
     tail("GRANT UPDATE (reason) ON public.customer_program_enrollment_events TO tally_core;")),
    ("M82", "NOT NULL dropped from a plan's current-bills rule", "APPLY:column",
     tail("ALTER TABLE public.payment_plan_terms ALTER COLUMN current_bills_required DROP NOT NULL;")),
    ("M83", "an update granted on program_types", "APPLY:grants or row security",
     tail("GRANT UPDATE ON public.program_types TO tally_app;")),
    ("M96", "NOT NULL dropped from the enrollments' expiry type", "APPLY:column",
     tail("ALTER TABLE public.customer_program_enrollments ALTER COLUMN expiry_type DROP NOT NULL;")),
    ("M97", "a unique index added on events", "APPLY:index on customer_program_enrollment_events",
     tail("CREATE UNIQUE INDEX m33_x ON public.customer_program_enrollment_events (enrollment_id, id);")),
    ("M98", "the go-live history recorder switched to ORIGIN only", "APPLY:a v5.4.2-33 trigger",
     tail("ALTER TABLE public.tenants ENABLE TRIGGER trg_record_tenant_configuration_change;")),
    ("M99", "the load window's closing trigger switched to ORIGIN only", "APPLY:a v5.4.2-33 trigger",
     tail("ALTER TABLE public.tenants ENABLE TRIGGER b_close_tenant_load_window;")),
    ("M99b", "the go-live history's add-only trigger dropped", "APPLY:a v5.4.2-33 trigger",
     tail("DROP TRIGGER enforce_tenant_configuration_history_immutable ON public.tenant_configuration_history;")),
    ("M100", "-12's go-live rule on tenants switched to ORIGIN only", "APPLY:a v5.4.2-33 trigger",
     tail("ALTER TABLE public.tenants ENABLE TRIGGER a_enforce_tenant_cutover_date;")),
    ("M84", "the expiry-type check dropped", "APPLY:a v5.4.2-33 constraint",
     tail("ALTER TABLE public.customer_program_enrollments DROP CONSTRAINT customer_program_enrollments_expiry_type_check;")),
]

def sh(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, input=inp, capture_output=True, text=True)


def sh_ordered(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    """stdout and stderr in one stream, in the order written."""
    return subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def runner(check: str) -> tuple[list[str], str | None, str]:
    """The command, its input, and the check's bare name."""
    if re.fullmatch(r"ER\d+[a-z]?", check):
        return ["bash", str(HERE / "races/enrollments-33.sh"), DB], None, check
    # A mutation that loops must report, not hang: a timeout is a MISS (ERROR before the named FAIL).
    return ["docker", "exec", "-i", "-e", "PGOPTIONS=-c statement_timeout=300s", "tally-pg", "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-q", "-o", "/dev/null", "-f", "-"], \
        (HERE / "battery-33.sql").read_text(), check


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
    # r5 (Codex r4 S1): the race script's producers, fed literal psql outputs.
    r = sh_ordered(["bash", str(HERE / "races/enrollments-33.sh"), "--selftest"])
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
            # r2: -33's guard invariant pins every function body and would
            # refuse every behavioural mutation at apply. Such a mutation drops
            # that one call; the battery's R11a still runs it, after the named
            # checks, so a mutation only the invariant catches is missed.
            if not check.startswith("APPLY"):
                patched = patched.replace("    PERFORM public.assert_enrollment_guard_invariants();\n", "", 1)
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
