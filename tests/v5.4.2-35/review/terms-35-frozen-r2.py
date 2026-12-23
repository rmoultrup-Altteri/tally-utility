#!/usr/bin/env python3
"""What lateness costs, rule-terms v1: the document-format tests (v5.4.2-35).

Written BEFORE the six schemas in law/payment_due, law/late_fee and
law/payment_plan exist, so it fails first. For each kind, as terms-25.py
(whose check_kind it runs):
  T0  the schema file exists
  T1  the validator accepts the schema
  T2  every example is valid, and the database validator and a standard JSON
      Schema 2020-12 validator agree on it and on every single-edit mutation
  T3  every must-refuse document is rejected by BOTH, for the stated reason
Then T4: the Texas rows battery-35 pins (K1) are the committed examples, so
the two tests cannot drift apart.

Shapes v1 leaves out on purpose, each shown refused: a delay for people on SSI
(CPS); no late fee on a disputed estimated bill (52 Pa. Code 56.22(c)); no
penalty on the state as payer (16 TAC 25.28(b)); a penalty on a penalty; a
finance charge on a plan; a cut-off's flat charge inside the late fee.

usage: tools/law/.venv/bin/python tests/v5.4.2-35/terms-35.py
"""
from __future__ import annotations

import importlib.util
import json
import re
import sys
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("terms25", ROOT / "tests" / "v5.4.2-25" / "terms-25.py")
t25 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(t25)
lawc, drop, setv = t25.lawc, t25.drop, t25.setv

LAW = ROOT / "law"
STATES = LAW / "fixtures" / "lateness-states" / "examples"


def become(doc):
    """Replace the whole document."""
    return lambda d: (d.clear(), d.update(doc))


DELEGATED = {"governs": "delegated_to_utility", "citation": "Tex. Util. Code 101.003(7)", "note": "x"}

DUE = {
    "governs": "law", "citation": "16 TAC 7.45(4)(A)",
    "minimum_days": {"kind": "days", "days": 15, "citation": "16 TAC 7.45(4)(A)"},
    "delay_on_request": {"kind": "until_day", "minimum_age": 60, "until_day": 25, "scopes": ["one_bill", "this_and_later"],
                         "conditions": ["residential_customer", "occupies_entire_premises"], "citation": "Tex. Util. Code 182.002"},
}
DUE_REFUSE = [
    ("a missing minimum (absent is never none)", drop(["minimum_days"]), "/minimum_days: required"),
    ("a missing delay (absent is never none)", drop(["delay_on_request"]), "/delay_on_request: required"),
    ("a minimum with no day count", drop(["minimum_days", "days"]), "/minimum_days/days: required"),
    ("a minimum with no citation", drop(["minimum_days", "citation"]), "/minimum_days/citation: required"),
    ("no minimum, with a stray count", setv(["minimum_days"], {"kind": "none", "days": 15, "citation": "x"}), "/minimum_days/days: unknown key"),
    ("an unverified minimum that does not say what is unread", setv(["minimum_days"], {"kind": "unverified"}), "/minimum_days/note: required"),
    ("a delay with no last day", drop(["delay_on_request", "until_day"]), "/delay_on_request/until_day: required"),
    ("a delay with no age", drop(["delay_on_request", "minimum_age"]), "/delay_on_request/minimum_age: required"),
    ("a delay scope that does not exist", setv(["delay_on_request", "scopes"], ["forever"]), "/delay_on_request/scopes/0"),
    ("a delay condition that does not exist", setv(["delay_on_request", "conditions"], ["is_nice"]), "/delay_on_request/conditions/0"),
    ("a delegation with law fields", become({**DELEGATED, "minimum_days": {"kind": "none", "citation": "x"}}), "/minimum_days: unknown key"),
]
DUE_T = {"citation": "City of Brenham gas tariff", "due": {"kind": "days_after_issue", "days": 15}, "roll": "next_business_day"}
DUE_T_REFUSE = [
    ("out: a delay for people on SSI, wider than the law's (CPS)", setv(["delay_on_request"], {"groups": ["ssi_recipient"]}), "/delay_on_request: unknown key"),
    ("a governs key (a tariff is the utility's policy, not law)", setv(["governs"], "law"), "/governs: unknown key"),
    ("no roll stated", drop(["roll"]), "/roll: required"),
    ("a roll that does not exist", setv(["roll"], "previous_business_day"), "/roll"),
    ("due days with no count", drop(["due", "days"]), "/due/days: required"),
    ("due on issue (0 days)", setv(["due", "days"], 0), "/due/days"),
    ("a day of the month with no least number of days", setv(["due"], {"kind": "day_of_month", "day": 1}), "/due/at_least_days: required"),
    ("day 0 of the month", setv(["due"], {"kind": "day_of_month", "day": 0, "at_least_days": 15}), "/due/day"),
    ("day 29, which February lacks", setv(["due"], {"kind": "day_of_month", "day": 29, "at_least_days": 15}), "/due/day"),
    ("both ways at once", setv(["due", "day"], 1), "/due/day: unknown key"),
]

