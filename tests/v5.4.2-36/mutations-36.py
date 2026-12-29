#!/usr/bin/env python3
"""v5.4.2-36 — prove the -36 checks CATCH drift, not merely pass.

Each mutation alters a copy of the patch, applies it (strict: search_path ''
and function-body checking on) to a fresh clone of a base without -36
(M36_BASE, default tally), with TEMP revoked, and runs the script that owns the
named check:

  battery check (A B C D H)        battery-36.sql
  random families (X)              chains-36.sql
  APPLY:<phrase>                   the patch itself must refuse, with that phrase

CAUGHT only when the FIRST failure printed is the named check's (the -21
rule). A mutation an EARLIER check catches is reported as missed: its named
check is wrong, or a guard is redundant — fix the name or remove the
duplicate, never loosen the rule. Engine, classifier and self-test carried
from mutations-34.py; infn() confines an edit to one function's body.

    python3 tests/v5.4.2-36/mutations-36.py [--anchors] [M01 M12 ...]
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[2]
PATCH = Path(os.environ.get("PATCH36") or ROOT / "sql/v5.4.2-36-void-under-any-plan.sql")
HERE = ROOT / "tests/v5.4.2-36"
BASE = os.environ.get("M36_BASE", "tally")
DB = os.environ.get("M36_DB", "m36mut")  # one name per run: several runs may go side by side
INVARIANTS = ["assert_lateness_guard_invariants", "assert_seal_role_invariants"]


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
        j = min(k for k in (s.find("\n$$;\n", i), s.find("\n$fn$;\n", i)) if k > 0)
        body = s[i:j]
        assert body.count(old) == 1, f"mutation anchor not unique/found in {fn} ({body.count(old)}): {old[:90]!r}"
        return s[:i] + body.replace(old, new, 1) + s[j:]
    return m


DAY = "due_date_delay_bill_day"
FIRST = "least(fi.invoice_date, (s.first_at AT TIME ZONE 'UTC')::date) AS first"
NAMED = "least(fq.invoice_date, (fq.first_issued_at AT TIME ZONE 'UTC')::date) END AS named"
FI = "coalesce(public.invoice_lineage_first_issued(i.id), i.id) AS fi"
FQ = "coalesce(public.invoice_lineage_first_issued(q.invoice_id), q.invoice_id) AS fq"
FIRSTD = FIRST.removesuffix(" AS first")
ORIG = "(SELECT o.invoice_date FROM public.invoices o WHERE o.id = k.ir)"
QORIG = ORIG.replace("k.ir", "k.qr")
WALK = "invoice_lineage_first_issued"
WEND = "THEN f.floor END) AS sent) w)"
MEMO = "x.replaces_invoice_id = f.id AND x.invoice_type <> 'credit_memo'"
ORDER = "ORDER BY f.sent, f.n, f.day, f.id LIMIT 1"
CITE = "enforce_collections_decision_rule"
SENT = "SELECT i.first_issued_at INTO v_sent FROM public.invoices i WHERE i.id = public.invoice_lineage_first_issued(NEW.invoice_id);"


def up(start: str) -> str:
    """r2's: the first bill sent among a bill and those it replaces."""
    return f"""(WITH RECURSIVE c AS (
                             SELECT y.id, y.replaces_invoice_id AS up, y.first_issued_at AS sent, 0 AS n FROM public.invoices y WHERE y.id = {start}
                              UNION ALL
                             SELECT x.id, x.replaces_invoice_id, x.first_issued_at, c.n + 1 FROM c JOIN public.invoices x ON x.id = c.up WHERE c.n < 64)
                         SELECT c.id FROM c WHERE c.sent IS NOT NULL ORDER BY c.n DESC LIMIT 1)"""


