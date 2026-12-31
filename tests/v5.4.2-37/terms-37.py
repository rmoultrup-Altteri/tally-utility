#!/usr/bin/env python3
"""When service may be cut off, rule-terms v1: the document-format tests (v5.4.2-37).

Written BEFORE the two schemas in law/disconnect exist, so it fails first (T0).
As terms-35.py, whose T0-T3 come from terms-25.py's check_kind:
  T0  the schema file exists
  T1  the validator accepts the schema
  T2  every example is valid, and the database validator and a standard JSON
      Schema 2020-12 validator agree on it and on every single-edit mutation
  T3  every must-refuse document is rejected by BOTH, for the stated reason
Then T4: the Texas rows battery-37 pins (K1) are the committed examples.

Shapes v1 leaves out on purpose, each shown refused: an hour of the day
(Florida: none from noon Friday; Stinnett: 1:00 p.m.); a phone call as a step
(Pennsylvania); a winter ban by household income (Pennsylvania); a freeze rule
only for customers who signed a plan (Georgia); a notice that states no way it
is sent. That a nonpayment tariff has a written notice saying how to dispute
the bill (Ryan 2026-12-23) depends on the row's ground, so battery-37 F1 checks it.

usage: tools/law/.venv/bin/python tests/v5.4.2-37/terms-37.py
"""
from __future__ import annotations

