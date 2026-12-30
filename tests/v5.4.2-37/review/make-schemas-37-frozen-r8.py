#!/usr/bin/env python3
"""Writes law/disconnect/disconnect.v1.schema.json and disconnect_tariff.v1.schema.json (v5.4.2-37).

Commit the two files only together with the patch that registers them:
lawfiles-17.sh W4 (in ci.sh) refuses a schema file the database does not know.
Run from the repository root: python3 tests/v5.4.2-37/make-schemas.py
"""
import json,copy
ref=lambda n:{"$ref":f"#/$defs/{n}"}
def obj(p,opt=()): return {"type":"object","additionalProperties":False,"required":[k for k in p if k not in opt],"properties":p}
const=lambda v:{"type":"string","const":v}
enum=lambda *v:{"type":"string","enum":sorted(v)}
integer=lambda a,b:{"type":"integer","minimum":a,"maximum":b}
boolean={"type":"boolean"}
def arr(i,mx,mn=None):
    d={"type":"array","items":i}
    if mn: d["minItems"]=mn
    d["maxItems"]=mx; d["uniqueItems"]=True
    return d
money={"type":"number","exclusiveMinimum":0,"maximum":1000000}
ACTS=("notice","disconnect_order","disconnect_execute")
def build(law):
    D={"citation":{"type":"string","pattern":"[A-Za-z0-9]"},"code":{"type":"string","pattern":"^[a-z][a-z0-9_]*$"}}
    cit={"citation":ref("citation")} if law else {}
    def part(name,variants):   # variants: {suffix: props}, each with a kind const; law adds citation, unverified, delegated
        v=dict(variants)
        names=[]
        for sfx,props in v.items():
            D[f"{name}_{sfx}"]=obj({**props,**cit}); names.append(f"{name}_{sfx}")
        if law: names+=["unverified","delegated"]
        D[name]={"oneOf":[ref(n) for n in names]}
    if law:
        for k in("unverified","delegated"): D[k]=obj({"kind":const(k),"note":ref("citation")})
    D["span"]=obj({"count":integer(1,365),"unit":enum("working_days","calendar_days")})
    D["good_no_limit"]=obj({"kind":const("no_limit")}); D["good_days"]=obj({"kind":const("days"),"days":integer(1,365)})
    D["step"]=obj({"id":ref("code"),"notice":enum("disconnection_notice","door_hanger"),
        "channels":arr(enum("mail","certified_mail","hand_delivery","door_hanger","email","text_message","portal"),7,1),
        "languages":arr(enum("en","es","vi","zh","ko","other"),6,1),
        "contents":arr(enum("cutoff_date","dispute_route","emergency_relief","termination_words","where_to_pay"),5),
        "wait":ref("span"),"wait_until":enum("cutoff","next_step"),"good_for":{"oneOf":[ref("good_no_limit"),ref("good_days")]}})
    steps={"type":"array","items":ref("step"),"minItems":1,"maxItems":12}
    none={"kind":const("none")}
    part("notices",{"rule" if law else "steps":{"kind":const("rule" if law else "steps"),"steps":steps},"none":none})
    part("earliest",{"after_delinquent":{"kind":const("after_delinquent"),"count":integer(1,365),"unit":enum("working_days","calendar_days")},
                     "after_due":{"kind":const("after_due"),"count":integer(1,365),"unit":enum("working_days","calendar_days")},
                     "day_of_month":{"kind":const("day_of_month"),"day":integer(1,28)},"none":none})
    part("closed_days",{"rule":{"kind":const("rule"),"staffed_that_day":boolean,"staffed_next_day":boolean,"barred_weekdays":arr(integer(1,7),7)},"none":none})
    fc={"forecast":enum("high","low"),"forecast_f":integer(-60,130),"forecast_hours":integer(1,240)}
    D["cold_at_or_below"]=obj({"kind":const("at_or_below"),"day_before_high_f":integer(-60,130),**fc})
    D["cold_forecast_only"]=obj({"kind":const("forecast_only"),**fc}); D["cold_none"]=obj(none)
    D["heat_advisory"]=obj({"kind":const("advisory"),"days_after":integer(0,30)}); D["heat_none"]=obj(none)
    D["season_all_year"]=obj({"kind":const("all_year")})
    D["season_window"]=obj({"kind":const("window"),"from_month":integer(1,12),"from_day":integer(1,31),"to_month":integer(1,12),"to_day":integer(1,31)})
    part("weather",{"rule":{"kind":const("rule"),"cold":{"oneOf":[ref("cold_at_or_below"),ref("cold_forecast_only"),ref("cold_none")]},
        "heat":{"oneOf":[ref("heat_advisory"),ref("heat_none")]},"season":{"oneOf":[ref("season_all_year"),ref("season_window")]}},"none":none})
    part("medical",{"rule":{"kind":const("rule"),"file_within":obj({"count":integer(0,365),"unit":enum("working_days","calendar_days"),"from":enum("delinquent_day","due_date","cutoff_date")}),
        "hold":obj({"days":integer(1,366),"from":enum("receipt","bill_issue"),"shorter_by_agreement":boolean}),"renewals":integer(0,24),"plan_required":boolean,"on_plan_breach":enum("hold_stands","hold_ends")},"none":none})
    part("pledge",{"rule":{"kind":const("rule"),"protects":enum("billing_period","pay_by_date","later_of_billing_period_and_pay_by_date"),"short_pledge":enum("no_protection","when_made_up_or_accepted","protects")},"none":none})
    debts=arr(enum("previous_occupant","merchandise","other_service","guarantor_unwritten","rate_error_over_six_months","faulty_meter","estimated_bill","late_charge_alone"),8)
    stops={a:arr(ref("code"),64) for a in ACTS}
    if law:
        part("debts",{"rule":{"kind":const("rule"),"codes":debts}}); part("stops",{"rule":{"kind":const("rule"),**stops}})
    else:
        D["debts"]=obj({"codes":debts}); D["stops"]=obj(stops)
    part("floor",{"amount":{"kind":const("amount"),"amount":money},"none":none})
    part("charge",{"flat":{"kind":const("flat"),"amount":money},"none":none})
    top={"citation":ref("citation"),**{p:ref(p) for p in("notices","earliest","closed_days","weather","medical","pledge","debts","stops","floor","charge")}}
    root=obj(top)
    if law:   # the template's rule: a law format can say the law leaves it all to the utility; disconnect_rules' own check refuses such a row
        D["law"]=obj({"governs":const("law"),**top})
        D["left_to_utility"]=obj({"governs":const("delegated_to_utility"),"citation":ref("citation"),"note":ref("citation")},("note",))
        root={"oneOf":[ref("law"),ref("left_to_utility")]}
    kind="disconnect" if law else "disconnect_tariff"
    return {"$schema":"https://json-schema.org/draft/2020-12/schema","$id":f"https://tally-utility/law/disconnect/{kind}.v1.schema.json",
      "title":"When service may be cut off, version 1" if law else "When a utility cuts off service, version 1",
      "description":("What the law requires before one customer class's service is cut off on one ground. Every part says its rule, that there is none, that nobody has read it (unverified), or that the law leaves it to the utility (delegated). A row that leaves the whole matter to the utility is refused by the table: a bankruptcy stops a cut-off of any customer."
        if law else "A utility's own rule for cutting off one customer class on one ground. Every part is stated; where there is none, it says none. It is refused where looser than the law that binds the utility."),
      **root,"$defs":D}
for law,n in((True,"disconnect"),(False,"disconnect_tariff")):
    open(f"law/disconnect/{n}.v1.schema.json","w").write(json.dumps(build(law),indent=2)+"\n")