MUTATIONS = [
    ("M01", "the ledger guard reads the run in one condition with the label again", "B1",
     infn("enforce_dry_run_no_ledger", "       AND NEW.reference_id IS NOT NULL THEN\n        IF EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.reference_id AND r.is_dry_run) THEN",
          "       AND NEW.reference_id IS NOT NULL\n       AND EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.reference_id AND r.is_dry_run) THEN\n        IF true THEN")),
    ("M02", "the reading guard reads the run in one condition with the change again", "B2",
     infn("enforce_dry_run_no_read_locks", " OLD.locked_by_billing_run_id THEN\n        IF EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.locked_by_billing_run_id AND r.is_dry_run) THEN",
          " OLD.locked_by_billing_run_id\n       AND EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.locked_by_billing_run_id AND r.is_dry_run) THEN\n        IF true THEN")),
    ("M03", "a ledger row may name a dry run", "A1", infn("enforce_dry_run_no_ledger", "AND r.is_dry_run)", "AND false)")),
    ("M04", "a ledger row may name no run at all", "A2", infn("enforce_dry_run_no_ledger", "AND r.is_dry_run)", ")")),
    ("M05", "a dry run may lock a reading", "A4", infn("enforce_dry_run_no_read_locks", "AND r.is_dry_run)", "AND false)")),
    ("M06", "a real run may not lock a reading (the one A5 locks)", "A5", infn("enforce_dry_run_no_read_locks", "AND r.is_dry_run)", "AND (r.is_dry_run OR OLD.reading_value = 60))")),
    ("M07", "the void's role is let read billing runs instead", "B4",
     tail("GRANT SELECT ON public.billing_runs TO tally_void;")),
    ("M08", "a copy counts from the date on the bill that never went out", "C1",
     infn(DAY, FIRST, "coalesce((SELECT o.invoice_date FROM public.invoices o WHERE o.id = k.ir AND o.first_issued_at IS NULL), " + FIRSTD + ") AS first")),
    ("M09", "the bill named counts from the date on its original that never went out", "C2",
     infn(DAY, "WHEN k.ir = k.qr THEN d.first", "WHEN k.ir = k.qr THEN " + ORIG)),
    ("M10", "the invariant keeps -35's fingerprint of the delay's day", "APPLY:have changed",
     lambda s: re.sub(r"('due_date_delay_bill_day\(uuid,uuid\) \|[^\n]*\| )[0-9a-f]{32}", r"\g<1>587840403db9e0c8a697574263a7bc40", s)),
    ("M11", "a second copy is measured by itself, not by the first bill that went out", "C5", infn(DAY, FI, "i.id AS fi")),
    ("M12", "the first bill sent is not asked whether it is later by the day it went out", "C6",
     infn(DAY, "                         WHEN s.first_at > q.created_at OR d.first_sent > q.requested_on THEN d.first_sent\n", "")),
    ("M13", "a second copy's own days no longer count", "C7",
     both(infn(DAY, "                         WHEN d.own >= d.named THEN d.own\n", ""),
          infn(DAY, "                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END", " END"))),
    ("M14", "the bill named counts from its never-sent original's date for later bills", "C8",
     infn(DAY, NAMED, "(SELECT least(o.invoice_date, (o.first_issued_at AT TIME ZONE 'UTC')::date) FROM public.invoices o WHERE o.id = k.qr) END AS named")),
    ("M15", "a second copy named counts from itself, not from the first bill that went out", "C9", infn(DAY, FQ, "q.invoice_id AS fq")),
    ("M16", "a request reaches a copy by the date on the bill that never went out", "C10",
     infn(DAY, "THEN CASE WHEN d.first >= d.named THEN", "THEN CASE WHEN " + ORIG + " >= d.named THEN")),
    ("M17", "the date on the bill that never went out counts where it is the earlier (r2)", "C11",
     infn(DAY, FIRST, "least(" + ORIG + ", " + FIRSTD + ") AS first")),
    ("M18", "the first bill sent is looked for only among those the bill replaces (r2)", "C12", infn(DAY, FI, "coalesce(" + up("i.id") + ", i.id) AS fi")),
    ("M19", "… and so for the bill named (r2)", "C13", infn(DAY, FQ, "coalesce(" + up("q.invoice_id") + ", q.invoice_id) AS fq")),
    ("M20", "a copy is tested by the day it went out, not by its date, where the bill never sent was dated later (r2)", "C14",
     infn(DAY, "THEN CASE WHEN d.first >= d.named THEN", "THEN CASE WHEN least(" + ORIG + ", d.first_sent) >= d.named THEN")),
    ("M21", "the bill named counts from the date on the bill never sent where that is the earlier (r2)", "C15",
     infn(DAY, NAMED, "least(" + QORIG + ", fq.invoice_date, (fq.first_issued_at AT TIME ZONE 'UTC')::date) END AS named")),
    ("M22", "a later copy reached by its own date counts from the first", "C16", infn(DAY, "WHEN d.own >= d.named THEN d.own\n", "WHEN d.own >= d.named THEN d.first\n")),
    ("M23", "the walk stops at the bills that replace the original directly", "C18", infn(WALK, WEND, WEND[:-1] + " WHERE f.n < 1)")),
    ("M24", "an original that went out is the first, though a copy went out before it (-35)", "C19", infn(WALK, ORDER, "ORDER BY f.n > 0, f.sent, f.n, f.day, f.id LIMIT 1")),
    ("M25", "a copy not yet sent is read by the date on the bill never sent", "C20", infn(DAY, FI, FI.replace(", i.id)", ", public.invoice_lineage_root(i.id))"))),
    ("M26", "the bill named counts only from the day it went out", "C21", infn(DAY, NAMED, "(fq.first_issued_at AT TIME ZONE 'UTC')::date END AS named")),
    ("M27", "the bill named counts only from its date", "C22", infn(DAY, NAMED, "fq.invoice_date END AS named")),
    ("M28", "of two copies sent at one instant, the one dated last is the first", "C23", infn(WALK, ORDER, "ORDER BY f.sent, f.n, f.day DESC, f.id LIMIT 1")),
    ("M29", "the nearest to the original is the first, not the first in time: the random families see it", "X1", infn(WALK, ORDER, "ORDER BY f.n, f.sent, f.day, f.id LIMIT 1")),
    ("M30", "the bill named counts from itself where two were sent at one instant", "C24",
     infn(DAY, FQ, "(SELECT CASE WHEN a.first_issued_at = b.first_issued_at THEN b.id ELSE a.id END FROM public.invoices a, public.invoices b WHERE a.id = public.invoice_lineage_first_issued(q.invoice_id) AND b.id = q.invoice_id) AS fq")),
    # A late fee on such a copy (r4).
    ("M31", "when a bill went out is read from an original that never did (-35)", "D2", infn("enforce_late_fee_rules_cited", SENT, SENT.replace("first_issued(", "root("))),
    ("M32", "the fee's day is refused while the date on a bill never sent is to come", "D3",
     infn(CITE, "IF NEW.governing_date > (", "IF greatest(NEW.governing_date, (SELECT o.invoice_date FROM public.invoices o WHERE o.id = public.invoice_lineage_root(d.invoice_id))) > (")),
    ("M33", "the fee is the one in force on the date of a bill never sent", "D4",
     infn(CITE, "    PERFORM public.lateness_rules_cite(", "    NEW.governing_date := least(NEW.governing_date, (SELECT o.invoice_date FROM public.invoices o WHERE o.id = public.invoice_lineage_root(d.invoice_id)));\n    PERFORM public.lateness_rules_cite(")),
    ("M34", "a second copy takes the fee in force on its own date", "D6",
     infn(CITE, "coalesce(public.invoice_lineage_first_issued(d.invoice_id), d.invoice_id)", "d.invoice_id")),
    ("M35", "a second copy may take a fee recorded after the first went out", "D7", infn("enforce_late_fee_rules_cited", SENT, SENT.replace("public.invoice_lineage_first_issued(NEW.invoice_id)", "NEW.invoice_id"))),
    ("M36", "a bill loaded as issued with no sending on record is one that never went out (r4)", "C27",
     both(infn(WALK, "THEN '-infinity'::timestamptz END", "THEN NULL::timestamptz END"), infn(WALK, "THEN f.floor END", "THEN NULL::timestamptz END"))),
    ("M37", "the application may not ask which bill went out first", "D9",
     rep("GRANT EXECUTE ON FUNCTION public.invoice_lineage_first_issued(uuid) TO tally_app, tally_core;", "GRANT EXECUTE ON FUNCTION public.invoice_lineage_first_issued(uuid) TO tally_core;")),
    # Round 5.
    ("M38", "a credit memo may be the first bill (r4)", "C25", infn(WALK, MEMO, "x.replaces_invoice_id = f.id")),
    ("M39", "… or a copy of one", "D11", both(infn(WALK, MEMO, "x.replaces_invoice_id = f.id"),
          infn(WALK, "WHERE f.sent IS NOT NULL ORDER", "WHERE f.sent IS NOT NULL AND (SELECT y.invoice_type FROM public.invoices y WHERE y.id = f.id) <> 'credit_memo' ORDER"))),
    ("M40", "the walk stops 64 levels down without saying so (r4)", "C29", infn(WALK, WEND, WEND[:-1] + " WHERE f.n < 64)")),
    ("M41", "… or 63 levels down", "C28", infn(WALK, WEND, WEND[:-1] + " WHERE f.n < 63)")),
    ("M42", "a family more than 64 levels deep is refused (r5), here one whose copies never went out", "C31",
     infn(WALK, "    RETURN v_first;", "    IF (WITH RECURSIVE g AS (SELECT v_root AS id, 0 AS n UNION ALL SELECT x.id, g.n + 1 FROM g JOIN public.invoices x ON x.replaces_invoice_id = g.id) SELECT max(n) FROM g) > 64 AND v_first = v_root THEN RAISE EXCEPTION 'too deep'; END IF;\n    RETURN v_first;")),
    ("M43", "a copy loaded with no sending on record, of a bill never sent, is one that never went out", "D16", infn(WALK, "THEN f.floor END", "THEN NULL::timestamptz END")),
    ("M44", "a reprint loaded with no sending on record comes before the bill it reprints", "D14", infn(WALK, "THEN f.floor END", "THEN '-infinity'::timestamptz END")),
    ("M45", "a loaded bill's fee is judged by the reprint's sending", "D12",
     infn("enforce_late_fee_rules_cited", SENT, SENT.replace("SELECT i.first_issued_at", "SELECT coalesce(i.first_issued_at, (SELECT min(x.first_issued_at) FROM public.invoices x WHERE x.replaces_invoice_id = i.id))"))),
    ("M46", "a reprint of a loaded bill is read as if the loaded bill went out now: the random families see it", "X1",
     infn(DAY, "CASE WHEN fi.id = i.id THEN coalesce(fi.first_issued_at, now()) ELSE fi.first_issued_at END", "coalesce(fi.first_issued_at, now())")),
    ("M47", "the first bill is joined on as a function of the bill asked about (r4): the application reads every bill", "X6",
     infn(DAY, "ON fi.id = k.fi", "ON fi.id = coalesce(public.invoice_lineage_first_issued(i.id), i.id)")),
    ("M48", "an original that was held takes its own fee, though its copy went out first", "D15",
     infn(CITE, "v_first := coalesce(public.invoice_lineage_first_issued(d.invoice_id), d.invoice_id)", "v_first := CASE WHEN public.invoice_lineage_root(d.invoice_id) = d.invoice_id THEN d.invoice_id ELSE public.invoice_lineage_first_issued(d.invoice_id) END")),
    # Round 6.
    ("M49", "a request naming a credit memo counts from a bill that went out after it (r5)", "C30",
     infn(DAY, "CASE WHEN n.first_issued_at < fq.first_issued_at THEN", "CASE WHEN false THEN")),
    ("M50", "the bill named always counts from itself", "C9", infn(DAY, "CASE WHEN n.first_issued_at < fq.first_issued_at THEN", "CASE WHEN true THEN")),
    ("M51", "the fee's day is read in one condition with the search (r5): the application reads every bill", "D17",
     infn(CITE, "WHERE i.id = v_first", "WHERE i.id = coalesce(public.invoice_lineage_first_issued(d.invoice_id), d.invoice_id)")),
    ("M52", "a credit memo that names no bill is the first of its family (r5)", "D18", infn(WALK, "WHERE o.id = v_root AND o.invoice_type <> 'credit_memo'", "WHERE o.id = v_root")),
    ("M53", "a copy cancelled before it went out is read as loaded: the random families see it", "X1", infn(WALK, "CASE WHEN x.status <> 'void' AND", "CASE WHEN")),
    ("M54", "a held copy is read as loaded: the random families see it", "X1", infn(WALK, "public.is_invoice_issued(x.status)", "x.status <> 'draft'")),
    ("M55", "a bill that went out and was then cancelled never went out: the random families see it", "X1",
     both(infn(WALK, "coalesce(o.first_issued_at, ", "coalesce(CASE WHEN o.status <> 'void' THEN o.first_issued_at END, "), infn(WALK, "coalesce(x.first_issued_at, ", "coalesce(CASE WHEN x.status <> 'void' THEN x.first_issued_at END, "))),
    # Round 7.
    ("M56", "the walk stops 100 levels down without saying so", "C33", infn(WALK, WEND, WEND[:-1] + " WHERE f.n < 100)")),
    ("M57", "the credit memo a request names keeps its own day", "C32", infn(DAY, "WHEN k.ir = k.qr THEN d.first", "WHEN k.ir = k.qr THEN CASE WHEN i.id = q.invoice_id THEN d.named ELSE d.first END")),
    ("M58", "a copy of a credit memo, named, does not count from itself", "C34", infn(DAY, "CASE WHEN n.first_issued_at < fq.first_issued_at THEN", "CASE WHEN n.first_issued_at < fq.first_issued_at AND n.invoice_type = 'credit_memo' THEN")),
]