import copy
import importlib.util
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _load(name: str, rel: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


t35 = _load("terms35", "tests/v5.4.2-35/terms-35.py")
t25, lawc, drop, setv, _plain = t35.t25, t35.lawc, t35.drop, t35.setv, t35._plain

LAW = ROOT / "law"
AREA = LAW / "disconnect"
STATES = LAW / "fixtures" / "disconnect-states" / "examples"

STEP = {"id": "n1", "notice": "disconnection_notice", "channels": ["mail", "hand_delivery"], "languages": ["en", "es"],
        "contents": ["cutoff_date", "dispute_route"], "wait": {"count": 5, "unit": "working_days"}, "wait_until": "cutoff", "good_for": {"kind": "no_limit"}}
COLD = {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}
MEDICAL = {"kind": "rule", "file_within": {"count": 5, "unit": "working_days", "from": "due_date"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": False},
           "renewals": 0, "plan_required": True, "on_plan_breach": "hold_stands"}
STOPS = {"notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay", "dispute"], "disconnect_execute": ["bankruptcy_stay", "weather_moratorium"]}

BASE_LAW = {
    "governs": "law", "citation": "16 TAC 7.45(4)",
    "notices": {"kind": "rule", "steps": [STEP], "citation": "x"},
    "earliest": {"kind": "after_due", "count": 5, "unit": "working_days", "citation": "x"},
    "closed_days": {"kind": "rule", "staffed_that_day": True, "staffed_next_day": True, "barred_weekdays": [], "citation": "x"},
    "weather": {"kind": "rule", "cold": COLD, "heat": {"kind": "none"}, "season": {"kind": "all_year"}, "citation": "x"},
    "medical": {**MEDICAL, "citation": "x"},
    "pledge": {"kind": "rule", "protects": "later_of_billing_period_and_pay_by_date", "short_pledge": "when_made_up_or_accepted", "citation": "x"},
    "debts": {"kind": "rule", "codes": ["previous_occupant"], "citation": "x"},
    "stops": {"kind": "rule", **STOPS, "citation": "x"},
    "floor": {"kind": "none", "citation": "x"},
    "charge": {"kind": "delegated", "note": "x"},
}
BASE_TARIFF = {
    "citation": "Battery tariff",
    "notices": {"kind": "steps", "steps": [STEP]},
    "earliest": {"kind": "after_due", "count": 5, "unit": "working_days"},
    "closed_days": {"kind": "rule", "staffed_that_day": True, "staffed_next_day": True, "barred_weekdays": [6, 7]},
    "weather": {"kind": "rule", "cold": COLD, "heat": {"kind": "advisory", "days_after": 2}, "season": {"kind": "all_year"}},
    "medical": MEDICAL,
    "pledge": {"kind": "rule", "protects": "later_of_billing_period_and_pay_by_date", "short_pledge": "protects"},
    "debts": {"codes": ["previous_occupant"]},
    "stops": STOPS,
    "floor": {"kind": "amount", "amount": 10},
    "charge": {"kind": "flat", "amount": 20},
}
PARTS = ["notices", "earliest", "closed_days", "weather", "medical", "pledge", "debts", "stops", "floor", "charge"]
S0 = ["notices", "steps", 0]

# What a law and a tariff refuse alike: the parts have one shape.
SHARED = [
    *[(f"a missing {p} part (absent is never none)", drop([p]), f"/{p}: required") for p in PARTS],
    ("an empty list of notices", setv(["notices", "steps"], []), "/notices/steps"),
    ("a step with no id (a decision cites it)", drop([*S0, "id"]), "/notices/steps/0/id: required"),
    ("a step of a kind that is not sent", setv([*S0, "notice"], "bill"), "/notices/steps/0/notice"),
    ("out: a phone call as a step (52 Pa. Code 56.93)", setv([*S0, "notice"], "phone_contact"), "/notices/steps/0/notice"),
    ("a step that names no channel", setv([*S0, "channels"], []), "/notices/steps/0/channels"),
    ("a channel that does not exist", setv([*S0, "channels"], ["pigeon"]), "/notices/steps/0/channels/0"),
    ("a step in no language", setv([*S0, "languages"], []), "/notices/steps/0/languages"),
    ("a language that does not exist", setv([*S0, "languages"], ["la"]), "/notices/steps/0/languages/0"),
    ("a step silent on its contents (an empty list is written)", drop([*S0, "contents"]), "/notices/steps/0/contents: required"),
    ("a wait with no unit (5 working days is not 5 days)", drop([*S0, "wait", "unit"]), "/notices/steps/0/wait/unit: required"),
    ("a wait in weeks", setv([*S0, "wait", "unit"], "weeks"), "/notices/steps/0/wait/unit"),
    ("a wait of nothing", setv([*S0, "wait", "count"], 0), "/notices/steps/0/wait/count"),
    ("a step silent on how long it stays good", drop([*S0, "good_for"]), "/notices/steps/0/good_for: required"),
    ("good for a number of days not given", setv([*S0, "good_for"], {"kind": "days"}), "/notices/steps/0/good_for/days: required"),
    ("no limit, with a stray count", setv([*S0, "good_for"], {"kind": "no_limit", "days": 60}), "/notices/steps/0/good_for/days: unknown key"),
    ("an earliest day with no unit", drop(["earliest", "unit"]), "/earliest/unit: required"),
    ("out: an hour of the day (Stinnett, 1:00 p.m.)", setv(["earliest", "hour"], 13), "/earliest/hour: unknown key"),
    ("a closed-day rule silent on the next day", drop(["closed_days", "staffed_next_day"]), "/closed_days/staffed_next_day: required"),
    ("weekday 8", setv(["closed_days", "barred_weekdays"], [8]), "/closed_days/barred_weekdays/0"),
    ("out: none from noon Friday (Florida 25-7.089(7))", setv(["closed_days", "from_hour"], 12), "/closed_days/from_hour: unknown key"),
    ("a weather rule silent on heat", drop(["weather", "heat"]), "/weather/heat: required"),
    ("a weather rule silent on its season", drop(["weather", "season"]), "/weather/season: required"),
    ("a cold test silent on the forecast's high or low", drop(["weather", "cold", "forecast"]), "/weather/cold/forecast: required"),
    ("a forecast of the average", setv(["weather", "cold", "forecast"], "average"), "/weather/cold/forecast"),
    ("a forecast over no stated hours", drop(["weather", "cold", "forecast_hours"]), "/weather/cold/forecast_hours: required"),
    ("a forecast-only test with a reading", setv(["weather", "cold"], {**COLD, "kind": "forecast_only"}), "/weather/cold/day_before_high_f: unknown key"),
    ("a heat advisory silent on the days after", setv(["weather", "heat"], {"kind": "advisory"}), "/weather/heat/days_after: required"),
    ("a season with no end", setv(["weather", "season"], {"kind": "window", "from_month": 11, "from_day": 15}), "/weather/season/to_month: required"),
    ("month 13", setv(["weather", "season"], {"kind": "window", "from_month": 13, "from_day": 1, "to_month": 3, "to_day": 1}), "/weather/season/from_month"),
    ("out: a winter ban by household income (52 Pa. Code 56.100)", setv(["weather", "income_limit"], 250), "/weather/income_limit: unknown key"),
    ("out: a freeze rule only for a customer who signed a plan (Ga. 515-3-3-.04)", setv(["weather", "requires_plan"], True), "/weather/requires_plan: unknown key"),
    ("a medical hold of no stated length", drop(["medical", "hold", "days"]), "/medical/hold/days: required"),
    ("a medical hold counted from nothing", drop(["medical", "hold", "from"]), "/medical/hold/from: required"),
    ("a medical hold silent on whether fewer days may be agreed", drop(["medical", "hold", "shorter_by_agreement"]), "/medical/hold/shorter_by_agreement: required"),
    ("a medical hold silent on its filing time", drop(["medical", "file_within"]), "/medical/file_within: required"),
    ("a medical hold silent on what a broken plan does", drop(["medical", "on_plan_breach"]), "/medical/on_plan_breach: required"),
    ("a pledge silent on a short one", drop(["pledge", "short_pledge"]), "/pledge/short_pledge: required"),
    ("a pledge good until nobody knows when", setv(["pledge", "protects"], "forever"), "/pledge/protects"),
    ("a debt that is not in the list", setv(["debts", "codes"], ["speeding_ticket"]), "/debts/codes/0"),
    ("a debt named twice", setv(["debts", "codes"], ["merchandise", "merchandise"]), "/debts/codes"),
    ("stops silent on an act", drop(["stops", "disconnect_execute"]), "/stops/disconnect_execute: required"),
    ("stops for an act that is not a cut-off's", setv(["stops", "late_fee"], []), "/stops/late_fee: unknown key"),
    ("a floor of no stated amount", setv(["floor"], {"kind": "amount", "citation": "x"}), "/floor/amount: required"),
]
LAW_REFUSE = SHARED + [
    ("a rule with no citation", drop(["closed_days", "citation"]), "/closed_days/citation: required"),
    ("an unread part that does not say what is unread", setv(["pledge"], {"kind": "unverified"}), "/pledge/note: required"),
    ("a part left to the utility, with terms", setv(["floor"], {"kind": "delegated", "note": "x", "amount": 5}), "/floor/amount: unknown key"),
    ("a whole delegation that also has parts (one with none is a form every law format has; the table refuses it, battery-37 F1d2)", setv(["governs"], "delegated_to_utility"), "/charge: unknown key"),
]
TARIFF_REFUSE = SHARED + [
    ("a governs key (a tariff is the utility's policy, not law)", setv(["governs"], "law"), "/governs: unknown key"),
    ("a part left to somebody else", setv(["weather"], {"kind": "delegated", "note": "x"}), "/weather/kind"),
    ("a part nobody has read", setv(["weather"], {"kind": "unverified", "note": "x"}), "/weather/kind"),
    ("a charge of nothing (none says that)", setv(["charge", "amount"], 0), "/charge/amount"),
    ("a charge as a percent", setv(["charge"], {"kind": "percent", "percent": 5}), "/charge/kind"),
    ("day 29 of the month, which February lacks", setv(["earliest"], {"kind": "day_of_month", "day": 29}), "/earliest/day"),
    ("no weather rule, with a stray test", setv(["weather"], {"kind": "none", "cold": COLD}), "/weather/cold: unknown key"),
]
KINDS = [
    ("disconnect", BASE_LAW, LAW_REFUSE, ('"day_before_high_f":32', '"day_before_high_f":32.0')),
    ("disconnect_tariff", BASE_TARIFF, TARIFF_REFUSE, ('"amount":20', '"amount":20.0')),
]
# battery-37 K1: (owners, class) -> the committed example it must equal
PINNED = {
    ("{cooperative,investor_owned}", "residential"): "disconnect.tx_residential.yaml",
    ("{municipal}", "residential"): "disconnect.tx_city_residential.yaml",
    ("{political_subdivision,special_district}", "residential"): "disconnect.tx_district_residential.yaml",
    ("{cooperative,investor_owned}", "small_commercial"): "disconnect.tx_small_commercial.yaml",
    ("{municipal}", "small_commercial"): "disconnect.tx_city.yaml",
    ("{political_subdivision,special_district}", "small_commercial"): "disconnect.tx_district.yaml",
    ("{cooperative,investor_owned}", "other"): "disconnect.tx_other.yaml",
    ("{municipal}", "other"): "disconnect.tx_city.yaml",
    ("{political_subdivision,special_district}", "other"): "disconnect.tx_district.yaml",
}


def check_pins(res) -> None:
    text = (Path(__file__).parent / "battery-37.sql").read_text()
    block = text[text.index("INSERT INTO k37 VALUES"):text.index("SELECT pg_temp.ok('K1")]
    rows = {(m[0], m[1]): json.loads(m[2].replace("''", "'")) for m in
            re.findall(r"\('(\{[^}]*\})', '(\w+)',\s*'(\{(?:[^']|'')*\})'\)", block, re.S)}
    std = json.loads(re.search(r"'F1a2 .*?'residential', '(\{.*\})'\)\);", text)[1].replace("''", "'"))
    doc = json.loads(json.dumps(lawc.load_yaml(AREA / "examples" / "disconnect_tariff.tx_standard.yaml"), default=str))
    (res.ok if _plain(doc) == _plain(std) else res.bad)("T4", "disconnect_tariff.tx_standard.yaml is the document battery-37 F1a2 writes")
    for key, name in PINNED.items():
        doc = json.loads(json.dumps(lawc.load_yaml(AREA / "examples" / name), default=str))
        if key not in rows:
            res.bad("T4", f"battery-37 pins no {key}")
        elif _plain(doc) != _plain(rows[key]):
            res.bad("T4", f"{name} is not the document battery-37 pins for {key}")
        else:
            res.ok("T4", f"{name} is the document battery-37 pins")


def main() -> int:
    res = t25.Result()
    for kind, base, refuse, number_case in KINDS:
        docs = sorted((AREA / "examples").glob(f"{kind}.*.yaml")) + sorted(STATES.glob(f"{kind}.*.yaml"))
        if not docs:
            res.bad(kind, "has no example documents")
        t25.check_kind(res, kind, AREA / f"{kind}.v1.schema.json", docs, copy.deepcopy(base), refuse, number_case)
    check_pins(res)
    print(f"{res.fails} failure(s)")
    return 1 if res.fails else 0


if __name__ == "__main__":
    sys.exit(main())
