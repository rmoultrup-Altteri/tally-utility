#!/usr/bin/env python3
"""v5.4.2-35 — prove the -35 checks CATCH drift, not merely pass.

Each mutation alters a copy of the patch, applies it (strict: search_path ''
and function-body checking on) to a fresh clone of a base without -35
(M35_BASE, default tally), with TEMP revoked, and runs the script that owns the
named check:

  battery check (V K F C S D P H)  battery-35.sql
  LR1-LR6                          races/lateness-35.sh
  APPLY:<phrase>                   the patch itself must refuse, with that phrase

CAUGHT only when the FIRST failure printed is the named check's (the -21
rule). A mutation an EARLIER check catches is reported as missed: its named
check is wrong, or a guard is redundant — fix the name or remove the
duplicate, never loosen the rule. Engine, classifier and self-test carried
from mutations-34.py; infn() confines an edit to one function's body.

    python3 tests/v5.4.2-35/mutations-35.py [--anchors] [M01 M12 ...]
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[2]
PATCH = Path(os.environ.get("PATCH35") or ROOT / "sql/v5.4.2-35-lateness.sql")
HERE = ROOT / "tests/v5.4.2-35"
BASE = os.environ.get("M35_BASE", "tally")
DB = os.environ.get("M35_DB", "m35mut")  # one name per run: several runs may go side by side
INVARIANTS = ["assert_lateness_guard_invariants", "assert_enrollment_guard_invariants", "assert_collections_guard_invariants"]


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
    return rep("DO $$ BEGIN\n    PERFORM public.assert_lateness_guard_invariants();",
               sql + "\nDO $$ BEGIN\n    PERFORM public.assert_lateness_guard_invariants();")


def infn(fn: str, old: str, new: str) -> Callable[[str], str]:
    """Replace the one occurrence of old inside function fn's body."""
    def m(s: str) -> str:
        head = f"CREATE OR REPLACE FUNCTION public.{fn}("
        assert s.count(head) == 1, f"function not unique/found: {fn}"
        i = s.index(head)
        j = s.index("COMMENT ON FUNCTION", i)
        body = s[i:j]
        assert body.count(old) == 1, f"mutation anchor not unique/found in {fn} ({body.count(old)}): {old[:90]!r}"
        return s[:i] + body.replace(old, new, 1) + s[j:]
    return m