def sh(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, input=inp, capture_output=True, text=True)


def sh_ordered(cmd: list[str], inp: str | None = None) -> subprocess.CompletedProcess:
    """stdout and stderr in one stream, in the order written."""
    return subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def runner(check: str) -> tuple[list[str], str | None, str]:
    """The command, its input, and the check's bare name."""
    # A mutation that loops must report, not hang: a timeout is a MISS (ERROR before the named FAIL).
    return ["docker", "exec", "-i", "-e", "PGOPTIONS=-c statement_timeout=300s", "tally-pg", "psql", "-U", "tally", "-d", DB, "-v", "ON_ERROR_STOP=1", "-q", "-o", "/dev/null", "-f", "-"], \
        (HERE / ("chains-36.sql" if check.startswith("X") else "battery-36.sql")).read_text(), check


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
    for f in ("battery-36.sql",):
        text = (HERE / f).read_text()
        pat = r"pg_temp\.(?:ok|admits|undone|refuses_at|refuses_state)\(\s*'([^ ']+)" if f.endswith(".sql") else r'echo "(?:PASS|FAIL|BROKEN) (LR[0-9]+[a-z0-9]*)[ :]'
        labels = _re.findall(pat, text)
        dup = sorted(k for k, v in collections.Counter(labels).items() if v > 1)
        if f.endswith(".sql") and dup:
            print(f"SELFTEST FAIL: duplicate battery labels: {dup}")
            bad += 1
        else:
            print(f"labels: {f} {len(labels)} checks, unique" if not dup else f"labels: {f}: {len(set(labels))} distinct")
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
            # Two invariants pin what these mutations break and would refuse them at
            # apply. A behavioural mutation drops those calls; the battery's H1 still
            # runs them, after the named checks, so one only they catch is missed.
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