FEE = {
    "governs": "law", "citation": "52 Pa. Code 56.22",
    "cap": {"kind": "monthly", "percent_per_month": Decimal("1.5"), "percent_per_year": 18, "citation": "52 Pa. Code 56.22(a)"},
    "once_per_balance": {"required": False, "citation": "x"},
    "exempt_programs": {"codes": [], "citation": "x"},
}
FEE_REFUSE = [
    ("out: no fee on a disputed estimated bill (PA 56.22(c))", setv(["not_on"], ["disputed_estimated_bill"]), "/not_on: unknown key"),
    ("out: no penalty on the state as payer (16 TAC 25.28(b))", setv(["exempt_payers"], ["state"]), "/exempt_payers: unknown key"),
    ("a missing cap", drop(["cap"]), "/cap: required"),
    ("a monthly cap with no yearly one", drop(["cap", "percent_per_year"]), "/cap/percent_per_year: required"),
    ("a one-time cap with a monthly figure", setv(["cap"], {"kind": "one_time", "percent_per_month": 1, "citation": "x"}), "/cap/percent: required"),
    ("a fee not allowed, with a figure", setv(["cap"], {"kind": "not_allowed", "percent": 5, "citation": "x"}), "/cap/percent: unknown key"),
    ("a missing once-per-balance rule", drop(["once_per_balance"]), "/once_per_balance: required"),
    ("a missing exempt list", drop(["exempt_programs"]), "/exempt_programs: required"),
    ("an exempt list with no citation", drop(["exempt_programs", "citation"]), "/exempt_programs/citation: required"),
    ("a delegation with a cap", become({**DELEGATED, "cap": {"kind": "none", "citation": "x"}}), "/cap: unknown key"),
]
FEE_T = {
    "citation": "City of Stinnett fee schedule A7.000", "charged": "yes", "type": "penalty",
    "amount": {"kind": "percent", "percent": 10}, "base": {"kind": "full_amount_owed", "repeat": "each_month"},
    "attaches": {"kind": "days_after_due", "days": 1}, "exempt_programs": {"codes": []},
}
FEE_T_REFUSE = [
    ("everything owed, with no word on repeating (once or monthly is the utility's to say; Ryan 2026-11-22)", drop(["base", "repeat"]), "/base/repeat: required"),
    ("a repeat that does not exist", setv(["base", "repeat"], "weekly"), "/base/repeat"),
    ("the current bill only, with a repeat", setv(["base"], {"kind": "current_bill", "repeat": "once"}), "/base/repeat: unknown key"),
    ("out: a penalty on earlier penalties (it never compounds; Kyle 2026-11-05, answer 4)", setv(["base", "include_penalties"], True), "/base/include_penalties: unknown key"),
    ("no exempt list (an empty one is written, never omitted)", drop(["exempt_programs"]), "/exempt_programs: required"),
    ("an exempt list with no codes", setv(["exempt_programs"], {}), "/exempt_programs/codes: required"),
    ("no type (it decides the tax; Kyle 3b)", drop(["type"]), "/type: required"),
    ("a type that does not exist", setv(["type"], "interest"), "/type"),
    ("an amount kind that does not exist", setv(["amount", "kind"], "formula"), "/amount/kind"),
    ("a flat fee stated as a percent", setv(["amount"], {"kind": "flat", "percent": 5}), "/amount/amount: required"),
    ("a fee of nothing (charged: none says that)", setv(["amount", "percent"], 0), "/amount/percent"),
    ("over 100 percent", setv(["amount", "percent"], 101), "/amount/percent"),
    ("a fee that attaches on the due date itself", setv(["attaches", "days"], 0), "/attaches/days"),
    ("day 29 of the month", setv(["attaches"], {"kind": "day_of_month", "day": 29}), "/attaches/day"),
    ("out: a cut-off's flat charge as part of the late fee ($50, Fort Stockton)", setv(["service_order_charge"], 50), "/service_order_charge: unknown key"),
    ("no fee charged, yet an amount", become({"citation": "x", "charged": "none", "amount": {"kind": "percent", "percent": 5}}), "/amount: unknown key"),
    ("silence on whether a fee is charged", drop(["charged"]), "/charged"),
]