MUTATIONS = [
    # ---- the comparators: a tariff no looser than the law (F1-F3)
    ("M01", "a bill due one day sooner than the law's minimum", 'F1a',
     infn('payment_due_tariff_compare', 'v_days < (v_l', 'v_days + 1 < (v_l')),
    ("M02", 'the minimum itself refused', 'F1b',
     infn('payment_due_tariff_compare', 'v_days < (v_l', 'v_days <= (v_l')),
    ("M03", "a fixed day's at_least_days not measured (NULL admitted)", 'F1c2',
     infn('payment_due_tariff_compare', 'IF v_days IS NULL OR v_days <', 'IF v_days <')),
    ("M04", 'the at_least_days form not read at all', 'F1d',
     infn('payment_due_tariff_compare', " WHEN 'day_of_month' THEN p_tariff #>> '{terms,due,at_least_days}'", '')),
    ("M05", 'a due-date form it does not know is measured anyway', 'F1c2',
     infn('payment_due_tariff_compare', "CASE p_tariff #>> '{terms,due,kind}' WHEN 'days_after_issue' THEN p_tariff #>> '{terms,due,days}'", "CASE p_tariff #>> '{terms,due,kind}' WHEN 'new_form' THEN p_tariff #>> '{terms,due,days}' WHEN 'days_after_issue' THEN p_tariff #>> '{terms,due,days}'")),
    ("M06", 'a fee form it does not know is measured anyway', 'F2l2',
     infn('late_fee_tariff_compare', "CASE WHEN p_tariff #>> '{terms,amount,kind}' IN ('percent', 'percent_per_month') THEN p_tariff #>> '{terms,amount,percent}' END", "(p_tariff #>> '{terms,amount,percent}')")),
    ("M07", 'a penalty form it does not know is measured anyway', 'F3b2',
     infn('payment_plan_tariff_compare', "CASE WHEN p_tariff #>> '{terms,one_time_penalty,kind}' = 'percent' THEN p_tariff #>> '{terms,one_time_penalty,percent}' END", "(p_tariff #>> '{terms,one_time_penalty,percent}')")),
    ("M08", 'an unverified minimum admits every tariff', 'F1j',
     infn('payment_due_tariff_compare', "            v_bad := v_bad || format('minimum_days: unverified", "            CONTINUE; v_bad := v_bad || format('minimum_days: unverified")),
    ("M09", 'a one-time cap not measured', 'F2e',
     infn('late_fee_tariff_compare', "ELSIF v_pct IS NULL OR v_pct > (v_l #>> '{cap,percent}')::numeric THEN", 'ELSIF false THEN')),
    ("M10", 'a fee it cannot read passes a one-time cap', 'F2l2',
     infn('late_fee_tariff_compare', 'ELSIF v_pct IS NULL OR v_pct >', 'ELSIF v_pct >')),
    ("M11", 'the one-time cap itself refused', 'F2f',
     infn('late_fee_tariff_compare', "v_pct > (v_l #>> '{cap,percent}')::numeric", "v_pct >= (v_l #>> '{cap,percent}')::numeric")),
    ("M12", 'a flat fee under a percent cap', 'F2g',
     infn('late_fee_tariff_compare', "            IF v_kind = 'flat' THEN\n                v_bad := v_bad || format('cap: %s caps the fee at %s percent, and", "            IF v_kind = 'flat' THEN CONTINUE;\n                v_bad := v_bad || format('cap: %s caps the fee at %s percent, and")),
    ("M13", 'a monthly rate under a one-time cap', 'F2h',
     infn('late_fee_tariff_compare', '            ELSIF v_monthly THEN', '            ELSIF false THEN')),
    ("M14", 'a repeating fee where the law allows one', 'F2i',
     infn('late_fee_tariff_compare', "IF v_monthly AND (v_l #> '{once_per_balance,required}') = 'true'::jsonb THEN", 'IF false THEN')),
    ("M15", 'a monthly rate is not seen as repeating', 'F2h',
     infn('late_fee_tariff_compare', "coalesce(p_tariff #>> '{terms,amount,kind}' = 'percent_per_month', false)", 'false')),
    ("M16", 'the monthly cap not measured', 'F2k',
     infn('late_fee_tariff_compare', "IF v_pct IS NULL OR v_pct > (v_l #>> '{cap,percent_per_month}')::numeric THEN", 'IF false THEN')),
    ("M17", 'a fee it cannot read passes a monthly cap', 'F2l3',
     infn('late_fee_tariff_compare', "                IF v_pct IS NULL OR v_pct > (v_l #>> '{cap,percent_per_month}')", "                IF v_pct > (v_l #>> '{cap,percent_per_month}')")),
    ("M18", 'the monthly cap itself refused', 'F2l',
     infn('late_fee_tariff_compare', "v_pct > (v_l #>> '{cap,percent_per_month}')::numeric", "v_pct >= (v_l #>> '{cap,percent_per_month}')::numeric")),
    ("M19", 'the yearly cap not measured', 'F2m',
     infn('late_fee_tariff_compare', 'IF v_year > (v_l', 'IF false AND v_year > (v_l')),
    ("M20", 'a year counted as eleven months', 'F2l',
     infn('late_fee_tariff_compare', "v_year > (v_l #>> '{cap,percent_per_year}')::numeric", "v_year >= (v_l #>> '{cap,percent_per_year}')::numeric")),
    ("M21", 'a repeating percent is not seen as repeating', 'F2i',
     infn('late_fee_tariff_compare', "OR coalesce(p_tariff #>> '{terms,base,repeat}' = 'each_month', false)", '')),
    ("M22", 'an exempt program the tariff leaves out', 'F2q',
     infn('late_fee_tariff_compare', 'IF v_missing IS NOT NULL THEN', 'IF false THEN')),
    ("M23", 'a fee where the law allows none', 'F2r',
     infn('late_fee_tariff_compare', "            v_bad := v_bad || format('cap: not_allowed:", "            CONTINUE; v_bad := v_bad || format('cap: not_allowed:")),
    ("M24", "'we charge none' measured like a fee", 'F2s',
     infn('late_fee_tariff_compare', "IF v_t ->> 'charged' = 'none' THEN", 'IF false THEN')),
    ("M25", "a plan penalty over the law's", 'F3a',
     infn('payment_plan_tariff_compare', 'IF v_pct IS NULL OR v_pct > (v_l', 'IF false AND v_pct > (v_l')),
    ("M26", 'a plan penalty it cannot read passes', 'F3b2',
     infn('payment_plan_tariff_compare', 'IF v_pct IS NULL OR v_pct >', 'IF v_pct >')),
    ("M27", "the plan penalty's cap itself refused", 'F3b',
     infn('payment_plan_tariff_compare', "v_pct > (v_l #>> '{one_time_penalty,percent}')::numeric", "v_pct >= (v_l #>> '{one_time_penalty,percent}')::numeric")),
    ("M28", 'a plan penalty where the law allows none', 'F3b3',
     infn('payment_plan_tariff_compare', "            v_bad := v_bad || format('one_time_penalty: %s allows none", "            CONTINUE; v_bad := v_bad || format('one_time_penalty: %s allows none")),
    # ---- the documents and their classes
    ("M29", 'a monthly rate charged once', 'F2u',
     infn('lateness_terms_check', "IF p_doc #>> '{amount,kind}' = 'percent_per_month' AND", 'IF false AND')),
    ("M30", 'an exempt program named twice', 'F2v',
     infn('lateness_terms_check', 'IF v_bad IS NOT NULL THEN', 'IF false THEN')),
    ("M31", 'a class the vocabulary lacks (the check and the key both gone)', 'V9',
     rep('    CONSTRAINT late_fee_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class)\n        REFERENCES public.collections_customer_classes (state_code, service_type, class_code)', '    CONSTRAINT late_fee_rules_customer_class_fkey CHECK (true)')),
    ("M32", 'another utility writes a tariff', 'F1k',
     infn('lateness_tariff_insert_check', "    PERFORM public.lateness_tenant_check((p_row ->> 'terms_kind') || 's', (p_row ->> 'tenant_id')::uuid);\n", '')),
    # ---- the calendar (R1)
    ("M33", 'an entry need not name the live one', 'C5a',
     infn('enforce_utility_calendar_entry', 'IF NEW.supersedes_id IS DISTINCT FROM v_live THEN', 'IF false THEN')),
    ("M34", 'only a missing name is refused', 'C5b',
     infn('enforce_utility_calendar_entry', 'IF NEW.supersedes_id IS DISTINCT FROM v_live THEN', 'IF v_live IS NOT NULL AND NEW.supersedes_id IS NULL THEN')),
    ("M35", 'a correction stamped before the entry it corrects', 'C5g',
     infn('enforce_utility_calendar_entry', 'IF v_at > NEW.created_at THEN', 'IF false THEN')),
    ("M36", 'no lock on the day, and no once-only index behind it', 'LR2',
     both(infn('enforce_utility_calendar_entry', "    PERFORM pg_advisory_xact_lock(hashtextextended(concat_ws('/', TG_TABLE_NAME, NEW.tenant_id, v_date), 0));\n", ''), rep('CREATE UNIQUE INDEX utility_calendar_days_superseded_once ON public.utility_calendar_days (', 'CREATE INDEX utility_calendar_days_superseded_once ON public.utility_calendar_days ('))),
    ("M37", 'a calendar entry under any isolation', 'LR6b',
     infn('enforce_utility_calendar_entry', "    PERFORM public.assert_rule_read_committed(format('an entry of %s', TG_TABLE_NAME));\n", '')),
    ("M38", 'another utility enters a day', 'C8',
     infn('enforce_utility_calendar_entry', '    PERFORM public.lateness_tenant_check(TG_TABLE_NAME, NEW.tenant_id);\n', '')),
    ("M39", 'a week with the same day twice, or a day 8', 'C6a',
     rep('        AND cardinality(business_days) = (1 = ANY (business_days))::integer', '        AND 1000 > (1 = ANY (business_days))::integer')),
    ("M40", 'a week with no business day', 'C6c',
     rep('        cardinality(business_days) >= 1\n', '        true\n')),
    ("M41", 'a closure with no reason', 'C6e',
     rep("CONSTRAINT utility_calendar_days_reason_check CHECK (reason ~ '[[:alnum:]]')", 'CONSTRAINT utility_calendar_days_reason_check CHECK (reason IS NOT NULL)')),
    ("M42", "the day's own entry ignored", 'C1c',
     infn('utility_day_open', '    IF FOUND THEN\n        is_business_day := v_d', '    IF false THEN\n        is_business_day := v_d')),
    ("M43", 'staffed days read from the business list', 'C1b',
     infn('utility_day_open', '= ANY (v_w.staffed_days)', '= ANY (v_w.business_days)')),
    ("M44", 'a day read as known now, not then', 'C3b',
     infn('utility_day_open', 'd.calendar_date = p_day AND d.created_at <= p_recorded_at', 'd.calendar_date = p_day')),
    ("M45", 'a correction seen before it was made', 'C3d',
     infn('utility_day_open', 's.supersedes_id = d.id AND s.created_at <= p_recorded_at', 's.supersedes_id = d.id')),
    ("M46", 'a week read before it was entered', 'C7b',
     infn('utility_day_open', 'w.effective_from <= p_day AND w.created_at <= p_recorded_at', 'w.effective_from <= p_day')),
    ("M47", 'the earliest week, not the latest', 'C4b',
     infn('utility_day_open', 'ORDER BY w.effective_from DESC', 'ORDER BY w.effective_from ASC')),
    ("M48", 'no week: Monday to Friday assumed', 'C7a',
     infn('utility_day_open', '    IF NOT FOUND THEN\n', "    IF NOT FOUND THEN v_w.business_days := '{1,2,3,4,5}'; v_w.staffed_days := '{1,2,3,4,5}'; END IF;\n    IF false THEN\n")),
    ("M49", 'the roll starts the day after', 'C2b',
     infn('utility_next_business_day', 'v_day date := p_from;', 'v_day date := p_from + 1;')),
    ("M50", 'the roll never stops at a year', 'C7d',
     infn('utility_next_business_day', 'IF v_day > p_from + 366 THEN', 'IF v_day > p_from + 4000 THEN')),
    ("M51", 'the recorder is whoever the application names', 'C5i',
     infn('stamp_lateness_recorder', 'IF NEW.created_by IS NOT NULL AND (SELECT', 'IF NEW.created_by IS NOT NULL OR (SELECT')),
    # ---- the delay request and its events (R2)
    ("M52", 'a non-residential customer', 'S8a',
     infn('enforce_due_date_delay_request', 'NEW.attests_residential IS DISTINCT FROM true OR ', '')),
    ("M53", 'a customer without the entire premises', 'S8b',
     infn('enforce_due_date_delay_request', ' OR NEW.attests_entire_premises IS DISTINCT FROM true', '')),
    ("M54", "a request for another premise's bill", 'S8c',
     infn('enforce_due_date_delay_request', '       OR v_bill.location_id IS DISTINCT FROM NEW.location_id OR', '       OR')),
    ("M55", 'a request on a draft', 'S8d',
     infn('enforce_due_date_delay_request', ' OR v_bill.first_issued_at IS NULL', '')),
    ("M56", 'a request for a service not on the bill', 'S8d2',
     infn('enforce_due_date_delay_request', 'l.invoice_id = NEW.invoice_id AND l.service_type = NEW.service_type', 'l.invoice_id = NEW.invoice_id')),
    ("M57", 'a request in another state', 'S8d3',
     infn('enforce_due_date_delay_request', 's.id = NEW.location_id AND s.state = NEW.state_code', 's.id = NEW.location_id')),
    ("M58", 'a request dated tomorrow', 'S8e',
     infn('enforce_due_date_delay_request', "IF NEW.requested_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN", 'IF false THEN')),
    ("M59", 'a request where no law is in force surfaces as missing data', 'S11',
     infn('enforce_due_date_delay_request', 'NEW.requested_on);\n    EXCEPTION WHEN no_data_found THEN', 'NEW.requested_on);\n    EXCEPTION WHEN division_by_zero THEN')),
    ("M60", 'a request for a bill of a day with no known law', 'S8g',
     infn('enforce_due_date_delay_request', '::jsonb, v_bill.invoice_date);', '::jsonb, NEW.requested_on);')),
    ("M61", 'a request dated before its bill', 'S8f',
     infn('enforce_due_date_delay_request', "IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 1) THEN", 'IF false THEN')),
    ("M62", "a request on the bill's own day", 'S8h',
     infn('enforce_due_date_delay_request', "IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 1) THEN", "IF NEW.requested_on <= least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 1) THEN")),
    ("M63", 'no request on a bill dated ahead', 'S4i',
     infn('enforce_due_date_delay_request', "IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 1) THEN", 'IF NEW.requested_on < v_bill.invoice_date THEN')),
    ("M64", 'no grace for the evening', 'S8i',
     infn('enforce_due_date_delay_request', "IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 1) THEN", "IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date) THEN")),
    ("M65", 'a bill dated ahead takes a request of any day', 'S8j',
     infn('enforce_due_date_delay_request', "IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 1) THEN", "IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 2) THEN")),
    ("M66", 'a request where the law in force gives no delay', 'S11b',
     infn('enforce_due_date_delay_request', "IF v_delay ->> 'kind' IS DISTINCT FROM 'until_day' OR", 'IF false AND')),
    ("M67", 'a scope the law does not give', 'S11c',
     infn('enforce_due_date_delay_request', " OR NOT coalesce((v_delay -> 'scopes') ? NEW.scope, false)", '')),
    ("M68", 'the request does not hold the law row', 'LR7',
     infn('enforce_due_date_delay_request', "    PERFORM public.rule_row_cite('public.payment_due_rules', v_rule, NEW.requested_on);\n", '')),
    ("M69", 'the proof does not hold the law row', 'LR8',
     infn('enforce_due_date_delay_event', "IF NEW.event_type = 'proof_accepted' THEN\n        FOR", 'IF false THEN\n        FOR')),
    ("M70", "the proof holds only the first bill's law row", 'LR9',
     infn('enforce_due_date_delay_event', '             ORDER BY 1\n', '             ORDER BY 1 LIMIT 1\n')),
    ("M71", "another utility's request", 'H3',
     infn('enforce_due_date_delay_request', "    PERFORM public.lateness_tenant_check('due_date_delay_requests', NEW.tenant_id);\n", '')),
    ("M72", "an event on another utility's request", 'S9c4',
     infn('enforce_due_date_delay_event', 'IF NOT FOUND THEN', 'IF false THEN')),
    ("M73", 'an event dated tomorrow', 'S9c3',
     infn('enforce_due_date_delay_event', "IF NEW.occurred_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN", 'IF false THEN')),
    ("M74", 'proof with nothing said', 'S9b',
     infn('enforce_due_date_delay_event', "IF NEW.event_type = 'proof_accepted' AND coalesce(", 'IF false AND coalesce(')),
    ("M75", 'an end with no reason', 'S9c',
     infn('enforce_due_date_delay_event', "IF NEW.event_type = 'ended' AND coalesce(", 'IF false AND coalesce(')),
    ("M76", 'an event before its request', 'S9c2',
     infn('enforce_due_date_delay_event', 'NEW.occurred_on < q.requested_on\n       OR ', '')),
    ("M77", 'a second proof', 'S9e',
     infn('enforce_due_date_delay_event', "e.event_type IN ('ended', NEW.event_type)", "e.event_type = 'ended'")),
    ("M78", 'proof after the end', 'S9f2',
     infn('enforce_due_date_delay_event', "e.event_type IN ('ended', NEW.event_type)", 'e.event_type = NEW.event_type')),
    ("M79", 'a delay event under any isolation', 'LR6c',
     infn('enforce_due_date_delay_event', "    PERFORM public.assert_rule_read_committed('a due-date delay event');\n", '')),
    ("M80", 'no lock on the request', 'LR3',
     infn('enforce_due_date_delay_event', "    PERFORM pg_advisory_xact_lock(hashtextextended('due_date_delay/' || NEW.request_id, 0));\n", '')),
    # ---- the date that counts (R3)
    ("M81", 'a request counts without proof', 'S2b',
     infn('invoice_due_date_as_of', "           AND EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = r.id AND e.event_type = 'proof_accepted' AND e.created_at <= p_recorded_at)\n", '')),
    ("M82", 'proof read before it was recorded', 'S2e',
     infn('invoice_due_date_as_of', "e.event_type = 'proof_accepted' AND e.created_at <= p_recorded_at", "e.event_type = 'proof_accepted'")),
    ("M83", 'a request read before it was recorded', 'S12',
     infn('invoice_due_date_as_of', 'r.customer_id = i.customer_id AND r.created_at <= p_recorded_at', 'r.customer_id = i.customer_id')),
    ("M84", 'a standing request reaches earlier bills', 'S3b2',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named THEN d.root\n                         WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN d.root >= d.named THEN d.root WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent ELSE d.own END')),
    ("M85", 'a correction issued during the delay is not a later bill', 'S3f',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named THEN d.root\n                         WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN d.root >= d.named THEN d.root WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent END')),
    ("M86", 'the bill named loses its delay at another premise', 'S3g',
     infn('due_date_delay_bill_day', 'WHEN ir.id = qr.id THEN', 'WHEN ir.id = qr.id AND i.location_id = q.location_id THEN')),
    ("M87", "another bill of the named bill's day is left out", 'S4g',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named THEN d.root\n                         WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN d.root > d.named THEN d.root WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent WHEN d.own > d.named THEN d.own WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END')),
    ("M88", "a correction judged by its own day, not its original's", 'S4e',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named THEN d.root\n                         WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN d.own >= d.named THEN d.own WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END')),
    ("M89", 'a bill sent ahead of its date is issued on its date only', 'S4h',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named THEN d.root', 'WHEN d.root >= d.named THEN ir.invoice_date')),
    ("M90", 'the bill named is issued on its date only', 'S4i',
     infn('due_date_delay_bill_day', 'WHEN ir.id = qr.id THEN d.root', 'WHEN ir.id = qr.id THEN ir.invoice_date')),
    ("M91", 'the bill named is issued on its sending day only', 'S4j',
     infn('due_date_delay_bill_day', 'WHEN ir.id = qr.id THEN d.root', "WHEN ir.id = qr.id THEN (ir.first_issued_at AT TIME ZONE 'UTC')::date")),
    ("M92", 'a correction sent ahead of its date is issued on its date only', 'S4h3',
     infn('due_date_delay_bill_day', 'WHEN d.own >= d.named THEN d.own', 'WHEN d.own >= d.named THEN i.invoice_date')),
    ("M93", 'later is told by the dates printed', 'S4l',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named THEN d.root\n                         WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN ir.invoice_date >= qr.invoice_date THEN d.root WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent WHEN i.invoice_date >= qr.invoice_date THEN d.own WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END')),
    ("M94", 'a later correction is told by the dates printed', 'S4m',
     infn('due_date_delay_bill_day', 'WHEN d.own >= d.named', 'WHEN i.invoice_date >= qr.invoice_date')),
    ("M95", 'a bill already sent counts as later by its printed date', 'S4n',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named', 'WHEN d.root >= d.named OR ir.invoice_date >= qr.invoice_date')),
    ("M96", "a delay reaches the customer's other premise", 'S3c',
     infn('due_date_delay_bill_day', ' AND i.location_id = q.location_id', '')),
    ("M97", 'a delay reaches a bill for another service', 'S3c2',
     infn('due_date_delay_bill_day', 'l.invoice_id = i.id AND l.service_type = q.service_type', 'l.invoice_id = i.id')),
    ("M98", 'a delay shortens a later due date', 'S3d',
     infn('invoice_due_date_as_of', 'v_due := greatest(v_due, v_last);', 'v_due := v_last;')),
    ("M99", 'an end reaches bills issued before it', 'S4b',
     infn('invoice_due_date_as_of', " AND (e.created_at AT TIME ZONE 'UTC')::date < v_day", '')),
    ("M100", 'an end reaches the bill of the day it is recorded', 'S4f',
     infn('invoice_due_date_as_of', "(e.created_at AT TIME ZONE 'UTC')::date < v_day", "(e.created_at AT TIME ZONE 'UTC')::date <= v_day")),
    ("M101", 'an end takes effect on the day it names, not the day it is recorded', 'S4b',
     infn('invoice_due_date_as_of', "(e.created_at AT TIME ZONE 'UTC')::date < v_day", 'e.occurred_on < v_day')),
    ("M102", 'an end read before it was recorded', 'S4c',
     infn('invoice_due_date_as_of', 'AND e.created_at <= p_recorded_at AND (e.created_at', 'AND (e.created_at')),
    ("M103", 'a one-bill request reaches the next bill', 'S5b',
     infn('due_date_delay_bill_day', "q.scope = 'this_and_later'", 'q.scope IS NOT NULL')),
    ("M104", "a delay does not follow the bill's correction", 'S3g',
     infn('due_date_delay_bill_day', 'WHEN ir.id = qr.id THEN', 'WHEN i.id = q.invoice_id THEN')),
    ("M105", "a correction delayed by its original's law", 'S10f',
     infn('invoice_due_date_as_of', '\'{"customer_class": "residential"}\'::jsonb, i.invoice_date);', '\'{"customer_class": "residential"}\'::jsonb, v_day);')),
    ("M106", 'a request made after the last day counts', 'S6b',
     infn('invoice_due_date_as_of', 'IF q.requested_on <= v_last THEN', 'IF true THEN')),
    ("M107", 'a request on the last day does not count', 'S6b',
     infn('invoice_due_date_as_of', 'IF q.requested_on <= v_last THEN', 'IF q.requested_on < v_last THEN')),
    ("M108", 'the printed date alone', 'S2d',
     infn('invoice_due_date_as_of', '    FOR q IN\n', '    RETURN v_due;\n    FOR q IN\n')),
    # ---- the citations (R4)
    ("M109", "judged on the correction's own day", 'D2f',
     infn('enforce_collections_decision_rule', 'i.id = public.invoice_lineage_root(d.invoice_id)', 'i.id = d.invoice_id')),
    ("M110", 'a rule cited in a later transaction', 'LR5',
     infn('enforce_collections_decision_rule', ' OR d.recorded_txid IS DISTINCT FROM txid_current()', '')),
    ("M111", 'a rule cited by another act', 'D4e',
     infn('enforce_collections_decision_rule', "IF d.act <> 'late_fee' THEN", 'IF false THEN')),
    ("M112", 'a service the bill does not carry', 'D3g',
     infn('enforce_collections_decision_rule', 'IF NOT v_service OR NOT v_state THEN', 'IF NOT v_state THEN')),
    ("M113", 'a state the premise is not in', 'D3h',
     infn('enforce_collections_decision_rule', 'IF NOT v_service OR NOT v_state THEN', 'IF NOT v_service THEN')),
    ("M114", 'a consolidated bill read without its children', 'D7b5',
     infn('enforce_collections_decision_rule', " OR (b.parent_invoice_id = d.invoice_id AND b.tenant_id = NEW.tenant_id AND b.status <> 'void' AND public.is_invoice_issued(b.status))", '')),
    ("M115", 'a bill naming no premise is refused', 'D7b9',
     infn('enforce_collections_decision_rule', 'coalesce(bool_or(s.state = NEW.state_code), true)', 'coalesce(bool_or(s.state = NEW.state_code), false)')),
    ("M116", 'any law row in force passes', 'D3a',
     infn('lateness_rules_cite', 'IF v_expected IS DISTINCT FROM p_rule_id THEN', 'IF false THEN')),
    ("M117", 'a law row not in force passes to the lookup, unlocked', 'LR1c',
     infn('lateness_rules_cite', '        PERFORM public.rule_row_cite(p_law_table, p_rule_id, p_on);\n', '')),
    ("M118", 'a tariff not in force, unlocked', 'D2a',
     infn('lateness_rules_cite', '        PERFORM public.rule_row_cite(p_tariff_table, p_tariff_id, p_on);\n', '')),
    ("M119", 'a tariff cited without its lock', 'LR1b',
     infn('lateness_rules_cite', '        PERFORM public.rule_row_cite(p_tariff_table, p_tariff_id, p_on);\n', '')),
    ("M120", "another class's tariff", 'D3c',
     infn('lateness_rules_cite', ' AND t.customer_class = $6', '')),
    ("M121", "another utility's tariff", 'D3f',
     infn('lateness_rules_cite', 'IF v_own IS DISTINCT FROM true THEN', 'IF v_own IS false THEN')),
    ("M122", 'no law cited', 'D1a',
     infn('enforce_late_fee_rules_cited', "        IF NOT FOUND THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('late-fee decision %s: no law row", "        IF false THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('late-fee decision %s: no law row")),
    ("M123", 'no tariff cited', 'D1b',
     infn('enforce_late_fee_rules_cited', "        IF NOT FOUND THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('late-fee decision %s: no tariff row", "        IF false THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('late-fee decision %s: no tariff row")),
    ("M124", 'law and tariff for two classes', 'D3d',
     infn('enforce_late_fee_rules_cited', 'IF (v_law.customer_class, v_law.system_kind, v_law.state_code) IS DISTINCT FROM (v_tariff.customer_class, v_tariff.system_kind, v_tariff.state_code) THEN', 'IF false THEN')),
    ("M125", 'law and tariff for two kinds of system', 'D3d2',
     infn('enforce_late_fee_rules_cited', '(v_law.customer_class, v_law.system_kind, v_law.state_code) IS DISTINCT FROM (v_tariff.customer_class, v_tariff.system_kind, v_tariff.state_code)', 'v_law.customer_class IS DISTINCT FROM v_tariff.customer_class')),
    ("M126", 'a fee on a tariff that charges none', 'D5d',
     infn('enforce_late_fee_rules_cited', "IF r_tariff.terms ->> 'charged' = 'yes' THEN", 'IF true THEN')),
    ("M127", 'a fee the law does not allow', 'D6b',
     infn('enforce_late_fee_rules_cited', 'ELSIF cardinality(v_loose) > 0 THEN', 'ELSIF false THEN')),
    ("M128", 'a cap lowered since the tariff was written', 'D6c',
     infn('enforce_late_fee_rules_cited', 'ELSIF cardinality(v_loose) > 0 THEN', "ELSIF cardinality(v_loose) > 0 AND r_law.terms #>> '{cap,kind}' = 'not_allowed' THEN")),
    ("M129", 'a fee recorded after the bill went out', 'D6d',
     infn('enforce_late_fee_rules_cited', 'IF NOT public.lateness_tariff_on_record(NEW.tenant_id, r_tariff.created_at, v_sent) THEN', 'IF false THEN')),
    ("M130", 'one service recorded late refuses the whole fee', 'D7b2a',
     infn('enforce_late_fee_rules_cited', "                v_barred := v_barred || format('%s: tariff row", "                RAISE EXCEPTION USING ERRCODE = 'check_violation', MESSAGE = 'late [R4j]'; v_barred := v_barred || format('%s: tariff row")),
    ("M131", 'one service that breaks its law refuses the whole fee', 'D7b2c',
     infn('enforce_late_fee_rules_cited', "                v_barred := v_barred || format('%s: the law", "                RAISE EXCEPTION USING ERRCODE = 'check_violation', MESSAGE = array_to_string(v_loose, '; ') || ' [R4f]'; v_barred := v_barred || format('%s: the law")),
    ("M132", "the correction's own sending counts", 'D9a2',
     infn('enforce_late_fee_rules_cited', 'i.id = public.invoice_lineage_root(NEW.invoice_id)', 'i.id = NEW.invoice_id')),
    ("M133", 'a moved go-live reopens the setup', 'D9b',
     infn('lateness_tariff_on_record', 'coalesce(w.go_live, t.cutover_date, ', 'coalesce(t.cutover_date, ')),
    ("M134", 'no exception for a fee entered during setup', 'D9c',
     infn('lateness_tariff_on_record', '        OR EXISTS (', '        OR false AND EXISTS (')),
    ("M135", 'no go-live day yet is not setup', 'D9d',
     infn('lateness_tariff_on_record', ", 'infinity'::date)", ')')),
    ("M136", 'a bill with no sending day takes any fee', 'D9b2',
     infn('lateness_tariff_on_record', 'coalesce(p_recorded_at <= p_sent_at, false)', 'coalesce(p_recorded_at <= p_sent_at, true)')),
    ("M137", 'a rule cited for a day to come', 'D9e',
     infn('enforce_collections_decision_rule', "IF NEW.governing_date > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN", 'IF false THEN')),
    ("M138", 'no decision on a bill dated today', 'D9b3',
     infn('enforce_collections_decision_rule', 'IF NEW.governing_date > (pg_catalog', 'IF NEW.governing_date >= (pg_catalog')),
    ("M139", 'a draft child needs its own rule', 'D7b10',
     infn('enforce_late_fee_rules_cited', ' AND public.is_invoice_issued(b.status)', '')),
    ("M140", 'a voided child needs its own rule', 'D7b11',
     infn('enforce_late_fee_rules_cited', "b.status <> 'void' AND public", 'public')),
    ("M141", 'a tariff of another service', 'D3i',
     infn('lateness_rules_cite', ' AND t.service_type = $3', '')),
    ("M142", 'a tariff of another state', 'D3j',
     infn('lateness_rules_cite', ' AND t.state_code = $5', '')),
    ("M143", 'a tariff of another kind of system', 'D3k',
     infn('lateness_rules_cite', ' AND t.system_kind = $4', '')),
    ("M144", 'one service that charges none refuses the whole fee', 'D7b2',
     infn('enforce_late_fee_rules_cited', 'IF v_fee = 0 THEN', 'IF v_fee < cardinality(v_services) THEN')),
    ("M145", 'only the first service is checked', 'D7b',
     infn('enforce_late_fee_rules_cited', "coalesce(array_agg(DISTINCT l.service_type ORDER BY l.service_type), '{}')", "coalesce((array_agg(DISTINCT l.service_type ORDER BY l.service_type))[1:1], '{}')")),
    ("M146", 'a general charge needs its own rule', 'D7b3',
     infn('enforce_late_fee_rules_cited', "\n       AND l.service_type <> 'general'", '')),
    ("M147", 'a bill of no service needs no rule', 'D7b4',
     infn('enforce_late_fee_rules_cited', "        v_services := ARRAY['general'];", '        RETURN NULL;')),
    ("M148", "a consolidated bill's children not asked for rules", 'D7b5',
     infn('enforce_late_fee_rules_cited', " OR (b.parent_invoice_id = NEW.invoice_id AND b.tenant_id = NEW.tenant_id AND b.status <> 'void' AND public.is_invoice_issued(b.status))", '')),
    ("M149", 'a citation of neither or both', 'D4a',
     rep('CHECK (num_nonnulls(late_fee_rule_id, late_fee_tariff_id) = 1)', 'CHECK (true)')),
    ("M150", 'the law cited twice', 'D4c',
     rep('CREATE UNIQUE INDEX collections_decision_rules_law_once ON public.collections_decision_rules (', 'CREATE INDEX collections_decision_rules_law_once ON public.collections_decision_rules (')),
    ("M151", 'the tariff cited twice', 'D4d',
     rep('CREATE UNIQUE INDEX collections_decision_rules_tariff_once ON public.collections_decision_rules (', 'CREATE INDEX collections_decision_rules_tariff_once ON public.collections_decision_rules (')),
    # ---- the plans (R5)
    ("M152", 'a plan activated citing nothing', 'P1b',
     infn('require_payment_plan_rules', 'IF num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN', 'IF false THEN')),
    ("M153", 'a plan activated with the law alone', 'P1c',
     infn('require_payment_plan_rules', 'IF num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN', 'IF num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 1 THEN')),
    ("M154", 'a load may cite one row', 'P6b2',
     infn('require_payment_plan_rules', 'IF num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN', 'IF NOT NEW.is_load AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN')),
    ("M155", 'a load may cite the law alone', 'P6b3',
     infn('require_payment_plan_rules', 'IF num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN', 'IF (NOT NEW.is_load OR t.plan_rule_id IS NULL) AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN')),
    ("M156", "a plan's rows not checked when written", 'P2a',
     rep('BEFORE INSERT OR UPDATE ON public.payment_plan_terms\n    FOR EACH', 'BEFORE INSERT ON public.payment_plan_terms\n    FOR EACH')),
    ("M157", "a plan's rows not judged again at activation", 'P5a',
     infn('require_payment_plan_rules', '    -- Judged again: while the plan', '    RETURN NEW;\n    -- Judged again: while the plan')),
    ("M158", 'a plan activated ahead of its first day', 'P5e',
     infn('require_payment_plan_rules', "IF v_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date AND", 'IF false AND')),
    ("M159", 'a load ahead of its day that cites nothing is refused', 'P6c',
     infn('require_payment_plan_rules', "IF v_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) > 0 THEN", "IF v_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN")),
    ("M160", 'a load ahead of its day that cites its rules', 'P6d',
     infn('require_payment_plan_rules', "IF v_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) > 0 THEN", "IF v_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) > 0 AND NOT NEW.is_load THEN")),
    ("M161", 'what a load cites is not judged', 'P6a',
     infn('require_payment_plan_rules', 'IF NEW.is_load AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) = 0 THEN', 'IF NEW.is_load THEN')),
    ("M162", "a load's tariff is not measured against its law", 'P6b',
     infn('require_payment_plan_rules', 'IF cardinality(v_bad) > 0 THEN', 'IF cardinality(v_bad) > 0 AND NOT NEW.is_load THEN')),
    ("M163", 'a plan cited during setup is activated after it', 'P6e0',
     infn('require_payment_plan_rules', 'IF t.rules_cited_on IS NULL AND NOT', 'IF false AND NOT')),
    ("M164", 'a plan tariff looser than the law since', 'P5f',
     infn('require_payment_plan_rules', 'IF cardinality(v_bad) > 0 THEN', 'IF false THEN')),
    ("M165", 'a plan dated back takes a replaced tariff', 'P5b',
     infn('enforce_payment_plan_rules', 'greatest(v_on, NEW.rules_cited_on)', 'v_on')),
    ("M166", "the caller's day of citation is kept", 'P5d',
     infn('enforce_payment_plan_rules', '        NEW.rules_cited_on := OLD.rules_cited_on;\n', '')),
    ("M167", 'terms written again after setup are not judged again', 'P6e',
     infn('enforce_payment_plan_rules', '(OLD.rules_cited_on IS NOT NULL OR public.tenant_load_window_open(NEW.tenant_id))', 'true')),
    ("M168", 'an edit during setup judges the citation again', 'P6b4',
     infn('enforce_payment_plan_rules', '(OLD.rules_cited_on IS NOT NULL OR public.tenant_load_window_open(NEW.tenant_id))', 'OLD.rules_cited_on IS NOT NULL')),
    ("M169", 'an edit after setup judges a dated citation again', 'P6f2',
     infn('enforce_payment_plan_rules', '(OLD.rules_cited_on IS NOT NULL OR public.tenant_load_window_open(NEW.tenant_id))', 'public.tenant_load_window_open(NEW.tenant_id)')),
    ("M170", 'the refusal of the first edit does not say why', 'P6e',
     infn('enforce_payment_plan_rules', '        IF v_same THEN', '        IF false THEN')),
    ("M171", 'a plan brought over is judged as if signed today', 'P5h',
     infn('enforce_payment_plan_rules', 'IF NOT public.tenant_load_window_open(NEW.tenant_id) THEN', 'IF true THEN')),
    ("M172", 'a cited plan row with no class', 'P4b',
     rep('        OR num_nonnulls(state_code, service_type, system_kind, customer_class) = 4)', '        OR true)')),
    # ---- the close floors
    ("M173", "the due-date law's floor counts requests only", 'LR8',
     infn('payment_due_rule_close_floor', 'WHERE a.proof_at IS NOT NULL AND', 'WHERE false AND')),
    ("M174", "the due-date law's floor counts voided bills", 'S10d',
     infn('payment_due_rule_close_floor', " AND i.status <> 'void'", '')),
    ("M175", "the due-date law's floor counts bills not issued", 'S10e',
     infn('payment_due_rule_close_floor', ' AND i.first_issued_at IS NOT NULL', '')),
    ("M176", "the due-date law's floor counts bills after the end", 'S10b',
     infn('payment_due_rule_close_floor', "           AND NOT EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = a.id AND e.event_type = 'ended'\n                              AND (e.created_at AT TIME ZONE 'UTC')::date < d.bill_day AND e.created_at <= greatest(a.proof_at, i.created_at))\n", '')),
    ("M177", "the due-date law's floor drops the bill of the day the end was recorded", 'S10b2',
     infn('payment_due_rule_close_floor', '::date < d.bill_day', '::date <= d.bill_day')),
    ("M178", "the late-fee tariff's floor gone", 'D8a',
     rep('WHERE c.late_fee_tariff_id = p_tariff_id $fn$', 'WHERE false $fn$')),
    ("M179", "the late-fee law's floor gone", 'D8c',
     rep('WHERE c.late_fee_rule_id = p_rule_id $fn$', 'WHERE false $fn$')),
    ("M180", "the plan tariff's floor gone", 'P6g',
     infn('payment_plan_tariff_close_floor', 'WHERE t.plan_tariff_id = p_tariff_id', 'WHERE false')),
    ("M181", 'a cancelled plan holds its tariff open', 'P5g',
     infn('payment_plan_tariff_close_floor', "v.to_status = 'active'", 'true')),
    ("M182", 'a cancelled plan holds its law open', 'P5g',
     infn('payment_plan_rule_close_floor', "v.to_status = 'active'", 'true')),
    ("M183", "the plan tariff's floor forgets the day it was cited", 'P6g',
     infn('payment_plan_tariff_close_floor', 'max(greatest(e.effective_start_date, t.rules_cited_on))', 'max(e.effective_start_date)')),
    ("M184", "the plan law's floor forgets the day it was cited", 'P6h',
     infn('payment_plan_rule_close_floor', 'max(greatest(e.effective_start_date, t.rules_cited_on))', 'max(e.effective_start_date)')),
    ("M185", "the plan law's floor gone", 'P6h',
     infn('payment_plan_rule_close_floor', 'WHERE t.plan_rule_id = p_rule_id', 'WHERE false')),
    # ---- grants, history, and the invariant
    ("M186", 'the application updates a citation', 'V11',
     tail('GRANT UPDATE ON public.collections_decision_rules TO tally_app;')),
    ("M187", 'the application writes the vocabulary', 'V10',
     tail('GRANT INSERT ON public.collections_customer_classes TO tally_app;')),
    ("M188", 'the core writes a calendar day', 'V12',
     tail('GRANT INSERT ON public.utility_calendar_days TO tally_core;')),
    ("M189", 'a citation edited by the owner', 'H5b',
     tail('DROP TRIGGER append_only ON public.collections_decision_rules;')),
    ("M190", 'a request edited by the owner', 'S9h',
     tail('DROP TRIGGER append_only ON public.due_date_delay_requests;')),
    ("M191", 'an event deleted by the owner', 'S9i',
     tail('DROP TRIGGER append_only ON public.due_date_delay_events;')),
    ("M192", 'a calendar entry edited by the owner', 'H5',
     tail('DROP TRIGGER append_only ON public.utility_calendar_days;')),
    ("M193", 'a citation truncated', 'H6',
     tail('DROP TRIGGER no_truncate ON public.collections_decision_rules;')),
    ("M194", "a utility sees another's requests", 'APPLY:due_date_delay_requests',
     tail('ALTER TABLE public.due_date_delay_requests DISABLE ROW LEVEL SECURITY;')),
    ("M195", 'the carried comment not reissued', 'H8',
     rep('comment reissued by v5.4.2-35', 'comment reissued')),
    ("M196", 'a bill sent after the customer asked is told by its dates alone', 'S4o',
     infn('due_date_delay_bill_day', 'WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN d.own >= d.named THEN d.own END')),
    ("M197", 'a bill sent later on the day they asked is left out', 'S4o2',
     infn('due_date_delay_bill_day', 'WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN d.own_sent > q.requested_on THEN d.own_sent END')),
    ("M198", 'a bill sent before the request was typed in is left out', 'S4o3',
     infn('due_date_delay_bill_day', 'WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END', 'WHEN s.root_at > q.created_at THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at THEN d.own_sent END')),
    ("M199", 'a correction sent after the customer asked is told by its dates alone', 'S4o4',
     infn('due_date_delay_bill_day', '\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent', '')),
    ("M200", 'any bill sent after the bill named is later', 'S4p',
     infn('due_date_delay_bill_day', 'd.root_sent > q.requested_on', "d.root_sent >= (qr.first_issued_at AT TIME ZONE 'UTC')::date")),
    ("M201", 'a bill sent after the customer asked counts from its printed date', 'S4q',
     infn('due_date_delay_bill_day', 'THEN d.root_sent', 'THEN d.root')),
    ("M202", 'a correction sent after the customer asked counts from its printed date', 'S4q2',
     infn('due_date_delay_bill_day', 'THEN d.own_sent END', 'THEN d.own END')),
    ("M203", 'a correction of a bill sent late is told by its own day first', 'S4r',
     infn('due_date_delay_bill_day', 'WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own', 'WHEN d.own >= d.named THEN d.own WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent')),
    ("M204", "a correction of a bill of the named bill's day is judged by its own", 'S4g2',
     infn('due_date_delay_bill_day', 'WHEN d.root >= d.named', 'WHEN d.root > d.named')),
    ("M205", 'the first edit where no profile covers today does not name the plan', 'P6e2',
     infn('enforce_payment_plan_rules', 'WHEN check_violation OR no_data_found THEN', 'WHEN check_violation THEN')),
    ("M206", 'every refused citation is told as a first edit', 'P6e3',
     infn('enforce_payment_plan_rules', '        IF v_same THEN', '        IF true THEN')),
    ("M207", 'a bill not yet sent is told by its dates alone', 'S4o5',
     infn('due_date_delay_bill_day', 'WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on', 'WHEN ir.first_issued_at IS NOT NULL AND (s.root_at > q.created_at OR d.root_sent > q.requested_on) THEN d.root_sent\n                         WHEN d.own >= d.named THEN d.own\n                         WHEN i.first_issued_at IS NOT NULL AND (s.own_at > q.created_at OR d.own_sent > q.requested_on)')),
    ("M208", 'a bill dated ahead and not yet sent counts from its printed date', 'S4h2',
     infn('due_date_delay_bill_day', "least(ir.invoice_date, (s.root_at AT TIME ZONE 'UTC')::date) AS root", "least(ir.invoice_date, (ir.first_issued_at AT TIME ZONE 'UTC')::date) AS root")),
    ("M209", 'a correction dated ahead and not yet sent counts from its printed date', 'S4h3',
     infn('due_date_delay_bill_day', "least(i.invoice_date, (s.own_at AT TIME ZONE 'UTC')::date) AS own", "least(i.invoice_date, (i.first_issued_at AT TIME ZONE 'UTC')::date) AS own")),
    ("M210", 'an original that never went out is read as if sent now', 'S4s',
     infn('due_date_delay_bill_day', 'CASE WHEN ir.id = i.id THEN coalesce(ir.first_issued_at, now()) ELSE ir.first_issued_at END', 'coalesce(ir.first_issued_at, now())')),
    ("M211", 'a correction not yet sent is told by its dates alone', 'S4o6',
     infn('due_date_delay_bill_day', 'WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on', 'WHEN i.first_issued_at IS NOT NULL AND (s.own_at > q.created_at OR d.own_sent > q.requested_on)')),
    ("M212", 'a correction sent later on the day they asked is left out', 'S4o7',
     infn('due_date_delay_bill_day', 'WHEN s.own_at > q.created_at OR d.own_sent', 'WHEN d.own_sent')),
    ("M213", 'a correction sent before the request was typed in is left out', 'S4o8',
     infn('due_date_delay_bill_day', ' OR d.own_sent > q.requested_on', '')),
    ("M214", 'a bill sent on the day they asked, before they did, is later', 'S4p2',
     infn('due_date_delay_bill_day', 'd.root_sent > q.requested_on', 'd.root_sent >= q.requested_on')),
    ("M215", 'a correction sent on the day they asked, before they did, is later', 'S4p2',
     infn('due_date_delay_bill_day', 'd.own_sent > q.requested_on', 'd.own_sent >= q.requested_on')),
]


def sh(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, input=inp, capture_output=True, text=True)


def sh_ordered(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    """stdout and stderr in one stream, in the order written."""
    return subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def runner(check: str) -> tuple[list[str], str | None, str]:
    """The command, its input, and the check's bare name."""
    if re.fullmatch(r"LR\d+[a-z0-9]*", check):
        return ["bash", str(HERE / "races/lateness-35.sh"), DB], None, check
    # A mutation that loops must report, not hang: a timeout is a MISS (ERROR before the named FAIL).
    return ["docker", "exec", "-i", "-e", "PGOPTIONS=-c statement_timeout=300s", "tally-pg", "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-q", "-o", "/dev/null", "-f", "-"], \
        (HERE / "battery-35.sql").read_text(), check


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
    for f in ("battery-35.sql", "races/lateness-35.sh"):
        text = (HERE / f).read_text()
        pat = r"pg_temp\.(?:ok|admits|undone|refuses_at|refuses_state)\(\s*'([^ ']+)" if f.endswith(".sql") else r'echo "(?:PASS|FAIL|BROKEN) (LR[0-9]+[a-z0-9]*)[ :]'
        labels = _re.findall(pat, text)
        dup = sorted(k for k, v in collections.Counter(labels).items() if v > 1)
        if f.endswith(".sql") and dup:
            print(f"SELFTEST FAIL: duplicate battery labels: {dup}")
            bad += 1
        else:
            print(f"labels: {f} {len(labels)} checks, unique" if not dup else f"labels: {f}: {len(set(labels))} distinct")
    # r5 (Codex r4 S1): the race script's producers, fed literal psql outputs.
    r = sh_ordered(["bash", str(HERE / "races/lateness-35.sh"), "--selftest"])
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
            # -35's invariant (and the carried -26 and -33 ones) pin every
            # function body, constraint and index, and would refuse every
            # behavioural mutation at apply. Such a mutation drops those three
            # calls; the battery's H9 to H11 still run them, after the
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
