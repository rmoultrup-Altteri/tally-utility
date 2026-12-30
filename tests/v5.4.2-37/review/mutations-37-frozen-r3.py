#!/usr/bin/env python3
"""v5.4.2-37 — prove the -37 checks CATCH drift, not merely pass.

Each mutation alters a copy of the patch, applies it (strict: search_path ''
and function-body checking on) to a fresh clone of a base without -37
(M37_BASE, default tally), with TEMP revoked, and runs the script that owns the
named check:

  battery check (V K F N D W M L Q H)  battery-37.sql
  DR1-DR9                          races/disconnect-37.sh
  APPLY:<phrase>                   the patch itself must refuse, with that phrase

CAUGHT only when the FIRST failure printed is the named check's (the -21
rule). A mutation an EARLIER check catches is reported as missed: its named
check is wrong, or a guard is redundant — fix the name or remove the
duplicate, never loosen the rule. Engine, classifier and self-test carried
from mutations-34.py; infn() confines an edit to one function's body.

    python3 tests/v5.4.2-37/mutations-37.py [--anchors] [M01 M12 ...]
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[2]
PATCH = Path(os.environ.get("PATCH37") or ROOT / "sql/v5.4.2-37-cutoffs.sql")
HERE = ROOT / "tests/v5.4.2-37"
BASE = os.environ.get("M37_BASE", "tally")
DB = os.environ.get("M37_DB", "m37mut")  # one name per run: several runs may go side by side
INVARIANTS = ["assert_disconnect_guard_invariants", "assert_lateness_guard_invariants", "assert_communication_guard_invariants", "assert_enrollment_guard_invariants", "assert_collections_guard_invariants"]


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
    return rep("DO $$ BEGIN\n    PERFORM public.assert_disconnect_guard_invariants();",
               sql + "\nDO $$ BEGIN\n    PERFORM public.assert_disconnect_guard_invariants();")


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
    # ---- the documents and the comparison (F)
    ("M01", "a law row that leaves everything to the utility is stored", "F1d2", infn("disconnect_rule_insert_check", "IS DISTINCT FROM 'law'", "IS DISTINCT FROM p_row #>> '{terms,governs}'")),
    ("M03", "a stop that is not a condition", "F1h", infn("disconnect_terms_check", "WHERE NOT EXISTS (SELECT 1 FROM public.collections_conditions k", "WHERE false AND NOT EXISTS (SELECT 1 FROM public.collections_conditions k")),
    ("M04", "a nonpayment rule whose notice is silent on disputes", "F1d", infn("disconnect_tariff_insert_check", "p_row ->> 'ground' = 'nonpayment'", "p_row ->> 'ground' = 'x'")),
    ("M05", "a shorter wait than the law's", "F1b", infn("disconnect_tariff_compare", "(o.step #>> '{wait,count}')::numeric >= (s", "(o.step #>> '{wait,count}')::numeric + 1 >= (s")),
    ("M06", "working and calendar days ranked against each other", "F1b", infn("disconnect_tariff_compare", "AND o.step #>> '{wait,unit}' = s #>> '{wait,unit}'", "")),
    ("M07", "a language the law asks for, left out", "F1b", infn("disconnect_tariff_compare", "AND (o.step -> 'languages') @> (s -> 'languages')", "")),
    ("M08", "a way of sending the law does not allow", "F1b", infn("disconnect_tariff_compare", "AND (o.step -> 'channels') <@ (s -> 'channels')", "")),
    ("M09", "a forecast low over fewer hours", "F1b", infn("disconnect_tariff_compare", "WHEN 'low/low' THEN (tc ->> 'forecast_hours')::numeric >= (lc", "WHEN 'low/low' THEN (tc ->> 'forecast_hours')::numeric >= 0 * (lc")),
    ("M10", "a freeze rule for part of the year", "F1b", infn("disconnect_tariff_compare", "coalesce(public.disconnect_in_season(l -> 'season', m.md), true)", "false")),
    ("M11", "a shorter medical hold", "F1b", infn("disconnect_tariff_compare", "AND (t #>> '{hold,days}')::numeric >= (l #>> '{hold,days}')::numeric", "")),
    ("M12", "a form the comparison does not know", "F1p2", infn("disconnect_tariff_compare", "v_why := format('a form this comparison does not know (%s)', l);", "NULL;")),
    ("M13", "a law nobody has read, waved through", "F1m", infn("disconnect_tariff_compare", "IF l ->> 'kind' = 'unverified' THEN\n                v_why := format('unverified, so no rule can be measured against it: %s', l ->> 'note');", "IF l ->> 'kind' = 'unverified' THEN\n                NULL;")),
    ("M14", "a yesterday's-high test against a forecast-only law", "F2f", infn("disconnect_tariff_compare", "AND lc ->> 'kind' = 'at_or_below' AND (tc ->> 'day_before_high_f')::numeric >= (lc ->> 'day_before_high_f')::numeric", "AND (tc ->> 'day_before_high_f')::numeric >= coalesce((lc ->> 'day_before_high_f')::numeric, -999)")),
    # ---- the notice (N)
    ("M15", "approved contents edited", "N1c", infn("enforce_notice_contents", "OLD.status <> 'draft'", "false")),
    ("M16", "a thing no notice says", "N1d", infn("enforce_notice_contents", "IF v_bad IS NOT NULL OR", "IF")),
    ("M17", "one thing said twice", "N1e", infn("enforce_notice_contents", "cardinality(NEW.contents) <> (SELECT", "0 > (SELECT")),
    ("M18", "an eligible notice with no rules", "N2a", rep("WHEN (NEW.act IN ('notice', 'disconnect_order', 'disconnect_execute') AND NEW.outcome", "WHEN (NEW.act IN ('disconnect_order', 'disconnect_execute') AND NEW.outcome")),
    ("M19", "a cut-off notice that names no day", "N3a", rep("AND NEW.copies_communication_id IS NULL AND NOT NEW.is_load)\n", "AND NEW.copies_communication_id IS NULL AND NEW.is_load)\n")),
    ("M20", "a day before the notice was sent", "N3b", infn("enforce_disconnect_notice_fact", "NEW.cutoff_date < (c.sent_at", "NEW.cutoff_date + 9 < (c.sent_at")),
    ("M21", "a day named on a reminder", "N3c", infn("enforce_disconnect_notice_fact", "c.kind <> 'disconnection_notice' OR", "")),
    # ---- the citations (D1)
    ("M22", "no law row", "N2a", infn("enforce_disconnect_rules_cited", "AND c.disconnect_rule_id IS NOT NULL;\n        IF NOT FOUND THEN", "AND c.disconnect_rule_id IS NOT NULL;\n        IF false THEN")),
    ("M23", "no tariff row", "D1c", infn("enforce_disconnect_rules_cited", "AND c.disconnect_tariff_id IS NOT NULL;\n        IF NOT FOUND THEN", "AND c.disconnect_tariff_id IS NOT NULL;\n        CONTINUE WHEN NOT FOUND;\n        IF false THEN")),
    ("M24", "law and tariff for two classes", "D1g", infn("enforce_disconnect_rules_cited", "IF (v_law.customer_class, v_law.ground,", "IF false AND (v_law.customer_class, v_law.ground,")),
    ("M25", "a rule of another ground", "D1h", infn("disconnect_rules_cite", "l.customer_class, l.ground) IS DISTINCT FROM (p_state_code, p_service_type, p_customer_class, p_ground)", "l.customer_class) IS DISTINCT FROM (p_state_code, p_service_type, p_customer_class)")),
    ("M26", "a cut-off rule on a late fee", "D1i", infn("enforce_collections_decision_rule", "d.act NOT IN ('notice', 'disconnect_order', 'disconnect_execute')", "d.act IS NULL")),
    ("M27", "one of two services left out", "D1k", infn("disconnect_services", "SELECT array_agg(service_type ORDER BY service_type) FROM stopped", "SELECT (array_agg(service_type ORDER BY service_type))[1:1] FROM stopped")),
    ("M28", "a service the act would not stop", "D1l2", infn("enforce_collections_decision_rule", " OR (v_services <> '{}' AND NOT NEW.service_type = ANY (v_services))", "")),
    ("M29", "premises in another state", "D1l3", infn("enforce_collections_decision_rule", "s.state = NEW.state_code) THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('collections decision %s: it would stop", "s.state <> '') THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('collections decision %s: it would stop")),
    # ---- the sendings (D2, D4, D5)
    ("M30", "no sending for a step", "D2a", infn("enforce_disconnect_rules_cited", "IF v_count = 0 THEN\n                RAISE EXCEPTION USING\n                    MESSAGE = format('%s: no sending", "IF false THEN\n                RAISE EXCEPTION USING\n                    MESSAGE = format('%s: no sending")),
    ("M31", "another customer's notice", "D2b", infn("enforce_disconnect_rules_cited", "n.customer_id IS DISTINCT FROM NEW.customer_id OR n.location_id IS DISTINCT FROM NEW.location_id", "false")),
    ("M32", "a copy", "D2b", infn("enforce_disconnect_rules_cited", "IF n.copies_communication_id IS NOT NULL THEN", "IF false THEN")),
    ("M33", "a way of sending the step does not allow", "D2b", infn("enforce_disconnect_rules_cited", " OR NOT (s -> 'channels') ? n.channel THEN", " THEN")),
    ("M34", "a language not sent", "D2b", infn("disconnect_languages_missing", "AND (c.language = g.lang", "AND (true OR c.language = g.lang")),
    ("M35", "wording that lacks what the step requires", "D2b", infn("enforce_disconnect_rules_cited", "IF v_bad IS NOT NULL THEN\n                    RAISE EXCEPTION USING\n                        MESSAGE = format('%s: the wording", "IF false THEN\n                    RAISE EXCEPTION USING\n                        MESSAGE = format('%s: the wording")),
    ("M36", "a day short of the wait", "D2b", infn("enforce_disconnect_rules_cited", "v_day < (s #>> '{wait,count}')", "v_day + 1 < (s #>> '{wait,count}')")),
    ("M37", "a day more than the wait", "D2c", infn("enforce_disconnect_rules_cited", "v_day < (s #>> '{wait,count}')", "v_day <= (s #>> '{wait,count}')")),
    ("M38", "a step the rule does not have", "D2d", infn("enforce_disconnect_rules_cited", "AND NOT (x.service_type || '/' || x.step_id) = ANY (v_known);", "AND false;")),
    ("M39", "a sending after the day decided", "D2e", infn("enforce_disconnect_rules_cited", "IF v_day > NEW.evaluation_date THEN", "IF false THEN")),
    ("M40", "a cut-off before the day the notice names", "D2f", infn("enforce_disconnect_rules_cited", "v_named IS NULL OR (NEW.act = 'disconnect_execute' AND v_named > NEW.evaluation_date)", "v_named IS NULL")),
    ("M41", "… nor on that day", "D1k", infn("enforce_disconnect_rules_cited", "v_named > NEW.evaluation_date", "v_named >= NEW.evaluation_date")),
    ("M42", "the order held to the day named too", "D2h", infn("enforce_disconnect_rules_cited", "(NEW.act = 'disconnect_execute' AND v_named > NEW.evaluation_date)", "v_named > NEW.evaluation_date")),
    ("M43", "a notice cited by a late fee", "D2i", infn("enforce_collections_decision_notice", "d.act NOT IN ('disconnect_order', 'disconnect_execute')", "d.act IS NULL")),
    ("M44", "no days between two steps", "D2n2", infn("enforce_disconnect_rules_cited", "IF v_prior ->> 'wait_until' = 'next_step' AND v_first - v_gone < (v_prior", "IF false AND v_first - v_gone < (v_prior")),
    ("M45", "a nonpayment notice for a cut-off for danger", "D4f", infn("enforce_disconnect_rules_cited", "AND nr.service_type = v_service AND nr.ground = v_tariff.ground", "AND nr.service_type = v_service")),
    ("M46", "an exemption judged on the day decided, not sent", "D5f", infn("disconnect_languages_missing", "@> (c.sent_at AT TIME ZONE 'UTC')::date", "@> (now() AT TIME ZONE 'UTC')::date")),
    ("M47", "an exemption ended under a decision", "D5h2", infn("enforce_notice_exemption_unrelied", "IF cardinality(v_missing) > 0 THEN", "IF false THEN")),
    ("M48", "an exemption's end moved", "D5m", infn("enforce_notice_language_exemption", "OLD.effective_to IS NOT NULL OR", "")),
    # ---- the weather (W)
    ("M49", "a second reading that corrects nothing", "W1c", infn("enforce_weather_entry", "IF NEW.supersedes_id IS DISTINCT FROM v_live THEN", "IF NEW.supersedes_id <> v_live THEN")),
    ("M50", "a reading of a day not over", "W1d", infn("enforce_weather_entry", "(v_row ->> 'reading_date')::date < (pg_catalog.now()", "(v_row ->> 'reading_date')::date < 9 + (pg_catalog.now()")),
    ("M51", "no reading", "W2c", infn("enforce_disconnect_rules_cited", "IF v_count = 0 THEN\n                RAISE EXCEPTION USING\n                    MESSAGE = format('%s: its freeze rule asks for the high", "IF false THEN\n                RAISE EXCEPTION USING\n                    MESSAGE = format('%s: its freeze rule asks for the high")),
    ("M52", "no forecast", "W2b", infn("enforce_disconnect_rules_cited", "IF v_count = 0 THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('%s: its freeze rule asks for a forecast", "IF false THEN\n            RAISE EXCEPTION USING\n                MESSAGE = format('%s: its freeze rule asks for a forecast")),
    ("M53", "the high of another day", "W2e", infn("enforce_disconnect_rules_cited", "WHERE w.reading_date <> NEW.evaluation_date - 1", "WHERE false")),
    ("M54", "a stale forecast", "W2f", infn("enforce_disconnect_rules_cited", "NOT BETWEEN NEW.evaluation_date - 1 AND", "NOT BETWEEN NEW.evaluation_date - 5 AND")),
    ("M55", "a short forecast", "W2g", infn("enforce_disconnect_rules_cited", "OR w.hours < (v_cold ->> 'forecast_hours')::integer", "")),
    ("M56", "weather cited by a late fee", "W2k", infn("enforce_collections_decision_weather", "d.act NOT IN ('disconnect_order', 'disconnect_execute')", "d.act IS NULL")),
    ("M57", "a long forecast for a rule on the high", "W2l", infn("enforce_disconnect_rules_cited", "v_cold ->> 'forecast' = 'high' AND", "false AND")),
    ("M58", "a freeze rule asked out of season", "W2n", infn("enforce_disconnect_rules_cited", "OR NOT coalesce(public.disconnect_in_season(", "OR NOT coalesce(true OR public.disconnect_in_season(")),
    ("M59", "a corrected reading", "W3d", infn("enforce_collections_decision_weather", "IF v_next IS NOT NULL THEN", "IF false THEN")),
    ("M60", "a forecast not yet issued", "W3e", infn("enforce_weather_entry", "(v_row ->> 'issued_at')::timestamptz <= pg_catalog.now()", "(v_row ->> 'issued_at')::timestamptz <= pg_catalog.now() + interval '1 day'")),
    ("M61", "an advisory for a city", "W3f", infn("enforce_weather_entry", "AND p.kind_code = 'county'", "")),
    # ---- medical holds, pledges (M, L)
    ("M62", "a hold with no terms", "M1a", infn("require_medical_hold_terms", "IF NEW.is_load THEN", "IF true THEN")),
    ("M63", "a hold shorter than the rule's", "M1b", infn("require_medical_hold_terms", "IF t.hold_days < v_days\n", "IF false AND t.hold_days < v_days\n")),
    ("M64", "a statement to come", "M1c", infn("enforce_medical_hold_terms", "OR NEW.statement_received_on > v_today", "")),
    ("M65", "a hold that ends early", "M1d", infn("require_medical_hold_terms", "e.effective_end_date < v_in + t.hold_days", "false")),
    ("M66", "terms on something else", "M1f", infn("enforce_medical_hold_terms", "OR e.program_type <> 'medical_certificate'", "")),
    ("M67", "a rule closed under a hold", "M1i", infn("disconnect_tariff_close_floor", "WHERE t.disconnect_tariff_id = p_tariff_id", "WHERE false")),
    ("M68", "terms on a granted hold", "M1j", infn("enforce_medical_hold_terms", "OR e.status <> 'pending_application'", "")),
    ("M69", "a hold with terms retyped", "M1k", infn("enforce_medical_hold_type", "WHERE t.enrollment_id = OLD.id", "WHERE false")),
    ("M70", "a hold never granted holds a rule open", "M1l", infn("disconnect_tariff_close_floor", "\n            AND EXISTS (SELECT 1 FROM public.customer_program_enrollment_events v WHERE v.enrollment_id = t.enrollment_id AND v.to_status = 'active')", "")),
    ("M71", "a pledge with no received day", "L1a", infn("enforce_agency_pledge_received", "IF NEW.received_on IS NULL THEN", "IF false THEN")),
    ("M72", "a pledge received before it was made", "L1b", infn("enforce_agency_pledge_received", "NEW.received_on < NEW.pledged_on OR", "")),
    # ---- the rule of the day (Q)
    ("M73", "a rule closed under a decision", "Q1", infn("disconnect_tariff_close_floor", "WHERE c.disconnect_tariff_id = p_tariff_id", "WHERE false")),
    ("M74", "the rule of the day the notice went out", "D2o3", infn("enforce_collections_decision_rule", "NEW.governing_date := d.evaluation_date;\n        PERFORM", "NEW.governing_date := d.evaluation_date - 10;\n        PERFORM")),
    ("M75", "a notice past its days", "Q9", infn("enforce_disconnect_rules_cited", "s #>> '{good_for,kind}' = 'days'", "s #>> '{good_for,kind}' = 'weeks'")),
    ("M76", "a tariff the law has overtaken", "Q11", infn("enforce_disconnect_rules_cited", "IF cardinality(v_loose) > 0 THEN", "IF false THEN")),
    # ---- the invariant (H)
    ("M77", "the invariant blind to a trigger's mode", "H5a", infn("assert_disconnect_guard_invariants", "IF v_bad IS NOT NULL THEN\n        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 trigger", "IF false THEN\n        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 trigger")),
    ("M78", "a trigger left off ALWAYS", "APPLY:not ENABLE ALWAYS", rep("ALTER TABLE public.agency_pledges ENABLE ALWAYS TRIGGER enforce_agency_pledge_received;", "")),
    # ---- two sessions, and later transactions (DR)
    ("M79", "a decision that does not hold its rule", "DR1", infn("disconnect_rules_cite", "PERFORM public.rule_row_cite('public.disconnect_tariffs', p_tariff_id, p_on);", "NULL;")),
    ("M80", "a reading cited without its lock", "DR3", infn("enforce_collections_decision_weather", "PERFORM pg_advisory_xact_lock_shared(public.weather_lock_key(v_table, v_row));", "")),
    ("M81", "corrections with no lock", "DR3", infn("enforce_weather_entry", "PERFORM pg_advisory_xact_lock(public.weather_lock_key(TG_TABLE_NAME, v_row));", "")),
    ("M82", "an exemption not held by the decision", "DR5", infn("enforce_collections_decision_notice", "PERFORM 1 FROM public.notice_language_exemptions x WHERE x.tenant_id = NEW.tenant_id AND x.effective_to IS NULL ORDER BY x.id FOR SHARE;", "")),
    ("M83", "rules cited later", "DR7", infn("enforce_collections_decision_rule", "IF NOT FOUND OR d.recorded_txid IS DISTINCT FROM txid_current() THEN", "IF NOT FOUND THEN")),
    ("M84", "notices cited later", "DR7b", infn("enforce_collections_decision_notice", "IF NOT FOUND OR d.recorded_txid IS DISTINCT FROM txid_current() THEN", "IF NOT FOUND THEN")),
    ("M85", "a day named later", "N3e2", infn("enforce_disconnect_notice_fact", "IF c.recorded_at IS DISTINCT FROM pg_catalog.now() THEN", "IF false THEN")),
    # ---- r2: the three reviews' findings
    ("M86", "a protection left out of the list of stops", "F1q", infn("disconnect_terms_check", "    IF v_bad IS NOT NULL THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s: it states a protection", "    IF false THEN\n        RAISE EXCEPTION USING\n            MESSAGE = format('%s: it states a protection")),
    ("M87", "the weather asked of an order too", "F1a", infn("disconnect_terms_check", "AND (q.on_order OR a.act = 'disconnect_execute')", "AND (q.on_order OR a.act = 'disconnect_execute' OR p_what LIKE 'disconnect tariff%')")),
    ("M88", "a hold any customer may shorten, against a law that lets none", "F2i", infn("disconnect_tariff_compare", "AND ((l #> '{hold,shorter_by_agreement}') = 'true'::jsonb OR (t #> '{hold,shorter_by_agreement}') = 'false'::jsonb)", "")),
    ("M89", "the Texas city row silent on a senior's delay", "K1", rep(r'\"disconnect_execute\":[\"bankruptcy_stay\",\"elderly_due_date_delay\",\"non_disconnectable_debt\"]', r'\"disconnect_execute\":[\"bankruptcy_stay\",\"non_disconnectable_debt\"]')),
    ("M90", "a notice whose bill and meter disagree, with nothing cited", "N4b", infn("enforce_disconnect_rules_cited", "IF v_services IS NULL THEN", "IF false THEN")),
    ("M91", "a bill and a meter that disagree read as nobody knowing", "N4a", infn("disconnect_services", "WHEN EXISTS (SELECT 1 FROM silent) THEN '{}'::text[] END", "ELSE '{}'::text[] END")),
    ("M92", "a consolidated bill's gas at another premises", "N4d", infn("disconnect_services", "coalesce(b.location_id = p_decision.location_id, true) AS here", "true AS here")),
    ("M93", "a notice that named too early a day", "D2o", infn("enforce_disconnect_rules_cited", "IF (v_named - v_day + CASE WHEN (n.sent_at AT TIME ZONE 'UTC')::time < '10:00' THEN 1 ELSE 0 END) < v_wait THEN", "IF false THEN")),
    ("M94", "… measured by the rule of the day of the cut-off", "Q7", infn("enforce_disconnect_rules_cited", "END) < v_wait THEN", "END) < (s #>> '{wait,count}')::integer THEN")),
    ("M95", "a notice of a paid bill", "D2p", infn("enforce_disconnect_rules_cited", "WHERE b.id = n.invoice_id AND (b.status = 'void' OR (b.status = 'paid' AND v_tariff.ground = 'nonpayment'))", "WHERE b.id = n.invoice_id AND b.status = 'void'")),
    ("M96", "a notice of a voided bill", "D2p", infn("enforce_disconnect_rules_cited", "WHERE b.id = n.invoice_id AND (b.status = 'void' OR (b.status = 'paid' AND", "WHERE b.id = n.invoice_id AND ((b.status = 'paid' AND")),
    ("M97", "a notice from the old system", "D2q", infn("enforce_disconnect_rules_cited", "IF n.is_load THEN", "IF false THEN")),
    ("M98", "a notice that names no day", "D2r", infn("enforce_disconnect_rules_cited", "v_named IS NULL OR (NEW.act", "(NEW.act")),
    ("M99", "a notice about another meter", "D2s", infn("enforce_disconnect_rules_cited", " AND (nd.meter_id IS NULL OR nd.meter_id = NEW.meter_id)", "")),
    ("M100", "one notice for a second cut-off", "D3b", infn("enforce_disconnect_rules_cited", "IF public.disconnect_notice_used(n.id, NEW.id, NEW.meter_id) THEN", "IF false THEN")),
    ("M101", "a forecast whose hours have ended", "W2h2", infn("enforce_disconnect_rules_cited", "OR w.issued_at + make_interval(hours => w.hours) <", "OR w.issued_at + make_interval(hours => w.hours + 6) <")),
    ("M102", "a reading and a forecast of two places", "W2h4", infn("enforce_disconnect_rules_cited", "WHERE x.decision_id = NEW.id) > 1 THEN", "WHERE x.decision_id = NEW.id) > 2 THEN")),
    ("M103", "a hold shortened with nobody's agreement", "M1b", infn("require_medical_hold_terms", "AND (t.shorter_agreed_on IS NULL OR", "AND (")),
    ("M104", "a hold shortened where the rule lets nobody", "M1b5", infn("require_medical_hold_terms", "OR (v_tar #> '{hold,shorter_by_agreement}') IS DISTINCT FROM 'true'::jsonb)", ")")),
    ("M105", "an agreement on a day to come", "M1b3", infn("enforce_medical_hold_terms", "IF NEW.shorter_agreed_on > v_today THEN", "IF false THEN")),
    ("M106", "an agreement to shorten nothing", "M1b4", infn("require_medical_hold_terms", "IF t.shorter_agreed_on IS NOT NULL AND", "IF false AND")),
    ("M107", "a hold counted from the statement though the request came later", "M1d2", infn("require_medical_hold_terms", "v_in := greatest(t.request_received_on, t.statement_received_on);", "v_in := t.statement_received_on;")),
    ("M108", "a hold that starts late", "M1d4", infn("require_medical_hold_terms", "IF e.effective_start_date > v_in THEN", "IF false THEN")),
    ("M109", "a rule closed before the later request", "M1i2", infn("disconnect_tariff_close_floor", "max(greatest(t.request_received_on, t.statement_received_on))", "max(t.statement_received_on)")),
    ("M110", "a notice about another service", "D2t", infn("enforce_disconnect_rules_cited", "AND nr.service_type = v_service AND nr.ground", "AND nr.ground")),
    ("M111", "a rule cited where the bill and the meter disagree", "N4a", infn("enforce_collections_decision_rule", "IF v_services IS NULL OR (", "IF (")),
    # ---- r3
    ("M112", "a step renamed since: no wait found", "D2n", infn("enforce_disconnect_rules_cited", ", max((o.step #>> '{wait,count}')::integer)) INTO v_wait", ", NULL) INTO v_wait")),
    ("M113", "… the shortest of its kind", "D2o5", infn("enforce_disconnect_rules_cited", ", max((o.step #>> '{wait,count}')::integer)) INTO v_wait", ", min((o.step #>> '{wait,count}')::integer)) INTO v_wait")),
    ("M114", "… though its own name is there", "D2o6", infn("enforce_disconnect_rules_cited", " FILTER (WHERE o.step ->> 'id' = s ->> 'id')", "")),
    ("M115", "… of any kind", "D2o4", infn("enforce_disconnect_rules_cited", "\n                       AND o.step ->> 'notice' = n.kind;", ";")),
    ("M116", "a notice measured by the rule it was decided under", "D2o7", infn("enforce_disconnect_rules_cited", "AND daterange(nt.effective_from, nt.effective_to, '[)') @> v_day", "AND nt.id = nr.disconnect_tariff_id")),
    ("M117", "a notice sent when there was no rule", "D2o9", infn("enforce_disconnect_rules_cited", "IF v_wait IS NULL THEN", "IF false THEN")),
    ("M118", "an evening's sending counted a day short", "D2o11", infn("enforce_disconnect_rules_cited", "< '10:00' THEN 1 ELSE 0 END", "< '10:00' THEN 0 ELSE 0 END")),
    ("M119", "a day given to a sending at noon", "D2o10", infn("enforce_disconnect_rules_cited", "< '10:00' THEN 1 ELSE 0 END", "< '10:00' THEN 1 ELSE 1 END")),
    ("M120", "one sending for two steps", "D2n6", infn("enforce_disconnect_rules_cited", "IF n.id = ANY (v_used) THEN", "IF false THEN")),
    ("M121", "steps out of order, both waiting for the cut-off", "D2n5", infn("enforce_disconnect_rules_cited", "IF v_first < v_gone THEN", "IF false THEN")),
    ("M122", "the next step counted from the first sending", "D2n7", infn("enforce_disconnect_rules_cited", "v_gone := v_last;", "v_gone := v_first;")),
    ("M123", "every step waits for the next", "D2n4", infn("enforce_disconnect_rules_cited", "IF v_prior ->> 'wait_until' = 'next_step' AND ", "IF ")),
    ("M124", "a second visit on one notice, decided before the first", "D3e", infn("enforce_visit_notice_unused", "IF FOUND THEN", "IF false THEN")),
    ("M125", "an order refused for its own cut-off", "D3d", infn("disconnect_notice_used", "AND o.collections_decision_id IS DISTINCT FROM p_decision_id", "")),
    ("M126", "a meter set the day of the cut-off", "D3f", infn("disconnect_notice_used", "m.install_date <", "m.install_date <=")),
    ("M127", "one notice for all the meters at the premises", "D3g", infn("disconnect_notice_used", "AND (p_meter_id IS NULL OR", "AND (true OR p_meter_id IS NULL OR")),
    ("M128", "a consolidated bill's notice after the bill inside it is void or paid", "D2p3", infn("enforce_disconnect_rules_cited", "OR (SELECT count(*) > 0 AND", "OR (SELECT false AND")),
    ("M129", "a new notice of a bill voided inside a consolidated one", "N4f", infn("disconnect_services", " AND NOT EXISTS (SELECT 1 FROM child WHERE status = 'void')", "")),
    ("M130", "a consolidated bill's own line charges every premises", "N4d", infn("disconnect_services", "THEN b.id IN (SELECT c.id FROM child c WHERE c.status <> 'void')", "THEN b.id = p_decision.invoice_id OR b.id IN (SELECT c.id FROM child c WHERE c.status <> 'void')")),
    ("M131", "a paid bill ends its notice on every ground", "D2p4", infn("enforce_disconnect_rules_cited", "WHERE b.id = n.invoice_id AND (b.status = 'void' OR (b.status = 'paid' AND v_tariff.ground = 'nonpayment'))", "WHERE b.id = n.invoice_id AND (b.status = 'void' OR (b.status = 'paid'))")),
    ("M132", "another service's sending taken for this one's step", "D2t2", infn("enforce_disconnect_rules_cited", "AND x.service_type = v_service AND x.step_id", "AND x.step_id")),
    ("M133", "a hold shortened before it was asked for", "M1b7", infn("enforce_medical_hold_terms", "IF NEW.shorter_agreed_on < least(", "IF false AND NEW.shorter_agreed_on < least(")),
    ("M134", "a last notice that waits for a next one", "F1s", infn("disconnect_terms_check", "IF jsonb_path_query_first(", "IF false AND jsonb_path_query_first(")),
    ("M135", "a wait until the cut-off against a law's until the next notice", "F2j", infn("disconnect_tariff_compare", "AND (s ->> 'wait_until' = 'cutoff' OR o.step ->> 'wait_until' = 'next_step')", "")),
    ("M136", "a hold shortened where only the law forbids it", "Q12", infn("require_medical_hold_terms", "(v_law ->> 'kind' = 'rule' AND (v_law #> '{hold,shorter_by_agreement}') IS DISTINCT FROM 'true'::jsonb)", "false")),
    ("M137", "another service's Spanish notice", "D2t3", infn("disconnect_languages_missing", "AND n.service_type = r.service_type ", "")),
    ("M138", "two crews at once on one notice", "DR9", infn("enforce_visit_notice_unused", "IF FOUND THEN", "IF false THEN")),
]


def sh(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, input=inp, capture_output=True, text=True)


def sh_ordered(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    """stdout and stderr in one stream, in the order written."""
    return subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def runner(check: str) -> tuple[list[str], str | None, str]:
    """The command, its input, and the check's bare name."""
    if re.fullmatch(r"DR\d+[a-z0-9]*", check):
        return ["bash", str(HERE / "races/disconnect-37.sh"), DB], None, check
    # A mutation that loops must report, not hang: a timeout is a MISS (ERROR before the named FAIL).
    return ["docker", "exec", "-i", "-e", "PGOPTIONS=-c statement_timeout=300s", "tally-pg", "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-q", "-o", "/dev/null", "-f", "-"], \
        (HERE / "battery-37.sql").read_text(), check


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
    for f in ("battery-37.sql", "races/disconnect-37.sh"):
        text = (HERE / f).read_text()
        pat = r"pg_temp\.(?:ok|admits|undone|refuses_at|refuses_state)\(\s*'([^ ']+)" if f.endswith(".sql") else r'echo "(?:PASS|FAIL|BROKEN) (DR[0-9]+[a-z0-9]*)[ :]'
        labels = _re.findall(pat, text)
        dup = sorted(k for k, v in collections.Counter(labels).items() if v > 1)
        if f.endswith(".sql") and dup:
            print(f"SELFTEST FAIL: duplicate battery labels: {dup}")
            bad += 1
        else:
            print(f"labels: {f} {len(labels)} checks, unique" if not dup else f"labels: {f}: {len(set(labels))} distinct")
    # r5 (Codex r4 S1): the race script's producers, fed literal psql outputs.
    r = sh_ordered(["bash", str(HERE / "races/disconnect-37.sh"), "--selftest"])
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
            # -37's invariant (and the four carried) pin every
            # function body, constraint and index, and would refuse every
            # behavioural mutation at apply. Such a mutation drops those five
            # calls; the battery's H5 and H6 still run them, after the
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
