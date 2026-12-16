#!/usr/bin/env python3
"""v5.4.2-26 — prove the -26 checks CATCH drift, not merely pass.

Each mutation alters a copy of the patch, applies it (strict: search_path ''
and function-body checking on) to a fresh clone of a base that has -25 and
not -26 (M26_BASE, default ci_pre26 — tests/ci.sh leaves it), with TEMP
revoked, and runs the script that owns the named check:

  battery check (V C A E F H T U W X Y S) battery-26.sql
  CR1-CR19                             races/collections-26.sh
  APPLY:<phrase>                       the patch itself must refuse, with that phrase

CAUGHT only when the FIRST failure printed is the named check's (the -21
rule). A mutation an EARLIER check catches is reported as missed: its named
check is wrong, or a guard is redundant — fix the name or remove the
duplicate, never loosen the rule.

    python3 tests/v5.4.2-26/mutations-26.py [--anchors] [M01 M12 ...]
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[2]
PATCH = Path(os.environ.get("PATCH26") or ROOT / "sql/v5.4.2-26-collections-decisions.sql")
HERE = ROOT / "tests/v5.4.2-26"
BASE = os.environ.get("M26_BASE", "ci_pre26")
DB = "m26"


def rep(old: str, new: str) -> Callable[[str], str]:
    def m(s: str) -> str:
        assert s.count(old) == 1, f"mutation anchor not unique/found ({s.count(old)}): {old[:90]!r}"
        return s.replace(old, new, 1)
    return m


def tail(sql: str) -> Callable[[str], str]:
    """Append statements just before the patch's own invariant run."""
    return rep("DO $$ BEGIN\n    PERFORM public.assert_collections_guard_invariants();",
               sql + "\nDO $$ BEGIN\n    PERFORM public.assert_collections_guard_invariants();")


R5_BODY = "    SELECT coalesce(-sum(t.amount), 0)\n      FROM public.account_ledger l\n      CROSS JOIN LATERAL unnest(public.ledger_tree_ids(l.id)) AS u(id)\n      JOIN public.account_ledger t ON t.id = u.id\n     WHERE l.transaction_type = 'late_fee' AND l.reference_type = 'adhoc_charge' AND l.reference_id = p_charge_id\n       AND l.reverses_ledger_entry_id IS NULL\n       AND t.transaction_type IN ('write_off', 'write_off_recovery')\n"