PLAN = {
    "governs": "law", "citation": "16 TAC 7.45(2)(D)(iv)",
    "one_time_penalty": {"kind": "percent", "percent": 5, "barred_on_utility_error": True, "citation": "16 TAC 7.45(2)(D)(iv)"},
    "finance_charge": {"kind": "not_allowed", "citation": "16 TAC 7.45(2)(D)(iv)"},
}
PLAN_REFUSE = [
    ("a penalty silent on the utility's own error", drop(["one_time_penalty", "barred_on_utility_error"]), "/one_time_penalty/barred_on_utility_error: required"),
    ("a penalty with no percent", drop(["one_time_penalty", "percent"]), "/one_time_penalty/percent: required"),
    ("a missing finance-charge rule", drop(["finance_charge"]), "/finance_charge: required"),
    ("a finance-charge kind that does not exist", setv(["finance_charge", "kind"], "sometimes"), "/finance_charge/kind"),
]
PLAN_T = {
    "citation": "Battery policy",
    "breach": {"missed_installments": 1, "new_arrears": {"kind": "over_amount", "amount": 25}, "late_current_bills": {"kind": "count", "count": 2, "months": 12}},
    "grace_days": 5, "on_breach": {"full_balance_due": True}, "one_time_penalty": {"kind": "none"},
}
PLAN_T_REFUSE = [
    ("no grace stated (0 is written, never omitted)", drop(["grace_days"]), "/grace_days: required"),
    ("a negative grace", setv(["grace_days"], -1), "/grace_days"),
    ("a plan no missed installment breaks", setv(["breach", "missed_installments"], 0), "/breach/missed_installments"),
    ("silence on new arrears", drop(["breach", "new_arrears"]), "/breach/new_arrears: required"),
    ("arrears over an amount, with no amount", drop(["breach", "new_arrears", "amount"]), "/breach/new_arrears/amount: required"),
    ("late bills counted over no period", drop(["breach", "late_current_bills", "months"]), "/breach/late_current_bills/months: required"),
    ("silence on what a breach does", drop(["on_breach"]), "/on_breach: required"),
    ("out: a finance charge", setv(["finance_charge"], {"kind": "percent_per_month", "percent": 1}), "/finance_charge: unknown key"),
]

# kind, folder, base, must-refuse cases, a number written non-canonically
KINDS = [
    ("payment_due", "payment_due", DUE, DUE_REFUSE, ('"days":15', '"days":15.0')),
    ("payment_due_tariff", "payment_due", DUE_T, DUE_T_REFUSE, ('"days":15', '"days":15.0')),
    ("late_fee", "late_fee", FEE, FEE_REFUSE, ('"percent_per_year":18', '"percent_per_year":18.0')),
    ("late_fee_tariff", "late_fee", FEE_T, FEE_T_REFUSE, ('"percent":10', '"percent":10.0')),
    ("payment_plan", "payment_plan", PLAN, PLAN_REFUSE, ('"percent":5', '"percent":5.0')),
    ("payment_plan_tariff", "payment_plan", PLAN_T, PLAN_T_REFUSE, ('"amount":25', '"amount":25.0')),
]
# battery-35 K1: (table, owners, class) -> the committed example it must equal
PINNED = {
    ("payment_due_rules", "{cooperative,investor_owned}", "residential"): "payment_due/examples/payment_due.tx_residential.yaml",
    ("payment_due_rules", "{municipal}", "residential"): "payment_due/examples/payment_due.tx_city_residential.yaml",
    ("payment_due_rules", "{political_subdivision,special_district}", "residential"): "payment_due/examples/payment_due.tx_district_residential.yaml",
    ("payment_plan_rules", "{cooperative,investor_owned}", "residential"): "payment_plan/examples/payment_plan.tx_residential.yaml",
}


def check_pins(res) -> None:
    text = (Path(__file__).parent / "battery-35.sql").read_text()
    block = text[text.index("INSERT INTO k35 VALUES"):text.index("SELECT pg_temp.ok('K1")]
    rows = {(m[0], m[1], m[2]): json.loads(m[3]) for m in
            re.findall(r"\('(\w+)', '(\{[^}]*\})', '(\w+)', DATE '[\d-]+',\s*'(\{.*?\})'\)", block, re.S)}
    for key, rel in PINNED.items():
        doc = json.loads(json.dumps(lawc.load_yaml(LAW / rel), default=str))
        if key not in rows:
            res.bad("T4", f"battery-35 pins no {key}")
        elif _plain(doc) != _plain(rows[key]):
            res.bad("T4", f"{rel} is not the document battery-35 pins for {key}")
        else:
            res.ok("T4", f"{rel} is the document battery-35 pins")


def _plain(x):
    """Scalars as text: the YAML loader leaves them untyped until a schema types them."""
    if isinstance(x, dict):
        return {k: _plain(v) for k, v in x.items()}
    if isinstance(x, list):
        return [_plain(v) for v in x]
    return str(x).lower()


def main() -> int:
    res = t25.Result()
    for kind, area, base, refuse, number_case in KINDS:
        docs = sorted((LAW / area / "examples").glob(f"{kind}.*.yaml")) + sorted(STATES.glob(f"{kind}.*.yaml"))
        if not docs:
            res.bad(kind, "has no example documents")
        t25.check_kind(res, kind, LAW / area / f"{kind}.v1.schema.json", docs, base, refuse, number_case)
    check_pins(res)
    print(f"{res.fails} failure(s)")
    return 1 if res.fails else 0


if __name__ == "__main__":
    sys.exit(main())