# Anchors that occur more than once carry the message line that follows them.
MUTATIONS = [
    # ---- C3: the decision's subject and facts
    ("M01", "a notice without its location", "C3a1",
     rep("       OR (NEW.act = 'notice' AND NEW.location_id IS NULL)\n", "")),
    ("M02", "a late fee with a location", "C3a2",
     rep("(NEW.location_id IS NOT NULL OR NEW.meter_id IS NOT NULL))", "(NEW.meter_id IS NOT NULL))")),
    ("M03", "a referral with a meter", "C3a6",
     rep("(NEW.location_id IS NOT NULL OR NEW.meter_id IS NOT NULL))", "(NEW.location_id IS NOT NULL))")),
    ("M04", "a disconnect decision with a bill", "C3a3",
     rep("       OR (NOT v_bill_act AND NEW.invoice_id IS NOT NULL)\n", "")),
    ("M05", "a bill act without its bill", "C3a4",
     rep("    IF (v_bill_act AND NEW.invoice_id IS NULL)\n", "    IF false\n")),
    ("M06", "a disconnect decision without its location", "C3a5",
     rep("       OR (NOT v_bill_act AND NEW.location_id IS NULL) THEN", "       THEN")),
    ("M07", "a decision on a draft bill", "C3b1",
     rep("        IF FOUND AND (NOT public.is_invoice_issued(v_status) OR v_status = 'void') THEN", "        IF FOUND AND v_status = 'void' THEN")),
    ("M08", "a disconnect at another customer's location", "C3c",
     rep("        IF v_found AND v_loc_cust IS DISTINCT FROM NEW.customer_id THEN", "        IF false THEN")),
    ("M09", "a notice threatening a location not the bill's", "C3d1",
     rep("        IF NEW.act = 'notice' AND v_bill_loc <> NEW.location_id THEN", "        IF false THEN")),
    ("M10", "a meter not deployed at the location", "C3e1",
     rep("    IF NEW.meter_id IS NOT NULL AND NOT EXISTS (\n           SELECT 1 FROM public.meter_deployments m\n            WHERE m.meter_id = NEW.meter_id AND m.location_id = NEW.location_id",
         "    IF false AND NOT EXISTS (\n           SELECT 1 FROM public.meter_deployments m\n            WHERE m.meter_id = NEW.meter_id AND m.location_id = NEW.location_id")),
    ("M11", "a meter counted on its removal day (boundary)", "C3e3",
     rep("            WHERE m.meter_id = NEW.meter_id AND m.location_id = NEW.location_id\n              AND daterange(m.install_date, m.removal_date, '[)') @> NEW.evaluation_date) THEN",
         "            WHERE m.meter_id = NEW.meter_id AND m.location_id = NEW.location_id\n              AND daterange(m.install_date, m.removal_date, '[]') @> NEW.evaluation_date) THEN")),
    # ---- C3f-C3j: the outcome
    ("M12", "eligible with a condition", "C3f1",
     rep("    IF (NEW.outcome = 'eligible' AND (cardinality(v_all) > 0 OR NEW.governing_condition IS NOT NULL",
         "    IF (NEW.outcome = 'eligible' AND (NEW.governing_condition IS NOT NULL")),
    ("M13", "eligible crediting a condition", "C3f15",
     rep("    IF (NEW.outcome = 'eligible' AND (cardinality(v_all) > 0 OR NEW.governing_condition IS NOT NULL",
         "    IF (NEW.outcome = 'eligible' AND (cardinality(v_all) > 0")),
    ("M14", "eligible with no last day", "C3f3",
     rep("                                      OR NEW.valid_until IS NULL OR NEW.valid_until < NEW.evaluation_date))",
         "                                      OR NEW.valid_until < NEW.evaluation_date))")),
    ("M15", "eligible until before its evaluation", "C3f4",
     rep("                                      OR NEW.valid_until IS NULL OR NEW.valid_until < NEW.evaluation_date))",
         "                                      OR NEW.valid_until IS NULL))")),
    ("M16", "eligible until its own day is refused (boundary)", "C3f5",
     rep("                                      OR NEW.valid_until IS NULL OR NEW.valid_until < NEW.evaluation_date))",
         "                                      OR NEW.valid_until IS NULL OR NEW.valid_until <= NEW.evaluation_date))")),
    ("M18", "blocked with a last day", "C3f9",
     rep("       OR (NEW.outcome = 'blocked' AND (NEW.valid_until IS NOT NULL\n                                        OR NOT coalesce",
         "       OR (NEW.outcome = 'blocked' AND (false\n                                        OR NOT coalesce")),
    ("M19", "blocked crediting a condition not active (an empty block is the first to pass)", "C3f6",
     rep("                                        OR NOT coalesce(NEW.governing_condition = ANY (NEW.active_conditions), false)))",
         "                                        ))")),
    ("M20", "blocked crediting nothing", "C3f8",
     rep("NOT coalesce(NEW.governing_condition = ANY (NEW.active_conditions), false)))",
         "NOT coalesce(NEW.governing_condition = ANY (NEW.active_conditions), true)))")),
    ("M21", "unevaluable with an active condition", "C3f10",
     rep("       OR (NEW.outcome = 'unevaluable' AND (cardinality(NEW.active_conditions) > 0 OR cardinality(NEW.unevaluable_conditions) = 0",
         "       OR (NEW.outcome = 'unevaluable' AND (cardinality(NEW.unevaluable_conditions) = 0")),
    ("M22", "unevaluable with nothing unevaluable", "C3f11",
     rep("       OR (NEW.outcome = 'unevaluable' AND (cardinality(NEW.active_conditions) > 0 OR cardinality(NEW.unevaluable_conditions) = 0",
         "       OR (NEW.outcome = 'unevaluable' AND (cardinality(NEW.active_conditions) > 0")),
    ("M23", "unevaluable crediting a condition", "C3f12",
     rep("                                            OR NEW.governing_condition IS NOT NULL OR NEW.valid_until IS NOT NULL)) THEN",
         "                                            OR NEW.valid_until IS NOT NULL)) THEN")),
    ("M24", "unevaluable with a last day", "C3f16",
     rep("                                            OR NEW.governing_condition IS NOT NULL OR NEW.valid_until IS NOT NULL)) THEN",
         "                                            OR NEW.governing_condition IS NOT NULL)) THEN")),
    ("M25", "a condition outside the vocabulary", "C3g1",
     rep("     WHERE NOT EXISTS (SELECT 1 FROM public.collections_conditions k WHERE k.condition_code = c);", "     WHERE false;")),
    ("M26", "an active condition named twice", "C3g2",
     rep("       OR cardinality(NEW.active_conditions) <> (SELECT count(DISTINCT c) FROM unnest(NEW.active_conditions) c)\n", "")),
    ("M27", "an unevaluable condition named twice", "C3g4",
     rep("       OR cardinality(NEW.unevaluable_conditions) <> (SELECT count(DISTINCT c) FROM unnest(NEW.unevaluable_conditions) c) THEN",
         "       THEN")),
    ("M28", "an execute decision holding past its day", "C3h1",
     rep("    IF NEW.act = 'disconnect_execute' AND NEW.outcome = 'eligible' AND NEW.valid_until <> NEW.evaluation_date THEN", "    IF false THEN")),
    ("M29", "a decision for tomorrow", "C3j1",
     rep("    IF NEW.evaluation_date > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN", "    IF false THEN")),
    ("M30", "a decision for today is refused (boundary)", "C3j2",
     rep("    IF NEW.evaluation_date > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN", "    IF NEW.evaluation_date >= (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN")),
    # ---- C4, C5: one live decision; idempotent
    ("M31", "a second first decision", "C4a1",
     rep("    IF (NEW.supersedes_id IS NULL AND live.id IS NOT NULL)\n", "    IF false\n")),
    ("M32", "a successor of a decision not live", "C4a2",
     rep("       OR (NEW.supersedes_id IS NOT NULL AND live.id IS DISTINCT FROM NEW.supersedes_id) THEN", "       THEN")),
    ("M33", "a successor evaluated earlier", "C4b",
     rep("    IF live.id IS NOT NULL AND NEW.evaluation_date < live.evaluation_date THEN", "    IF false THEN")),
    ("M34", "a successor on the same date is refused (boundary)", "C4",
     rep("    IF live.id IS NOT NULL AND NEW.evaluation_date < live.evaluation_date THEN", "    IF live.id IS NOT NULL AND NEW.evaluation_date <= live.evaluation_date THEN")),
    ("M35", "a re-run on the same facts", "C5a",
     rep("    IF live.id IS NOT NULL AND NEW.evaluation_date = live.evaluation_date AND NEW.inputs_fingerprint = live.inputs_fingerprint THEN", "    IF false THEN")),
    ("M36", "the same facts on a new date are refused", "C5c",
     rep("    IF live.id IS NOT NULL AND NEW.evaluation_date = live.evaluation_date AND NEW.inputs_fingerprint = live.inputs_fingerprint THEN",
         "    IF live.id IS NOT NULL AND NEW.inputs_fingerprint = live.inputs_fingerprint THEN")),
    ("M37", "a decision takes no subject lock", "CR1",
     rep("    PERFORM public.collections_subject_lock(NEW.tenant_id, NEW.act, NEW.customer_id, NEW.invoice_id, NEW.location_id, NEW.meter_id, 'a collections decision');\n", "")),
    ("M38", "the live decision ignores the bill", "A0",
     rep("       AND d.invoice_id IS NOT DISTINCT FROM p_invoice_id AND d.location_id IS NOT DISTINCT FROM p_location_id\n",
         "       AND d.location_id IS NOT DISTINCT FROM p_location_id\n")),
    ("M39", "the live decision ignores the location", "A0",
     rep("       AND d.invoice_id IS NOT DISTINCT FROM p_invoice_id AND d.location_id IS NOT DISTINCT FROM p_location_id\n",
         "       AND d.invoice_id IS NOT DISTINCT FROM p_invoice_id\n")),
    ("M40", "the live decision ignores the meter", "A0",
     rep("       AND d.meter_id IS NOT DISTINCT FROM p_meter_id\n     ORDER BY d.record_seq DESC LIMIT 1", "     ORDER BY d.record_seq DESC LIMIT 1")),
    ("M41", "the live decision ignores the act", "A0",
     rep("     WHERE d.tenant_id = p_tenant_id AND d.act = p_act AND d.customer_id = p_customer_id\n", "     WHERE d.tenant_id = p_tenant_id AND d.customer_id = p_customer_id\n")),
    ("M42", "the live decision is the earliest", "C4a3",
     rep("     ORDER BY d.record_seq DESC LIMIT 1\n$$;", "     ORDER BY d.record_seq LIMIT 1\n$$;")),
    ("M43", "a decision's author not stamped", "C0b",
     rep("    NEW.recorded_txid := txid_current();\n    NEW.record_seq    := nextval('public.collections_record_seq');\n    BEGIN\n        NEW.created_by := NULLIF(current_setting('app.user_id', true), '')::uuid;",
         "    NEW.recorded_txid := txid_current();\n    NEW.record_seq    := nextval('public.collections_record_seq');\n    BEGIN\n        NEW.created_by := NULL;")),
    ("M44", "a decision's transaction not stamped", "C0b",
     rep("    NEW.recorded_txid := txid_current();\n", "")),
    # ---- C7: the act check
    ("M45", "an act citing another act's decision", "A2a",
     rep("    IF d.act <> p_act THEN", "    IF false THEN")),
    ("M46", "an act citing a blocked decision", "A3a",
     rep("    IF d.outcome <> 'eligible' THEN", "    IF false THEN")),
    ("M47", "an act citing a superseded decision", "A4a",
     rep("    IF p_live AND EXISTS (SELECT 1 FROM public.collections_decisions s WHERE s.supersedes_id = d.id AND (p_at IS NULL OR s.created_at <= p_at)) THEN", "    IF false THEN")),
    ("M48", "a bill act citing another bill's decision", "A5a",
     rep("        IF p_invoice_id IS DISTINCT FROM d.invoice_id THEN", "        IF false THEN")),
    ("M49", "a disconnect act at another location", "A5e",
     rep("        IF p_location_id IS DISTINCT FROM d.location_id OR (d.meter_id IS NOT NULL AND p_meter_id IS DISTINCT FROM d.meter_id) THEN",
         "        IF (d.meter_id IS NOT NULL AND p_meter_id IS DISTINCT FROM d.meter_id) THEN")),
    ("M50", "a disconnect act with another meter", "A5f",
     rep("        IF p_location_id IS DISTINCT FROM d.location_id OR (d.meter_id IS NOT NULL AND p_meter_id IS DISTINCT FROM d.meter_id) THEN",
         "        IF p_location_id IS DISTINCT FROM d.location_id THEN")),
    ("M51", "an act after its decision's window", "A6a",
     rep("    IF p_on < d.evaluation_date OR p_on > d.valid_until THEN", "    IF p_on < d.evaluation_date THEN")),
    ("M52", "an act before its decision's window", "A6b",
     rep("    IF p_on < d.evaluation_date OR p_on > d.valid_until THEN", "    IF p_on > d.valid_until THEN")),
    ("M53", "an act on its decision's last day is refused (boundary)", "A6c",
     rep("    IF p_on < d.evaluation_date OR p_on > d.valid_until THEN", "    IF p_on < d.evaluation_date OR p_on >= d.valid_until THEN")),
    ("M54", "an act on its decision's first day is refused (boundary; the first such act is A5g's order)", "A5g",
     rep("    IF p_on < d.evaluation_date OR p_on > d.valid_until THEN", "    IF p_on <= d.evaluation_date OR p_on > d.valid_until THEN")),
    ("M55", "an act takes no subject lock", "CR2",
     rep("    PERFORM public.collections_subject_lock(d.tenant_id, d.act, d.customer_id, d.invoice_id, d.location_id, d.meter_id, p_what);\n", "")),
    ("M56", "the subject lock is not pinned to READ COMMITTED", "CR7",
     rep("    IF current_setting('transaction_isolation') <> 'read committed' THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s runs only under READ COMMITTED: the subject''s lock",
         "    IF false THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s runs only under READ COMMITTED: the subject''s lock")),
    # ---- dunning events
    ("M57", "a gated step with no decision", "A1a",
     rep("    IF (v_act IS NULL) <> (NEW.collections_decision_id IS NULL) THEN", "    IF false THEN")),
    ("M58", "a log line must cite the live decision", "A8b",
     rep("(NEW.event_date AT TIME ZONE 'UTC')::date, NOT v_log, 'dunning event ' || NEW.event_type, NULL);",
         "(NEW.event_date AT TIME ZONE 'UTC')::date, true, 'dunning event ' || NEW.event_type, NULL);")),
    ("M59", "a late fee logged with no charge", "A8a",
     rep("              AND NOT EXISTS (SELECT 1 FROM public.adhoc_charges c WHERE c.collections_decision_id = d.id AND c.status NOT IN ('void', 'waived', 'void_pending_rebill')))", "              AND false)")),
    ("M60", "a shutoff scheduled with no order", "A8d",
     rep("              AND NOT EXISTS (SELECT 1 FROM public.service_orders o WHERE o.collections_decision_id = d.id))", "              AND false)")),
    ("M61", "a disconnection logged with no executed visit", "A8g",
     rep("              AND NOT EXISTS (SELECT 1 FROM public.service_order_field_visits v WHERE v.collections_decision_id = d.id)) THEN", "              AND false) THEN")),
    ("M62", "the bill's row is not the stage's lock", "CR6b",
     rep("    SELECT i.status INTO v_status FROM public.invoices i WHERE i.id = NEW.invoice_id FOR NO KEY UPDATE;\n",
         "    SELECT i.status INTO v_status FROM public.invoices i WHERE i.id = NEW.invoice_id;\n")),
    ("M63", "a step that moves nothing names a stage", "E2b3",
     rep("        IF NEW.new_stage IS NOT NULL OR NEW.previous_stage IS NOT NULL THEN", "        IF false THEN")),
    ("M64", "a caller's new stage that disagrees", "E2b1",
     rep("        IF NEW.new_stage IS DISTINCT FROM v_new AND NEW.new_stage IS NOT NULL\n           OR NEW.previous_stage", "        IF false\n           OR NEW.previous_stage")),
    ("M65", "a caller's previous stage that disagrees", "E2b2",
     rep("           OR NEW.previous_stage IS DISTINCT FROM v_prev AND NEW.previous_stage IS NOT NULL THEN", "           THEN")),
    ("M66", "the previous stage is the caller's", "A6d",
     rep("        NEW.previous_stage := v_prev;\n", "")),
    ("M67", "the stage mapping moves a broken plan", "E2-5",
     rep("WHEN 'resolved' THEN 'resolved' END AS target,", "WHEN 'resolved' THEN 'resolved' WHEN 'payment_plan_broken' THEN 'reminder_sent' END AS target,")),
    ("M68", "the bill is not moved", "A6d",
     rep("CREATE TRIGGER z_dunning_move_stage AFTER INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION public.dunning_move_stage();\n"
         "ALTER TABLE public.dunning_events ENABLE ALWAYS TRIGGER z_dunning_move_stage;\n", "")),
    ("M69", "the stage written directly", "E2a1",
     rep("            OR (TG_OP = 'UPDATE' AND NEW.dunning_stage IS DISTINCT FROM OLD.dunning_stage)) THEN", "            ) THEN")),
    ("M70", "a bill born past current", "E2a2",
     rep("       AND ((TG_OP = 'INSERT' AND NEW.dunning_stage IS DISTINCT FROM 'current')\n            OR", "       AND (false\n            OR")),
    ("M71", "the stage fence counts the move as direct", "A6c",
     rep("    IF pg_trigger_depth() < 2\n       AND ((TG_OP = 'INSERT' AND NEW.dunning_stage", "    IF pg_trigger_depth() < 3\n       AND ((TG_OP = 'INSERT' AND NEW.dunning_stage")),
    ("M73", "a dunning event's bill bound by a single column", "E1a",
     rep("    ADD CONSTRAINT dunning_events_invoice_id_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES public.invoices (id, tenant_id, customer_id),",
         "    ADD CONSTRAINT dunning_events_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES public.invoices (id),")),
    ("M74", "a dunning event's decision not bound to its customer", "A5b",
     rep("    ADD CONSTRAINT dunning_events_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id)\n        REFERENCES public.collections_decisions (id, tenant_id, customer_id);",
         "    ADD CONSTRAINT dunning_events_decision_fkey FOREIGN KEY (collections_decision_id) REFERENCES public.collections_decisions (id);")),
    ("M75", "two steps on one decision", "A7a",
     rep("CREATE UNIQUE INDEX dunning_events_one_per_decision ON public.dunning_events (collections_decision_id, invoice_id) WHERE collections_decision_id IS NOT NULL;\n", "")),
    # ---- late-fee charges
    ("M76", "a late fee with no decision", "A1c",
     rep("    IF (NEW.charge_type IN ('late_fee', 'penalty')) <> (NEW.collections_decision_id IS NOT NULL) THEN", "    IF false THEN")),
    ("M77", "a late fee may cite a superseded decision", "A4c",
     rep("NEW.effective_date, true, 'late-fee charge ' || NEW.charge_number, NULL);", "NEW.effective_date, false, 'late-fee charge ' || NEW.charge_number, NULL);")),
    ("M78", "a late fee's decision cleared", "A9a",
     rep("        IF NEW.collections_decision_id IS DISTINCT FROM OLD.collections_decision_id\n           OR", "        IF false\n           OR")),
    ("M79", "a late fee moved to another bill", "A9b",
     rep("           OR (OLD.collections_decision_id IS NOT NULL AND NEW.triggered_by_invoice_id IS DISTINCT FROM OLD.triggered_by_invoice_id)\n", "\n")),
    ("M80", "any charge's bill frozen", "A9c",
     rep("           OR (OLD.collections_decision_id IS NOT NULL AND NEW.triggered_by_invoice_id IS DISTINCT FROM OLD.triggered_by_invoice_id)\n",
         "           OR (NEW.triggered_by_invoice_id IS DISTINCT FROM OLD.triggered_by_invoice_id)\n")),
    ("M81", "two late fees on one decision", "A7b",
     rep("CREATE UNIQUE INDEX adhoc_charges_one_per_decision ON public.adhoc_charges (collections_decision_id) WHERE collections_decision_id IS NOT NULL;\n", "")),
    # ---- disconnect orders
    ("M82", "a disconnect order with no decision", "A1f",
     rep("        IF (NEW.order_type = 'disconnect') <> (NEW.collections_decision_id IS NOT NULL) THEN", "        IF false THEN")),
    ("M83", "a disconnect order born completed", "F4e",
     rep("            IF NEW.status = 'completed' THEN", "            IF false THEN")),
    ("M84", "an order may cite a superseded decision", "A4d",
     rep("(pg_catalog.now() AT TIME ZONE 'UTC')::date, true, 'disconnect order ' || NEW.order_number, NULL);",
         "(pg_catalog.now() AT TIME ZONE 'UTC')::date, false, 'disconnect order ' || NEW.order_number, NULL);")),
    ("M85", "an order's decision re-pointed", "F4a4",
     rep("    IF NEW.collections_decision_id IS DISTINCT FROM OLD.collections_decision_id\n       OR ((OLD.order_type", "    IF false\n       OR ((OLD.order_type")),
    ("M86", "a disconnect order's meter changed", "F4a1",
     rep("           AND (NEW.order_type, NEW.customer_id, NEW.location_id, NEW.meter_id, NEW.tenant_id, NEW.created_at)\n               IS DISTINCT FROM (OLD.order_type, OLD.customer_id, OLD.location_id, OLD.meter_id, OLD.tenant_id, OLD.created_at)) THEN",
         "           AND (NEW.order_type, NEW.customer_id, NEW.location_id, NEW.tenant_id, NEW.created_at)\n               IS DISTINCT FROM (OLD.order_type, OLD.customer_id, OLD.location_id, OLD.tenant_id, OLD.created_at)) THEN")),
    ("M87", "an order turned into a disconnect", "F4a3",
     rep("       OR ((OLD.order_type = 'disconnect' OR NEW.order_type = 'disconnect')", "       OR ((OLD.order_type = 'disconnect')")),
    ("M88", "a completed disconnect reopened", "F4c",
     rep("        IF OLD.status = 'completed' THEN", "        IF false THEN")),
    ("M89", "an executed order cancelled", "F4d1",
     rep("        IF v_executed AND NEW.status <> 'completed' THEN", "        IF false THEN")),
    ("M90", "a disconnect completed with no execution", "F4b",
     rep("        IF NOT v_executed AND NEW.status = 'completed' THEN", "        IF false THEN")),
    ("M91", "two orders on one decision", "A7c",
     rep("CREATE UNIQUE INDEX service_orders_one_per_decision ON public.service_orders (collections_decision_id) WHERE collections_decision_id IS NOT NULL;\n", "")),
    ("M92", "an order's decision not bound to its customer", "A5g",
     rep("    ADD CONSTRAINT service_orders_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id)\n        REFERENCES public.collections_decisions (id, tenant_id, customer_id);",
         "    ADD CONSTRAINT service_orders_decision_fkey FOREIGN KEY (collections_decision_id) REFERENCES public.collections_decisions (id);")),
    # ---- field visits
    ("M93", "a visit for another tenant answers not found", "H2",
     rep("    PERFORM public.collections_tenant_check('service_order_field_visits', NEW.tenant_id);\n", "")),
    ("M94", "a visit to an order that is not a disconnect", "F1a",
     rep("    IF o.order_type <> 'disconnect' THEN", "    IF false THEN")),
    ("M95", "an execution with no decision", "F2a1",
     rep("        IF NEW.collections_decision_id IS NULL THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('field visit: an execution",
         "        IF false THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('field visit: an execution")),
    ("M96", "an execution's decision for another location", "F2a5",
     rep("        d := public.collections_act_check(NEW.collections_decision_id, 'disconnect_execute', NULL, o.location_id, o.meter_id,",
         "        d := public.collections_act_check(NEW.collections_decision_id, 'disconnect_execute', NULL, NULL, o.meter_id,")),
    ("M97", "a visit to a closed order", "F1n",
     rep("    IF o.status IN ('completed', 'cancelled', 'superseded') THEN", "    IF false THEN")),
    ("M98", "a visit takes no lock on its order", "CR8",
     rep("    SELECT * INTO o FROM public.service_orders x WHERE x.id = NEW.service_order_id FOR SHARE;\n", "")),
    ("M99", "no meter expected from the deployments", "F2g",
     rep("        v_meter := CASE WHEN cardinality(v_ids) = 1 THEN v_ids[1] END;", "        v_meter := NULL;")),
    ("M100", "one of several deployed meters expected", "F1m",
     rep("        v_meter := CASE WHEN cardinality(v_ids) = 1 THEN v_ids[1] END;", "        v_meter := v_ids[1];")),
    ("M101", "a drifted meter matches", "F1j",
     rep("    NEW.matched := coalesce(v_meter IS NOT NULL\n                            AND EXISTS (SELECT 1 FROM public.meter_deployments m\n                                         WHERE m.meter_id = v_meter AND m.location_id = o.location_id\n                                           AND daterange(m.install_date, m.removal_date, '[)') @> v_on)\n",
         "    NEW.matched := coalesce(v_meter IS NOT NULL\n")),
    ("M102", "the serial compared as typed", "F1b",
     rep("                            AND upper(btrim(NEW.captured_meter_serial)) = upper(btrim(NEW.expected_meter_serial))",
         "                            AND NEW.captured_meter_serial = NEW.expected_meter_serial")),
    ("M103", "the service point not compared", "F1p",
     rep("\n                            AND upper(btrim(NEW.captured_location_number)) = upper(btrim(NEW.expected_location_number)), false);", ", false);")),
    ("M104", "a caller's match kept", "F1g",
     rep("    NEW.matched := coalesce(v_meter IS NOT NULL", "    NEW.matched := NEW.matched OR coalesce(v_meter IS NOT NULL")),
    ("M105", "a blank evidence reference", "F1e",
     rep("    IF EXISTS (SELECT 1 FROM unnest(NEW.evidence_refs) r WHERE r IS NULL OR r !~ '[[:alnum:]]') THEN", "    IF false THEN")),
    ("M106", "an execution with nothing captured", "F2a6",
     rep("        IF NOT coalesce(NEW.captured_meter_serial ~ '[[:alnum:]]' AND NEW.captured_location_number ~ '[[:alnum:]]', false) THEN", "        IF false THEN")),
    ("M107", "an execution on a mismatch without approval", "F2b",
     rep("            IF NEW.mismatch_approval_id IS NULL THEN", "            IF false THEN")),
    ("M108", "a mismatch approval of the wrong kind", "F3g",
     rep("            IF NOT FOUND OR a.service_order_id <> o.id OR a.kind <> 'meter_mismatch' THEN", "            IF NOT FOUND OR a.service_order_id <> o.id THEN")),
    ("M109", "an execution capturing other values than approved", "F3e",
     rep("            IF upper(btrim(av.captured_meter_serial)) IS DISTINCT FROM upper(btrim(NEW.captured_meter_serial))\n", "            IF false\n")),
    ("M110", "an execution with no evidence and no approval", "F2c",
     rep("            IF NEW.no_evidence_approval_id IS NULL THEN", "            IF false THEN")),
    ("M111", "a no-evidence approval of another order", "F3f",
     rep("            IF NOT FOUND OR a.service_order_id <> o.id OR a.kind <> 'no_evidence' THEN", "            IF NOT FOUND OR a.kind <> 'no_evidence' THEN")),
    ("M112", "a visit's author not stamped", "F1b",
     rep("    NEW.record_seq := nextval('public.collections_record_seq');\n    BEGIN\n        NEW.created_by := NULLIF(current_setting('app.user_id', true), '')::uuid;",
         "    NEW.record_seq := nextval('public.collections_record_seq');\n    BEGIN\n        NEW.created_by := NULL;")),
    ("M113", "an abort may cite a decision", "F1c3",
     rep("               AND (outcome = 'executed' OR (collections_decision_id IS NULL AND mismatch_approval_id IS NULL AND no_evidence_approval_id IS NULL)))",
         "               )")),
    ("M114", "two executions on one decision", "F2d",
     rep("CREATE UNIQUE INDEX service_order_field_visits_one_per_decision ON public.service_order_field_visits (collections_decision_id) WHERE collections_decision_id IS NOT NULL;\n", "")),
    ("M115", "two executions of one order", "F2f",
     rep("CREATE UNIQUE INDEX service_order_field_visits_one_executed ON public.service_order_field_visits (service_order_id) WHERE outcome = 'executed';\n", "")),
    # ---- approvals
    ("M116", "an operator approves", "F3a",
     rep("    IF NOT EXISTS (SELECT 1 FROM public.users u WHERE u.id = v_user AND u.tenant_id = NEW.tenant_id AND u.role = 'tenant_admin' AND u.is_active) THEN", "    IF false THEN")),
    ("M117", "an approval for an order that is not a disconnect", "F3b6",
     rep("    IF FOUND AND o.order_type <> 'disconnect' THEN", "    IF false THEN")),
    ("M118", "a mismatch approval naming no visit", "F3b1",
     rep("        IF NOT FOUND OR v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.outcome <> 'aborted' OR v.matched",
         "        IF FOUND AND (v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.outcome <> 'aborted' OR v.matched)")),
    ("M119", "a mismatch approval naming another order's visit", "F3b4",
     rep("        IF NOT FOUND OR v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.outcome <> 'aborted' OR v.matched",
         "        IF NOT FOUND OR v.outcome <> 'aborted' OR v.matched")),
    ("M120", "a mismatch approval naming an execution", "F3b8",
     rep("        IF NOT FOUND OR v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.outcome <> 'aborted' OR v.matched",
         "        IF NOT FOUND OR v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.matched")),
    ("M121", "a mismatch approval naming a matched visit", "F3b2",
     rep("        IF NOT FOUND OR v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.outcome <> 'aborted' OR v.matched",
         "        IF NOT FOUND OR v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.outcome <> 'aborted'")),
    ("M122", "a mismatch approval with no evidence", "F3b3",
     rep("           OR NOT coalesce(NEW.evidence_ref ~ '[[:alnum:]]', false) THEN", "           THEN")),
    ("M123", "a no-evidence approval naming a visit", "F3b5",
     rep("    ELSIF NEW.visit_id IS NOT NULL THEN", "    ELSIF false THEN")),
    ("M124", "the approver is the caller's", "F3c",
     rep("    NEW.approved_by := v_user;\n", "    NEW.approved_by := coalesce(NEW.approved_by, v_user);\n")),
    # ---- do_not_disconnect
    ("M125", "do_not_disconnect written directly", "E4a",
     rep("            OR (TG_OP = 'UPDATE' AND NEW.do_not_disconnect IS DISTINCT FROM OLD.do_not_disconnect)) THEN", "            ) THEN")),
    ("M126", "a customer born protected", "E4b",
     rep("       AND ((TG_OP = 'INSERT' AND NEW.do_not_disconnect)\n", "       AND (false\n")),
    ("M127", "the fence counts the enrollment trigger as direct", "E4c",
     rep("    IF pg_trigger_depth() < 2\n       AND ((TG_OP = 'INSERT' AND NEW.do_not_disconnect)", "    IF pg_trigger_depth() < 3\n       AND ((TG_OP = 'INSERT' AND NEW.do_not_disconnect)")),
    ("M129", "the application may edit a decision", "V4",
     tail("GRANT UPDATE ON public.collections_decisions TO tally_app;")),
    ("M130", "a decision's bill bound without its customer", "C3b2",
     rep("    CONSTRAINT collections_decisions_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES public.invoices (id, tenant_id, customer_id),",
         "    CONSTRAINT collections_decisions_invoice_fkey FOREIGN KEY (invoice_id, tenant_id) REFERENCES public.invoices (id, tenant_id),")),
    # ---- r2: round 1's findings
    ("M131", "an execution under another customer's decision (r2 item 1)", "R1c",
     rep("        IF d.customer_id IS DISTINCT FROM o.customer_id THEN", "        IF false THEN")),
    ("M132", "a location-wide block ignored (r2 item 2)", "R2b",
     rep("     WHERE l.outcome <> 'eligible'\n       AND (l.meter_id IS NULL", "     WHERE false\n       AND (l.meter_id IS NULL")),
    ("M133", "a meter's block ignored under the location-wide decision (r2 item 2)", "R2d",
     rep("            OR ((p_meter_id IS NULL OR l.meter_id = p_meter_id)\n", "            OR (false\n")),
    ("M134", "an order naming no meter escapes a meter's block (r2 item 2)", "R2e",
     rep("            OR ((p_meter_id IS NULL OR l.meter_id = p_meter_id)\n", "            OR ((l.meter_id = p_meter_id)\n")),
    ("M135", "a cancellation under REPEATABLE READ (r2 item 3)", "CR8c",
     rep("        IF current_setting('transaction_isolation') <> 'read committed' THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('service order %s: a disconnect order''s status",
         "        IF false THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('service order %s: a disconnect order''s status")),
    ("M136", "the previous stage read from the bill's projection (r2 item 4)", "R4b",
     rep("    SELECT e.new_stage INTO v_prev FROM public.dunning_events e\n     WHERE e.invoice_id = NEW.invoice_id AND e.new_stage IS NOT NULL\n     ORDER BY e.record_seq DESC LIMIT 1;",
         "    SELECT i.dunning_stage INTO v_prev FROM public.invoices i WHERE i.id = NEW.invoice_id;")),
    ("M137", "the approver's utility not checked (r2 item 5; H3 is the same property, first)", "H3",
     rep("u.id = v_user AND u.tenant_id = NEW.tenant_id AND u.role = 'tenant_admin'", "u.id = v_user AND u.role = 'tenant_admin'")),
    ("M138", "a decision's author keyed to users alone (r2 item 5)", "R5c",
     rep("    CONSTRAINT collections_decisions_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES public.users (id, tenant_id),",
         "    CONSTRAINT collections_decisions_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users (id),")),
    ("M139", "a repeat step moves the stage back (r2 item 6)", "A8c",
     rep("                WHEN t.escalation AND array_position(t.ladder, p_from) >= array_position(t.ladder, t.target) THEN p_from\n", "")),
    ("M140", "a step off the ladder stays there (r2 item 6; R6g, the gated step, is first since r3)", "R6g",
     rep("                WHEN t.escalation AND array_position(t.ladder, p_from) >= array_position(t.ladder, t.target) THEN p_from\n",
         "                WHEN t.escalation AND coalesce(array_position(t.ladder, p_from) >= array_position(t.ladder, t.target), true) THEN p_from\n")),
    ("M141", "a penalty charge needs no decision (r2 item 7)", "R7a",
     rep("    IF (NEW.charge_type IN ('late_fee', 'penalty')) <> (NEW.collections_decision_id IS NOT NULL) THEN",
         "    IF (NEW.charge_type = 'late_fee') <> (NEW.collections_decision_id IS NOT NULL) THEN")),
    ("M142", "a bare late-fee line on a bill (r2 item 7)", "R7b",
     rep("    IF NEW.charge_type NOT IN ('late_fee', 'penalty') THEN\n        IF NEW.adhoc_charge_id IS NOT NULL", "    IF true THEN\n        IF NEW.adhoc_charge_id IS NOT NULL")),
    ("M143", "a late-fee line naming an ungated charge (r2 item 7)", "R7c",
     rep("     WHERE x.id = NEW.adhoc_charge_id AND x.collections_decision_id IS NOT NULL\n", "     WHERE x.id = NEW.adhoc_charge_id\n")),
    ("M144", "a late fee turned into another charge (r2 item 7)", "R7e",
     rep("           OR (NEW.charge_type IN ('late_fee', 'penalty')) <> (OLD.charge_type IN ('late_fee', 'penalty')) THEN", "           THEN")),
    ("M145", "a no-evidence approval named with evidence (r2 item 8)", "R8a",
     rep("           OR (cardinality(NEW.evidence_refs) > 0 AND NEW.no_evidence_approval_id IS NOT NULL) THEN", "           THEN")),
    ("M146", "a mismatch approval named on a match (r2 item 8)", "R8b",
     rep("        IF (NEW.matched AND NEW.mismatch_approval_id IS NOT NULL)\n           OR", "        IF false\n           OR")),
    ("M147", "an execution dated before its order (r2 item 9)", "R9a",
     rep("        IF NEW.arrived_at < o.created_at OR NEW.arrived_at < d.created_at OR NEW.arrived_at > pg_catalog.now() THEN",
         "        IF NEW.arrived_at > pg_catalog.now() THEN")),
    ("M148", "an execution dated in the future (r2 item 9)", "R9b",
     rep("        IF NEW.arrived_at < o.created_at OR NEW.arrived_at < d.created_at OR NEW.arrived_at > pg_catalog.now() THEN",
         "        IF NEW.arrived_at < o.created_at OR NEW.arrived_at < d.created_at THEN")),
    ("M149", "a replica-mode load leaves the flag behind (r2 item 10)", "R10",
     rep("ALTER TABLE public.customer_program_enrollments ENABLE ALWAYS TRIGGER enrollment_recompute_dnd;\n", "")),
    ("M150", "the invariant reads no trigger's enabled state (r2 item 11; S10e, the same property, first since r3)", "S10e",
     rep("                        WHERE NOT t.tgisinternal AND pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text = d);",
         "                        WHERE NOT t.tgisinternal AND pg_catalog.pg_get_triggerdef(t.oid) = split_part(d, ' | ', 1));")),
    ("M151", "a later grant is caught when -26 applies (r2 item 11)", "APPLY:grants or row security",
     tail("GRANT UPDATE ON public.collections_decisions TO tally_app;")),
    ("M152", "an act on a void bill (r2 item 12)", "R12b",
     rep("        IF d.invoice_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.invoices i WHERE i.id = d.invoice_id AND i.status = 'void') THEN",
         "        IF false THEN")),
    ("M153", "a blank capture (r2 item 13)", "R13",
     rep("        IF NOT coalesce(NEW.captured_meter_serial ~ '[[:alnum:]]' AND NEW.captured_location_number ~ '[[:alnum:]]', false) THEN",
         "        IF NEW.captured_meter_serial IS NULL OR NEW.captured_location_number IS NULL THEN")),
    ("M154", "one disconnection on one bill only (r2 item 14)", "R14a",
     rep("ON public.dunning_events (collections_decision_id, invoice_id) WHERE collections_decision_id IS NOT NULL;",
         "ON public.dunning_events (collections_decision_id) WHERE collections_decision_id IS NOT NULL;")),
    ("M155", "a late fee logged on a void charge (r2 item 15)", "R15",
     rep(" AND c.status NOT IN ('void', 'waived', 'void_pending_rebill')))", "))")),
    # ---- r3: round 2's findings
    ("M156", "an execution judged as recorded now, not at its arrival (A4) (r3 item 1)", "S1a",
     rep("WHERE s.supersedes_id = d.id AND (p_at IS NULL OR s.created_at <= p_at)) THEN", "WHERE s.supersedes_id = d.id) THEN")),
    ("M157", "an execution's covering blocks read as recorded now (A10) (r3 item 1)", "S1a",
     rep("               AND (p_at IS NULL OR x.created_at <= p_at)\n", "")),
    ("M158", "an execution at premises that passed to another customer (r3 item 2)", "S2b",
     rep("        IF v_loc_cust IS DISTINCT FROM o.customer_id THEN", "        IF false THEN")),
    ("M159", "an order executed after its decision turned blocked (r3 item 5)", "S5c",
     rep("        v_bad := public.collections_cover_blocks(o.tenant_id, 'disconnect_order', o.customer_id, NULL, o.location_id, o.meter_id, v_on, NEW.arrived_at);\n",
         "        v_bad := NULL;\n")),
    ("M160", "an order's recorded time is the caller's (r3 item 8)", "S8a",
     rep("                NEW.created_at := pg_catalog.now();\n", "")),
    ("M161", "an order's recorded time may be moved (r3 item 8)", "S8b",
     rep("           AND (NEW.order_type, NEW.customer_id, NEW.location_id, NEW.meter_id, NEW.tenant_id, NEW.created_at)\n               IS DISTINCT FROM (OLD.order_type, OLD.customer_id, OLD.location_id, OLD.meter_id, OLD.tenant_id, OLD.created_at)) THEN",
         "           AND (NEW.order_type, NEW.customer_id, NEW.location_id, NEW.meter_id, NEW.tenant_id)\n               IS DISTINCT FROM (OLD.order_type, OLD.customer_id, OLD.location_id, OLD.meter_id, OLD.tenant_id)) THEN")),
    ("M162", "an execution may arrive before its order (r3 item 8)", "S8c",
     rep("        IF NEW.arrived_at < o.created_at OR NEW.arrived_at < d.created_at OR NEW.arrived_at > pg_catalog.now() THEN",
         "        IF NEW.arrived_at < d.created_at OR NEW.arrived_at > pg_catalog.now() THEN")),
    ("M163", "an execution may arrive before its decision (r3 item 8)", "S8d",
     rep("        IF NEW.arrived_at < o.created_at OR NEW.arrived_at < d.created_at OR NEW.arrived_at > pg_catalog.now() THEN",
         "        IF NEW.arrived_at < o.created_at OR NEW.arrived_at > pg_catalog.now() THEN")),
    ("M164", "a removed meter's block binds its location (r3 item 6)", "S6b",
     rep("                AND EXISTS (SELECT 1 FROM public.meter_deployments m\n                             WHERE m.meter_id = l.meter_id AND m.location_id = p_location_id\n                               AND daterange(m.install_date, m.removal_date, '[)') @> p_on)))",
         "                AND true))")),
    ("M165", "a late-fee line at another amount (r3 item 3)", "S3a",
     rep("    IF c.status IN ('void', 'waived', 'void_pending_rebill') OR NEW.amount IS DISTINCT FROM c.amount THEN",
         "    IF c.status IN ('void', 'waived', 'void_pending_rebill') THEN")),
    ("M166", "a charge billed twice (r3 item 3)", "S3b",
     rep("                WHERE l.adhoc_charge_id = c.id AND l.id IS DISTINCT FROM NEW.id AND i.status <> 'void')\n",
         "                WHERE false AND l.adhoc_charge_id = c.id AND l.id IS DISTINCT FROM NEW.id AND i.status <> 'void')\n")),
    ("M167", "a void charge billed (r3 item 3)", "S3c",
     rep("    IF c.status IN ('void', 'waived', 'void_pending_rebill') OR NEW.amount IS DISTINCT FROM c.amount THEN",
         "    IF NEW.amount IS DISTINCT FROM c.amount THEN")),
    ("M168", "a late fee on the ledger needs no charge (r3 item 4)", "S4a",
     rep("    IF NEW.transaction_type = 'late_fee' AND NEW.reverses_ledger_entry_id IS NULL THEN\n        -- A posting",
         "    IF false THEN\n        -- A posting")),
    ("M169", "a ledger late fee at another amount (r3 item 4)", "S4b",
     rep("        IF NEW.amount IS DISTINCT FROM c.amount THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('ledger row %s: late-fee charge %s is for %s",
         "        IF false THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('ledger row %s: late-fee charge %s is for %s")),
    ("M170", "a charge posted twice (r3 item 4)", "S4d",
     rep("IF c.status IN ('void', 'waived', 'void_pending_rebill') OR v_net + v_off + v_add > c.amount THEN",
         "IF c.status IN ('void', 'waived', 'void_pending_rebill') THEN")),
    ("M171", "a void charge posted (r3 item 4)", "S4e",
     rep("IF c.status IN ('void', 'waived', 'void_pending_rebill') OR v_net + v_off + v_add > c.amount THEN",
         "IF v_net + v_off + v_add > c.amount THEN")),
    ("M172", "a posting counts as undone once anything is filed under it (r4 item 2; replaces r3's undo-branch mutation)", "T1c",
     rep("    SELECT coalesce(sum(public.ledger_entry_remaining(l.id)), 0)\n",
         "    SELECT coalesce(sum(CASE WHEN EXISTS (SELECT 1 FROM public.account_ledger u WHERE u.reverses_ledger_entry_id = l.id) THEN 0 ELSE l.amount END), 0)\n")),
    ("M173", "an ungated step reopens a closed bill (r3 item 7)", "E2b4",
     rep("                WHEN t.escalation AND p_from IN ('resolved', 'written_off') AND public.collections_dunning_act(p_event_type) IS NULL THEN p_from\n", "")),
    ("M174", "a step on a void bill (r3 note)", "S12",
     rep("    IF v_status = 'void' THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('dunning event: bill %s is void",
         "    IF false THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('dunning event: bill %s is void")),
    ("M175", "the invariant reads no added policy (r3 item 10)", "S10h",
     rep("FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)\n         EXCEPT SELECT unnest(c_policies))",
         "FROM pg_catalog.pg_policies p WHERE false\n         EXCEPT SELECT unnest(c_policies))")),
    ("M176", "the invariant reads no NOT NULL (r3 item 10)", "S10b",
     rep("                          AND a.attnotnull AND NOT a.attisdropped);", "                          AND NOT a.attisdropped);")),
    ("M177", "the invariant reads no column grants (r3 item 10)", "S10c",
     rep("            AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL\n         EXCEPT SELECT unnest(c_col_acls))",
         "            AND false\n         EXCEPT SELECT unnest(c_col_acls))")),
    ("M178", "the invariant reads no volatility (r3 item 10)", "S10d",
     rep("f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text",
         "f.prosecdef::text || ' | ' || (CASE WHEN f.proname = 'collections_live_decision' THEN 's' ELSE f.provolatile::text END) || ' | ' || f.proisstrict::text")),
    ("M179", "the subject's lock splits by meter again (r3 item 2's race)", "CR9",
     rep("coalesce(p_invoice_id::text, '-'), coalesce(p_location_id::text, '-')), 0));",
         "coalesce(p_invoice_id::text, '-'), coalesce(p_location_id::text, '-'), coalesce(p_meter_id::text, '-')), 0));")),
    ("M180", "an execution reads the premises without a lock (r3 item 2's race)", "CR11b",
     rep("WHERE l.id = o.location_id FOR SHARE;", "WHERE l.id = o.location_id;")),
    # ---- r4: round 3's findings
    ("M181", "a late-fee line outside READ COMMITTED (r4 item 1)", "CR7c",
     rep("        PERFORM public.collections_late_fee_lock(NEW.adhoc_charge_id, 'a late-fee bill line');",
         "        PERFORM pg_advisory_xact_lock(hashtextextended('collections/late-fee-charge/' || NEW.adhoc_charge_id::text, 0));")),
    ("M182", "a late-fee posting outside READ COMMITTED (r4 item 1)", "CR7d",
     rep("            PERFORM public.collections_late_fee_lock(NEW.reference_id, 'a late-fee ledger posting');",
         "            PERFORM pg_advisory_xact_lock(hashtextextended('collections/late-fee-charge/' || NEW.reference_id::text, 0));")),
    ("M183", "two lines bill one charge with no lock between them (r4 item 1)", "CR12",
     rep("    PERFORM pg_advisory_xact_lock(hashtextextended('collections/late-fee-charge/' || p_charge_id::text, 0));\n", "")
     ),
    ("M184", "a restored reversal is not bounded (r4 item 2)", "T1g",
     rep("    ELSIF NEW.reverses_ledger_entry_id IS NOT NULL AND NEW.amount > 0 THEN", "    ELSIF false THEN")),
    ("M185", "a charge posted while it is billed (r4 item 3)", "T3b",
     rep("                   WHERE l.adhoc_charge_id = c.id AND i.status <> 'void') THEN",
         "                   WHERE false) THEN")),
    ("M186", "a charge billed while it is posted (r4 item 3)", "T3d",
     rep("    IF public.collections_late_fee_net(c.id) + public.collections_late_fee_written_off(c.id) <> 0 THEN", "    IF false THEN")),
    ("M187", "a location act's log line reopens a closed bill (r4 item 4)", "T4c",
     rep("       AND d.invoice_id IS DISTINCT FROM NEW.invoice_id THEN\n        v_new := v_prev;", "       AND false THEN\n        v_new := v_prev;")),
    ("M188", "a decision begun before an execution it did not see is admitted (r4 item 5)", "CR15",
     rep("              AND (v.arrived_at > pg_catalog.now() OR (v.arrived_at = pg_catalog.now() AND v.created_at <> pg_catalog.now()))) THEN", "              AND false) THEN")),
    ("M189", "an execution records no later block (r4 note, R8)", "T6a",
     rep("    NEW.later_blocks := NULL;\n    IF NEW.outcome = 'executed' THEN", "    NEW.later_blocks := NULL;\n    IF false THEN")),
    ("M190", "the invariant sees no added trigger (r4 item 7)", "S10i",
     rep("        EXCEPT SELECT unnest(c_triggers)) w;", "          AND false\n        EXCEPT SELECT unnest(c_triggers)) w;")),
    ("M191", "the invariant does not pin the shared helpers (r4 item 7)", "S10j",
     lambda s: s.replace("        'is_invoice_issued(text) | ", "        'x_unpinned(text) | ", 1).replace(
         "                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))",
         "                        WHERE (split_part(d, ' | ', 1) = 'x_unpinned(text)') OR f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))", 1)),
    ("M192", "an order's recorded time may lose NOT NULL (r4 item 7)", "S10l",
     rep(",\n        'service_orders.created_at'\n", "\n")),
    ("M193", "an execution's later blocks read as of the arrival (r4 note, R8)", "T8c",
     rep("            public.collections_cover_blocks(o.tenant_id, 'disconnect_order', o.customer_id, NULL, o.location_id, o.meter_id, v_on, NULL)), '');",
         "            public.collections_cover_blocks(o.tenant_id, 'disconnect_order', o.customer_id, NULL, o.location_id, o.meter_id, v_on, NEW.arrived_at)), '');")),
    # ---- r5: round 4's findings
    ("M194", "a restoration skips the one-route rule (r5 item 1)", "U1a",
     rep("    IF c.status = 'billed'\n       OR EXISTS", "    IF v_what = 'posting' AND (c.status = 'billed')\n       OR v_what = 'posting' AND EXISTS")),
    ("M195", "a restoration skips the standing-charge rule (r5 item 1)", "U1j",
     rep("IF c.status IN ('void', 'waived', 'void_pending_rebill') OR v_net + v_off + v_add > c.amount THEN",
         "IF (v_what = 'posting' AND c.status IN ('void', 'waived', 'void_pending_rebill')) OR v_net + v_off + v_add > c.amount THEN")),
    ("M196", "a written-off fee may be billed (r5 item 1, K-22 default)", "U1d",
     rep("    IF public.collections_late_fee_net(c.id) + public.collections_late_fee_written_off(c.id) <> 0 THEN",
         "    IF public.collections_late_fee_net(c.id) <> 0 THEN")),
    ("M197", "a written-off fee may be posted again (r5 item 1, K-22 default)", "U1e",
     rep("OR v_net + v_off + v_add > c.amount THEN", "OR v_net + v_add > c.amount THEN")),
    ("M198", "a row beneath a write-off counts as new money on the charge (r5 item 1; r6 by position)", "U1f",
     rep("CASE WHEN public.collections_ledger_beneath_write_off(NEW.reverses_ledger_entry_id) THEN 0 ELSE NEW.amount END", "NEW.amount")),
    ("M199", "a late-fee charge billed under another line type (r5 item 2)", "U2a",
     rep("        IF NEW.adhoc_charge_id IS NOT NULL AND public.collections_is_late_fee_charge(NEW.adhoc_charge_id) THEN",
         "        IF false THEN")),
    ("M200", "a ledger row of another type names a late-fee charge (r5 item 2)", "U2b",
     rep("            -- Not in a late-fee posting's tree: it may not name a late fee.\n            IF public.collections_is_late_fee_charge(NEW.reference_id) THEN",
         "            -- Not in a late-fee posting's tree: it may not name a late fee.\n            IF false THEN")),
    ("M201", "a row under another charge's posting names a late-fee charge (r5 item 2)", "U2d",
     rep("                    IF NEW.reference_id IS DISTINCT FROM r.reference_id THEN", "                    IF false THEN")),
    ("M202", "a positive row under another tree names a late-fee charge (r5 item 2)", "U2j",
     rep("                IF public.collections_is_late_fee_charge(NEW.reference_id) THEN", "                IF false THEN")),
    ("M203", "a charge marked billed is posted (r5 item 2)", "U2g",
     rep("    IF c.status = 'billed'\n       OR EXISTS", "    IF false\n       OR EXISTS")),
    ("M204", "a charge marked billed on one bill is billed on another (r5 item 2)", "U2h",
     rep("       OR (c.status = 'billed' AND c.billed_on_invoice_id IS DISTINCT FROM NEW.invoice_id", "       OR (false AND c.billed_on_invoice_id IS DISTINCT FROM NEW.invoice_id")),
    ("M205", "a late fee of no amount or less (r5 item 3)", "U3a",
     rep("    IF NEW.collections_decision_id IS NOT NULL AND NOT (NEW.amount > 0 AND NEW.amount <> 'NaN'::numeric) THEN", "    IF false THEN")),
    ("M206", "a late-fee line reads the charge without its row lock (r5 item 6)", "CR16",
     rep("       AND x.tenant_id = NEW.tenant_id AND x.customer_id = i.customer_id\n       FOR SHARE OF x;", "       AND x.tenant_id = NEW.tenant_id AND x.customer_id = i.customer_id;")),
    ("M207", "a late-fee posting reads the charge without its row lock (r5 item 6)", "CR16b",
     rep("           AND x.tenant_id = NEW.tenant_id AND x.customer_id = NEW.customer_id\n           FOR SHARE;", "           AND x.tenant_id = NEW.tenant_id AND x.customer_id = NEW.customer_id;")),
    # (no mutation of the restoration's own READ COMMITTED pin: -23 already pins a
    # reversal row's isolation (25000), so removing -26's is caught by no
    # check — CR17 still passes on -23's refusal. The pin stays: one helper.)
    ("M208", "a decision at an execution's very instant is admitted (r5 item 8)", "CR15c",
     rep(" OR (v.arrived_at = pg_catalog.now() AND v.created_at <> pg_catalog.now())", "")),
    ("M209", "the caller's later_blocks is kept on an aborted visit (r5 item 6)", "U6b",
     rep("    NEW.later_blocks := NULL;\n    IF NEW.outcome = 'executed' THEN", "    IF NEW.outcome = 'executed' THEN")),
    ("M210", "a restoration and a line of one charge without the charge's lock (r5 item 1)", "CR18",
     rep("        PERFORM public.collections_late_fee_lock(r.reference_id, 'a row restoring a late-fee posting');",
         "        PERFORM public.collections_late_fee_lock(gen_random_uuid(), 'a row restoring a late-fee posting');")),
    # ---- r6: round 5's findings
    ("M211", "what is written off is counted by label and sign (r5's count; r6 item 1)", "W1b",
     lambda s: rep(s[s.index("    WITH RECURSIVE t(id, transaction_type, amount, depth) AS ("):s.index("      FROM t WHERE t.transaction_type = 'write_off' AND t.amount < 0\n") + len("      FROM t WHERE t.transaction_type = 'write_off' AND t.amount < 0\n")],
                   R5_BODY)(s)),
    ("M212", "a positive write-off counts as a write-off (r6 item 1)", "W2b",
     rep("      FROM t WHERE t.transaction_type = 'write_off' AND t.amount < 0\n", "      FROM t WHERE t.transaction_type = 'write_off'\n")),
    ("M213", "a write-off beneath another counts again (r6 item 1)", "W6b",
     rep("         WHERE t.depth < 1000 AND NOT (t.transaction_type = 'write_off' AND t.amount < 0)\n", "         WHERE t.depth < 1000\n")),
    # M214 is first seen at U1l: by type, -26 refuses U1l's adjustment itself
    # ([A13]) before -23's rule; W5a (a restored take-back refused) follows.
    ("M214", "only a recovery, by its type, adds nothing beneath a write-off (r6 item 1)", "U1l",
     rep("CASE WHEN public.collections_ledger_beneath_write_off(NEW.reverses_ledger_entry_id) THEN 0", "CASE WHEN NEW.transaction_type = 'write_off_recovery' THEN 0")),
    ("M215", "the up-walk reads the parent only (r6 item 1)", "W5a",
     rep("         WHERE u.depth < 1000\n    )\n    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off' AND u.amount < 0)",
         "         WHERE u.depth < 1\n    )\n    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off' AND u.amount < 0)")),
    ("M216", "a row in a late-fee tree names another charge (r6 item 2)", "W7b",
     rep("        IF NEW.reference_type = 'adhoc_charge' AND NEW.reference_id IS DISTINCT FROM r.reference_id THEN", "        IF false THEN")),
    ("M217", "a late fee of NaN (r6 item 3)", "W8a",
     rep("NOT (NEW.amount > 0 AND NEW.amount <> 'NaN'::numeric)", "NOT (NEW.amount > 0)")),
    ("M218", "a restoration reads the charge without its row lock (r6 item 5)", "CR19",
     rep("        SELECT x.* INTO c FROM public.adhoc_charges x WHERE x.id = r.reference_id FOR SHARE;", "        SELECT x.* INTO c FROM public.adhoc_charges x WHERE x.id = r.reference_id;")),
    ("M219", "the invariant does not pin the lines' charge index (r6 item 5)", "S10m",
     rep("        'CREATE INDEX invoice_line_items_adhoc_charge_idx ON public.invoice_line_items USING btree (adhoc_charge_id) WHERE (adhoc_charge_id IS NOT NULL)',\n", "")),
    # ---- r7: round 6's findings
    ("M221", "a negative row in a late-fee tree may name an ordinary charge (r6's rule; r7 item 2)", "X2a",
     rep("                    IF NEW.reference_id IS DISTINCT FROM r.reference_id THEN",
         "                    IF NEW.reference_id IS DISTINCT FROM r.reference_id AND public.collections_is_late_fee_charge(NEW.reference_id) THEN")),
    ("M223", "the up-walk counts a positive write-off as one (r7 item 3)", "X3d",
     rep("    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off' AND u.amount < 0)",
         "    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off')")),
    ("M224", "the down-walk stops at a positive write-off (r7 item 3)", "X4b",
     rep("         WHERE t.depth < 1000 AND NOT (t.transaction_type = 'write_off' AND t.amount < 0)\n",
         "         WHERE t.depth < 1000 AND NOT (t.transaction_type = 'write_off')\n")),
    # M225 is first seen at X1d: its write-off (XW1) is four levels down too,
    # so the second restoration passes; X5b (the write-off read as none) follows.
    ("M225", "the down-walk goes three levels, not 1000 (r7 item 3)", "X1d",
     rep("         WHERE t.depth < 1000 AND NOT (t.transaction_type = 'write_off' AND t.amount < 0)\n",
         "         WHERE t.depth < 3 AND NOT (t.transaction_type = 'write_off' AND t.amount < 0)\n")),
    ("M226", "the up-walk goes three levels, not 1000 (r7 item 3)", "X6b",
     rep("         WHERE u.depth < 1000\n    )\n    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off' AND u.amount < 0)",
         "         WHERE u.depth < 3\n    )\n    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off' AND u.amount < 0)")),
    # ---- r8: round 7's findings
    ("M227", "a negative row naming a charge is held to the tree's own charge outside a late-fee tree too (r8 item 1)", "Y1b",
     rep("                IF FOUND AND r.transaction_type = 'late_fee' AND r.reference_type = 'adhoc_charge' THEN",
         "                IF FOUND THEN")),
]



def sh(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, input=inp, capture_output=True, text=True)


def sh_ordered(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    """stdout and stderr in one stream, in the order written."""
    return subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def runner(check: str) -> tuple[list[str], str | None, str]:
    """The command, its input, and the check's bare name."""
    if re.fullmatch(r"CR\d+[a-z]?", check):
        return ["bash", str(HERE / "races/collections-26.sh"), DB], None, check
    # A mutation that loops must report, not hang: a timeout is a MISS (ERROR before the named FAIL).
    return ["docker", "exec", "-i", "-e", "PGOPTIONS=-c statement_timeout=300s", "tally-pg", "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-q", "-o", "/dev/null", "-f", "-"], \
        (HERE / "battery-26.sql").read_text(), check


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
    r = sh_ordered(["bash", str(HERE / "races/collections-26.sh"), "--selftest"])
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
            # r2: -26's guard invariant pins every function body and would
            # refuse every behavioural mutation at apply. Such a mutation drops
            # that one call; the battery's R11a still runs it, after the named
            # checks, so a mutation only the invariant catches is missed.
            if not check.startswith("APPLY"):
                patched = patched.replace("    PERFORM public.assert_collections_guard_invariants();\n", "", 1)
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
