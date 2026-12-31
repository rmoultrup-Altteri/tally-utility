-- ============================================================================
-- PATCH v5.4.2-37 — when service may be cut off (collections rules, wave 7,
-- second of two). r10, 2026-12-30 (Kyle's nine answers of 2026-12-30, and the answers to nine rounds of three reviews:
-- application/collections-rules-build-2026-12-23/v5.4.2-37-r2-plan.md, -r3-plan.md,
-- -r4-plan.md to -r10-plan.md). Money stream.
--
-- Authority: Ryan 2026-12-29 (the rule of the day of the cut-off governs),
-- 2026-12-23 (at least one written notice that says how to dispute the bill,
-- for a city too), 2026-11-25 (stated before go-live; a pledge's received
-- day). Kyle K-07, R-11, A-14, D9-2, Q-8, CCK-7.
-- Spec: application/collections-rules-build-2026-12-23/source-inventory.md;
-- design: application/collections-rules-build-2026-12-23/v5.4.2-37-design.md.
--
-- What it does
--   F  One rule family on the rule-terms convention (-17): disconnect_rules
--      (law) and disconnect_tariffs, keyed by customer class and ground
--      (disconnect_grounds). A document states the notices, the earliest day,
--      closed days, weather, medical holds, pledges, the debts that cannot
--      ground a cut-off, what stops each act, a floor and a charge. A tariff
--      looser than the law is refused. Nine Texas gas law rows, nonpayment
--      only, from law/disconnect/disconnect_rules.yaml.
--   R1 collections_decision_rules cites them too. An eligible notice, order or
--      execution cites one law and one tariff row for each service it would
--      stop, in force on its evaluation day.
--   R2 collections_decision_notices: the sendings an order or execution rests
--      on, by service, one or more for every step of its tariff. A step's days
--      run until the cut-off or until the next step, as it says (wait_until).
--      A crew's visit is refused on a notice a cut-off was carried out on.
--   R3 disconnect_notice_facts: the day a cut-off notice names, written with it.
--   R4 notice_template_versions.contents: what the wording says (notice_contents).
--   R5 weather_station_readings, weather_forecasts, heat_advisories (platform-
--      held, add-only) and collections_decision_weather: what a decision read.
--   R6 medical_hold_terms: what a hold was granted under, fixed when written.
--   R7 agency_pledges.received_on; agency_pledge_acceptances: a short pledge the
--      utility accepted.
--   R8 notice_language_exemptions: the Commission's leave to omit a language.
--
-- Refusals name their requirement in brackets.
--   F1a no notice, or none that says how to dispute the bill; F1b a stop that is
--   no condition; F1c a protection that stops nothing; F1d a law row that leaves it all to the utility;
--   F1e a last notice step that waits for a next one. R1a no law row; R1b no tariff row;
--   R1c not this customer's, utility's or ground's row; R1d not in force that
--   day; R1e a service not at the premises; R1f the act takes no cut-off rule;
--   R1g cited after its decision's transaction; R1h a tariff looser than the law
--   cited. R2a a step without its sending; R2b not a notice of this cut-off; R2c
--   a copy; R2d kind or channel; R2e language; R2f content; R2g the wait; R2h
--   sent after the day decided; R2i too old; R2j the act rests on no notice; R2k
--   steps out of order, or too close; R2l its bill is void or paid; R2m it has
--   served a cut-off already; R2n brought over from the old system;
--   R2o an agency's payment was returned after it went out; R2p a payment plan,
--   a medical hold or another hold the rule lists stood after it went out (a
--   bankruptcy: began after it); R2q it came back.
--   R3a no named day; R3b a day before the sending; R3c no such notice; R3d the
--   named day has not come; R3e written later than its notice; R3f the day it
--   names was too soon by the utility's rule of the day it was sent, or there
--   was no rule. R4 what wording
--   says. R5a no weather read; R5b corrected since; R5c another day, or too
--   short; R5d a correction names the live entry; R5e a day not over; R5f the
--   act reads no weather; R5g two stations. R6a no terms; R6b not a pending medical hold; R6c
--   shorter than the rule; R6d not in force, or not this customer's; R6e a day
--   to come; R6f ends too soon; R6g starts too late. R7a, R7b the received day; R7c an ended pledge, R7d the day
--   it was accepted. R8a an exemption a
--   decision rests on; R8b ended once.
--
-- Not done here (the core's): counting working days; judging the weather, and
--   which station answers for a premises; whether a pledge is enough; which
--   debts are carved out; that the class is the customer's; the customer's
--   local day; refusing go-live until each ground in use has a row; whether a
--   notice stands whose own decision has since been overtaken, or whose day
--   passed while a pledge, a dispute or any hold R2p does not read protected
--   the customer (Kyle 2026-12-30: it does not); whether a bankruptcy already
--   open when the notice went out still protects the debt (11 U.S.C. 366); who may record a language exemption,
--   and how far back.
--
-- Limits
--   L1. Days are UTC dates (-26 R1); the core applies local days. A notice sent
--       in a US evening is already dated tomorrow, so what refuses for good
--       (R3f) allows a sending before 10:00 UTC the day before, by that day's own
--       rule, and the days between two steps (R2k) are the most any US zone,
--       Puerto Rico to Hawaii, counts. Where no place's zone is loaded for the
--       premise's zone, the hour lost in spring can make them one day short: a
--       new notice mends it. R2g does not: it mends in a day.
--   L2. The days after a bill is due or delinquent run in full, and the cut-off
--       comes the day after the last; a notice's wait allows it on the last.
--       A wait or an age in days is a count of calendar days here: a wait in working
--       days is refused only when fewer calendar days than that have passed.
--   L3. Only nonpayment has law rows, and only Texas gas. A cut-off on any other
--       ground, or of any other service, waits for its row: a premises with gas
--       and water is cut off by naming the gas meter. A safety shut-off is
--       another order type and needs no collections decision (-26).
--   L4. A notice brought over from the old system has no approved wording and no
--       named day, and no cut-off rests on it whatever was entered with it: the
--       utility sends its own.
--   L5. An eligible decision does not cite an advisory it did not find: the core
--       says there was none.
--   L6. Where a hold's length counts from the bill's issue, its end is not
--       checked: the terms do not name the bill.
--   L7. An entry is stamped when its transaction begins (-35 L8).
--   L8. A decision is checked once, at commit or where its transaction asks
--       earlier. What is cited after that, in the same transaction, is recorded
--       and not checked: it can add a wrong citation, never replace a missing one.
--   L9. A notice is bound to its bill, not to the debt a cut-off is for: an order
--       or a cut-off names no bill.
--   L10. A tariff row is not closed on or before a day a notice it governs went
--       out (close floor: the earliest day it may have been, L1), but a day with no rule can be given one later, and a
--       sending does not wait for a close under way. The core moves no rule's
--       dates under notices in the mail.
--   L11. A visit is refused where another cut-off on its notice is already
--       recorded, whichever came first on the clock.
--   L12. R3f measures each step alone, by the step the decision says it was.
--   L13. A return being recorded while a cut-off is decided (R2o), or a
--       plan, a hold or a notice's return (R2p, R2q), is not waited for: the decision reads what is there, and the core reads again on the day.
--
-- Tests. battery-37 (tests/v5.4.2-37), terms-37.py, races/disconnect-37.sh.
--   Invariant lists: tests/v5.4.2-37/fill-manifest.py.
--
-- PRECONDITION. v5.4.2-36 applied. Applied by a superuser, under READ
--   COMMITTED. A second run finds disconnect_rules and skips the whole patch.
-- ============================================================================

SELECT to_regclass('public.disconnect_rules') IS NOT NULL AS already \gset
\if :already
DO $$ BEGIN RAISE NOTICE 'v5.4.2-37: already applied (disconnect_rules exists); nothing to do'; END $$;
\else
BEGIN;

DO $$
BEGIN
    IF pg_catalog.to_regprocedure('public.invoice_lineage_first_issued(uuid)') IS NULL THEN
        RAISE EXCEPTION USING MESSAGE = 'v5.4.2-37 needs v5.4.2-36 (invoice_lineage_first_issued does not exist)', ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
END $$;


-- ----------------------------------------------------------------------------
-- 1. Two vocabularies: why service is cut off, and what a notice can say
-- ----------------------------------------------------------------------------
CREATE TABLE public.disconnect_grounds (
    ground_code text NOT NULL,
    description text NOT NULL,
    source_note text NOT NULL,
    CONSTRAINT disconnect_grounds_pkey PRIMARY KEY (ground_code),
    CONSTRAINT disconnect_grounds_code_check CHECK (ground_code ~ '^[a-z][a-z0-9_]*$'),
    CONSTRAINT disconnect_grounds_source_note_check CHECK (source_note ~ '[[:alnum:]]')
);
INSERT INTO public.disconnect_grounds (ground_code, description, source_note) VALUES
    ('nonpayment', 'A bill past due and unpaid', '16 TAC 7.45(4)(C)'),
    ('deposit_not_made', 'A deposit, or a guarantee in its place, not given', '16 TAC 7.45(4)(D); no law row yet'),
    ('rule_violation', 'A broken service rule, after an attempt to notify and time to remedy', '16 TAC 7.45(4)(D); no law row yet'),
    ('tampering', 'The utility''s equipment tampered with, or service taken without leave', '16 TAC 7.45(4)(D); no law row yet'),
    ('dangerous_condition', 'A known danger, for as long as it lasts', '16 TAC 7.45(4)(D)(iv): without notice; no law row yet'),
    ('customer_request', 'The customer asked for service to end', 'The customer''s own act; no law row yet');
COMMENT ON TABLE public.disconnect_grounds IS
    'v5.4.2-37 (F). Why service may be cut off: the key ground of disconnect_rules and disconnect_tariffs, since the rules differ by it. A ground with no law row can have no tariff row, so nothing is cut off on it. Platform-held; never edited or deleted.';

CREATE TABLE public.notice_contents (
    content_code text NOT NULL,
    description  text NOT NULL,
    CONSTRAINT notice_contents_pkey PRIMARY KEY (content_code),
    CONSTRAINT notice_contents_code_check CHECK (content_code ~ '^[a-z][a-z0-9_]*$')
);
INSERT INTO public.notice_contents (content_code, description) VALUES
    ('termination_words', 'The words Termination Notice, or similar, prominently displayed'),
    ('cutoff_date', 'The day service will be cut off'),
    ('where_to_pay', 'Where and when payment can be made'),
    ('emergency_relief', 'How to ask for help, or for relief in an illness'),
    ('dispute_route', 'How to dispute the bill');
COMMENT ON TABLE public.notice_contents IS
    'v5.4.2-37 (R4). What the wording of a notice can say, as notice_template_versions.contents lists it and a notice step of a cut-off rule requires it. Platform-held; never edited or deleted.';

DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['disconnect_grounds', 'notice_contents'] LOOP
        EXECUTE format('CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER append_only', t);
        EXECUTE format('CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER no_truncate', t);
        EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, tally_app, tally_core', t);
        EXECUTE format('GRANT SELECT ON public.%I TO tally_app, tally_core', t);
    END LOOP;
END $$;


-- ----------------------------------------------------------------------------
-- 2. The two kinds
-- ----------------------------------------------------------------------------
-- The schema texts are the committed files, embedded verbatim; CI compares
-- them (lawfiles W4).
DO $kinds$
BEGIN
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('disconnect', 1, 'law', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/disconnect/disconnect.v1.schema.json",
  "title": "When service may be cut off, version 1",
  "description": "What the law requires before one customer class's service is cut off on one ground. Every part says its rule, that there is none, that nobody has read it (unverified), or that the law leaves it to the utility (delegated). A row that leaves the whole matter to the utility is refused by the table: a bankruptcy stops a cut-off of any customer.",
  "oneOf": [
    {
      "$ref": "#/$defs/law"
    },
    {
      "$ref": "#/$defs/left_to_utility"
    }
  ],
  "$defs": {
    "citation": {
      "type": "string",
      "pattern": "[A-Za-z0-9]"
    },
    "code": {
      "type": "string",
      "pattern": "^[a-z][a-z0-9_]*$"
    },
    "unverified": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "note"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "unverified"
        },
        "note": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "delegated": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "note"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "delegated"
        },
        "note": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "span": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "count",
        "unit"
      ],
      "properties": {
        "count": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        },
        "unit": {
          "type": "string",
          "enum": [
            "calendar_days",
            "working_days"
          ]
        }
      }
    },
    "good_no_limit": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "no_limit"
        }
      }
    },
    "good_days": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "days"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "days"
        },
        "days": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        }
      }
    },
    "step": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "id",
        "notice",
        "channels",
        "languages",
        "contents",
        "wait",
        "wait_until",
        "good_for"
      ],
      "properties": {
        "id": {
          "$ref": "#/$defs/code"
        },
        "notice": {
          "type": "string",
          "enum": [
            "disconnection_notice",
            "door_hanger"
          ]
        },
        "channels": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "certified_mail",
              "door_hanger",
              "email",
              "hand_delivery",
              "mail",
              "portal",
              "text_message"
            ]
          },
          "minItems": 1,
          "maxItems": 7,
          "uniqueItems": true
        },
        "languages": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "en",
              "es",
              "ko",
              "other",
              "vi",
              "zh"
            ]
          },
          "minItems": 1,
          "maxItems": 6,
          "uniqueItems": true
        },
        "contents": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "cutoff_date",
              "dispute_route",
              "emergency_relief",
              "termination_words",
              "where_to_pay"
            ]
          },
          "maxItems": 5,
          "uniqueItems": true
        },
        "wait": {
          "$ref": "#/$defs/span"
        },
        "wait_until": {
          "type": "string",
          "enum": [
            "cutoff",
            "next_step"
          ]
        },
        "good_for": {
          "oneOf": [
            {
              "$ref": "#/$defs/good_no_limit"
            },
            {
              "$ref": "#/$defs/good_days"
            }
          ]
        }
      }
    },
    "notices_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "steps",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "steps": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/step"
          },
          "minItems": 1,
          "maxItems": 12
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "notices_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "notices": {
      "oneOf": [
        {
          "$ref": "#/$defs/notices_rule"
        },
        {
          "$ref": "#/$defs/notices_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "earliest_after_delinquent": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "count",
        "unit",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "after_delinquent"
        },
        "count": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        },
        "unit": {
          "type": "string",
          "enum": [
            "calendar_days",
            "working_days"
          ]
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "earliest_after_due": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "count",
        "unit",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "after_due"
        },
        "count": {
          "type": "integer",
          "minimum": 0,
          "maximum": 365
        },
        "unit": {
          "type": "string",
          "enum": [
            "calendar_days",
            "working_days"
          ]
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "earliest_day_of_month": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "day",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "day_of_month"
        },
        "day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 28
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "earliest_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "earliest": {
      "oneOf": [
        {
          "$ref": "#/$defs/earliest_after_delinquent"
        },
        {
          "$ref": "#/$defs/earliest_after_due"
        },
        {
          "$ref": "#/$defs/earliest_day_of_month"
        },
        {
          "$ref": "#/$defs/earliest_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "closed_days_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "staffed_that_day",
        "staffed_next_day",
        "barred_weekdays",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "staffed_that_day": {
          "type": "boolean"
        },
        "staffed_next_day": {
          "type": "boolean"
        },
        "barred_weekdays": {
          "type": "array",
          "items": {
            "type": "integer",
            "minimum": 1,
            "maximum": 7
          },
          "maxItems": 7,
          "uniqueItems": true
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "closed_days_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "closed_days": {
      "oneOf": [
        {
          "$ref": "#/$defs/closed_days_rule"
        },
        {
          "$ref": "#/$defs/closed_days_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "cold_at_or_below": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "day_before_high_f",
        "forecast",
        "forecast_f",
        "forecast_hours"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "at_or_below"
        },
        "day_before_high_f": {
          "type": "integer",
          "minimum": -60,
          "maximum": 130
        },
        "forecast": {
          "type": "string",
          "enum": [
            "high",
            "low"
          ]
        },
        "forecast_f": {
          "type": "integer",
          "minimum": -60,
          "maximum": 130
        },
        "forecast_hours": {
          "type": "integer",
          "minimum": 1,
          "maximum": 240
        }
      }
    },
    "cold_forecast_only": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "forecast",
        "forecast_f",
        "forecast_hours"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "forecast_only"
        },
        "forecast": {
          "type": "string",
          "enum": [
            "high",
            "low"
          ]
        },
        "forecast_f": {
          "type": "integer",
          "minimum": -60,
          "maximum": 130
        },
        "forecast_hours": {
          "type": "integer",
          "minimum": 1,
          "maximum": 240
        }
      }
    },
    "cold_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "heat_advisory": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "days_after"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "advisory"
        },
        "days_after": {
          "type": "integer",
          "minimum": 0,
          "maximum": 30
        }
      }
    },
    "heat_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "season_all_year": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "all_year"
        }
      }
    },
    "season_window": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "from_month",
        "from_day",
        "to_month",
        "to_day"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "window"
        },
        "from_month": {
          "type": "integer",
          "minimum": 1,
          "maximum": 12
        },
        "from_day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 31
        },
        "to_month": {
          "type": "integer",
          "minimum": 1,
          "maximum": 12
        },
        "to_day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 31
        }
      }
    },
    "weather_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "cold",
        "heat",
        "season",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "cold": {
          "oneOf": [
            {
              "$ref": "#/$defs/cold_at_or_below"
            },
            {
              "$ref": "#/$defs/cold_forecast_only"
            },
            {
              "$ref": "#/$defs/cold_none"
            }
          ]
        },
        "heat": {
          "oneOf": [
            {
              "$ref": "#/$defs/heat_advisory"
            },
            {
              "$ref": "#/$defs/heat_none"
            }
          ]
        },
        "season": {
          "oneOf": [
            {
              "$ref": "#/$defs/season_all_year"
            },
            {
              "$ref": "#/$defs/season_window"
            }
          ]
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "weather_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "weather": {
      "oneOf": [
        {
          "$ref": "#/$defs/weather_rule"
        },
        {
          "$ref": "#/$defs/weather_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "medical_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "file_within",
        "hold",
        "renewals",
        "plan_required",
        "on_plan_breach",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "file_within": {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "count",
            "unit",
            "from"
          ],
          "properties": {
            "count": {
              "type": "integer",
              "minimum": 0,
              "maximum": 365
            },
            "unit": {
              "type": "string",
              "enum": [
                "calendar_days",
                "working_days"
              ]
            },
            "from": {
              "type": "string",
              "enum": [
                "cutoff_date",
                "delinquent_day",
                "due_date"
              ]
            }
          }
        },
        "hold": {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "days",
            "from",
            "shorter_by_agreement"
          ],
          "properties": {
            "days": {
              "type": "integer",
              "minimum": 1,
              "maximum": 366
            },
            "from": {
              "type": "string",
              "enum": [
                "bill_issue",
                "receipt"
              ]
            },
            "shorter_by_agreement": {
              "type": "boolean"
            }
          }
        },
        "renewals": {
          "type": "integer",
          "minimum": 0,
          "maximum": 24
        },
        "plan_required": {
          "type": "boolean"
        },
        "on_plan_breach": {
          "type": "string",
          "enum": [
            "hold_ends",
            "hold_stands"
          ]
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "medical_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "medical": {
      "oneOf": [
        {
          "$ref": "#/$defs/medical_rule"
        },
        {
          "$ref": "#/$defs/medical_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "pledge_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "protects",
        "short_pledge",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "protects": {
          "type": "string",
          "enum": [
            "billing_period",
            "later_of_billing_period_and_pay_by_date",
            "pay_by_date"
          ]
        },
        "short_pledge": {
          "type": "string",
          "enum": [
            "no_protection",
            "protects",
            "when_made_up_or_accepted"
          ]
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "pledge_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "pledge": {
      "oneOf": [
        {
          "$ref": "#/$defs/pledge_rule"
        },
        {
          "$ref": "#/$defs/pledge_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "debts_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "codes",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "codes": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "estimated_bill",
              "faulty_meter",
              "guarantor_unwritten",
              "late_charge_alone",
              "merchandise",
              "other_service",
              "previous_occupant",
              "rate_error_over_six_months"
            ]
          },
          "maxItems": 8,
          "uniqueItems": true
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "debts": {
      "oneOf": [
        {
          "$ref": "#/$defs/debts_rule"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "stops_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "notice",
        "disconnect_order",
        "disconnect_execute",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "notice": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/code"
          },
          "maxItems": 64,
          "uniqueItems": true
        },
        "disconnect_order": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/code"
          },
          "maxItems": 64,
          "uniqueItems": true
        },
        "disconnect_execute": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/code"
          },
          "maxItems": 64,
          "uniqueItems": true
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "stops": {
      "oneOf": [
        {
          "$ref": "#/$defs/stops_rule"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "floor_amount": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "amount",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "amount"
        },
        "amount": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 1000000
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "floor_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "floor": {
      "oneOf": [
        {
          "$ref": "#/$defs/floor_amount"
        },
        {
          "$ref": "#/$defs/floor_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "charge_flat": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "amount",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "flat"
        },
        "amount": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 1000000
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "charge_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "charge": {
      "oneOf": [
        {
          "$ref": "#/$defs/charge_flat"
        },
        {
          "$ref": "#/$defs/charge_none"
        },
        {
          "$ref": "#/$defs/unverified"
        },
        {
          "$ref": "#/$defs/delegated"
        }
      ]
    },
    "law": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "governs",
        "citation",
        "notices",
        "earliest",
        "closed_days",
        "weather",
        "medical",
        "pledge",
        "debts",
        "stops",
        "floor",
        "charge"
      ],
      "properties": {
        "governs": {
          "type": "string",
          "const": "law"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "notices": {
          "$ref": "#/$defs/notices"
        },
        "earliest": {
          "$ref": "#/$defs/earliest"
        },
        "closed_days": {
          "$ref": "#/$defs/closed_days"
        },
        "weather": {
          "$ref": "#/$defs/weather"
        },
        "medical": {
          "$ref": "#/$defs/medical"
        },
        "pledge": {
          "$ref": "#/$defs/pledge"
        },
        "debts": {
          "$ref": "#/$defs/debts"
        },
        "stops": {
          "$ref": "#/$defs/stops"
        },
        "floor": {
          "$ref": "#/$defs/floor"
        },
        "charge": {
          "$ref": "#/$defs/charge"
        }
      }
    },
    "left_to_utility": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "governs",
        "citation"
      ],
      "properties": {
        "governs": {
          "type": "string",
          "const": "delegated_to_utility"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "note": {
          "$ref": "#/$defs/citation"
        }
      }
    }
  }
}$schema$::jsonb, DATE '2026-12-29',
            'When service may be cut off: what a state''s law requires, for one customer class and ground; each part a rule, none, unverified or left to the utility',
            'law/disconnect/disconnect.v1.schema.json');
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('disconnect_tariff', 1, 'tariff', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/disconnect/disconnect_tariff.v1.schema.json",
  "title": "When a utility cuts off service, version 1",
  "description": "A utility's own rule for cutting off one customer class on one ground. Every part is stated; where there is none, it says none. It is refused where looser than the law that binds the utility.",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "citation",
    "notices",
    "earliest",
    "closed_days",
    "weather",
    "medical",
    "pledge",
    "debts",
    "stops",
    "floor",
    "charge"
  ],
  "properties": {
    "citation": {
      "$ref": "#/$defs/citation"
    },
    "notices": {
      "$ref": "#/$defs/notices"
    },
    "earliest": {
      "$ref": "#/$defs/earliest"
    },
    "closed_days": {
      "$ref": "#/$defs/closed_days"
    },
    "weather": {
      "$ref": "#/$defs/weather"
    },
    "medical": {
      "$ref": "#/$defs/medical"
    },
    "pledge": {
      "$ref": "#/$defs/pledge"
    },
    "debts": {
      "$ref": "#/$defs/debts"
    },
    "stops": {
      "$ref": "#/$defs/stops"
    },
    "floor": {
      "$ref": "#/$defs/floor"
    },
    "charge": {
      "$ref": "#/$defs/charge"
    }
  },
  "$defs": {
    "citation": {
      "type": "string",
      "pattern": "[A-Za-z0-9]"
    },
    "code": {
      "type": "string",
      "pattern": "^[a-z][a-z0-9_]*$"
    },
    "span": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "count",
        "unit"
      ],
      "properties": {
        "count": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        },
        "unit": {
          "type": "string",
          "enum": [
            "calendar_days",
            "working_days"
          ]
        }
      }
    },
    "good_no_limit": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "no_limit"
        }
      }
    },
    "good_days": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "days"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "days"
        },
        "days": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        }
      }
    },
    "step": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "id",
        "notice",
        "channels",
        "languages",
        "contents",
        "wait",
        "wait_until",
        "good_for"
      ],
      "properties": {
        "id": {
          "$ref": "#/$defs/code"
        },
        "notice": {
          "type": "string",
          "enum": [
            "disconnection_notice",
            "door_hanger"
          ]
        },
        "channels": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "certified_mail",
              "door_hanger",
              "email",
              "hand_delivery",
              "mail",
              "portal",
              "text_message"
            ]
          },
          "minItems": 1,
          "maxItems": 7,
          "uniqueItems": true
        },
        "languages": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "en",
              "es",
              "ko",
              "other",
              "vi",
              "zh"
            ]
          },
          "minItems": 1,
          "maxItems": 6,
          "uniqueItems": true
        },
        "contents": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "cutoff_date",
              "dispute_route",
              "emergency_relief",
              "termination_words",
              "where_to_pay"
            ]
          },
          "maxItems": 5,
          "uniqueItems": true
        },
        "wait": {
          "$ref": "#/$defs/span"
        },
        "wait_until": {
          "type": "string",
          "enum": [
            "cutoff",
            "next_step"
          ]
        },
        "good_for": {
          "oneOf": [
            {
              "$ref": "#/$defs/good_no_limit"
            },
            {
              "$ref": "#/$defs/good_days"
            }
          ]
        }
      }
    },
    "notices_steps": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "steps"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "steps"
        },
        "steps": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/step"
          },
          "minItems": 1,
          "maxItems": 12
        }
      }
    },
    "notices_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "notices": {
      "oneOf": [
        {
          "$ref": "#/$defs/notices_steps"
        },
        {
          "$ref": "#/$defs/notices_none"
        }
      ]
    },
    "earliest_after_delinquent": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "count",
        "unit"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "after_delinquent"
        },
        "count": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        },
        "unit": {
          "type": "string",
          "enum": [
            "calendar_days",
            "working_days"
          ]
        }
      }
    },
    "earliest_after_due": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "count",
        "unit"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "after_due"
        },
        "count": {
          "type": "integer",
          "minimum": 0,
          "maximum": 365
        },
        "unit": {
          "type": "string",
          "enum": [
            "calendar_days",
            "working_days"
          ]
        }
      }
    },
    "earliest_day_of_month": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "day"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "day_of_month"
        },
        "day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 28
        }
      }
    },
    "earliest_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "earliest": {
      "oneOf": [
        {
          "$ref": "#/$defs/earliest_after_delinquent"
        },
        {
          "$ref": "#/$defs/earliest_after_due"
        },
        {
          "$ref": "#/$defs/earliest_day_of_month"
        },
        {
          "$ref": "#/$defs/earliest_none"
        }
      ]
    },
    "closed_days_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "staffed_that_day",
        "staffed_next_day",
        "barred_weekdays"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "staffed_that_day": {
          "type": "boolean"
        },
        "staffed_next_day": {
          "type": "boolean"
        },
        "barred_weekdays": {
          "type": "array",
          "items": {
            "type": "integer",
            "minimum": 1,
            "maximum": 7
          },
          "maxItems": 7,
          "uniqueItems": true
        }
      }
    },
    "closed_days_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "closed_days": {
      "oneOf": [
        {
          "$ref": "#/$defs/closed_days_rule"
        },
        {
          "$ref": "#/$defs/closed_days_none"
        }
      ]
    },
    "cold_at_or_below": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "day_before_high_f",
        "forecast",
        "forecast_f",
        "forecast_hours"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "at_or_below"
        },
        "day_before_high_f": {
          "type": "integer",
          "minimum": -60,
          "maximum": 130
        },
        "forecast": {
          "type": "string",
          "enum": [
            "high",
            "low"
          ]
        },
        "forecast_f": {
          "type": "integer",
          "minimum": -60,
          "maximum": 130
        },
        "forecast_hours": {
          "type": "integer",
          "minimum": 1,
          "maximum": 240
        }
      }
    },
    "cold_forecast_only": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "forecast",
        "forecast_f",
        "forecast_hours"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "forecast_only"
        },
        "forecast": {
          "type": "string",
          "enum": [
            "high",
            "low"
          ]
        },
        "forecast_f": {
          "type": "integer",
          "minimum": -60,
          "maximum": 130
        },
        "forecast_hours": {
          "type": "integer",
          "minimum": 1,
          "maximum": 240
        }
      }
    },
    "cold_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "heat_advisory": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "days_after"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "advisory"
        },
        "days_after": {
          "type": "integer",
          "minimum": 0,
          "maximum": 30
        }
      }
    },
    "heat_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "season_all_year": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "all_year"
        }
      }
    },
    "season_window": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "from_month",
        "from_day",
        "to_month",
        "to_day"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "window"
        },
        "from_month": {
          "type": "integer",
          "minimum": 1,
          "maximum": 12
        },
        "from_day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 31
        },
        "to_month": {
          "type": "integer",
          "minimum": 1,
          "maximum": 12
        },
        "to_day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 31
        }
      }
    },
    "weather_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "cold",
        "heat",
        "season"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "cold": {
          "oneOf": [
            {
              "$ref": "#/$defs/cold_at_or_below"
            },
            {
              "$ref": "#/$defs/cold_forecast_only"
            },
            {
              "$ref": "#/$defs/cold_none"
            }
          ]
        },
        "heat": {
          "oneOf": [
            {
              "$ref": "#/$defs/heat_advisory"
            },
            {
              "$ref": "#/$defs/heat_none"
            }
          ]
        },
        "season": {
          "oneOf": [
            {
              "$ref": "#/$defs/season_all_year"
            },
            {
              "$ref": "#/$defs/season_window"
            }
          ]
        }
      }
    },
    "weather_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "weather": {
      "oneOf": [
        {
          "$ref": "#/$defs/weather_rule"
        },
        {
          "$ref": "#/$defs/weather_none"
        }
      ]
    },
    "medical_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "file_within",
        "hold",
        "renewals",
        "plan_required",
        "on_plan_breach"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "file_within": {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "count",
            "unit",
            "from"
          ],
          "properties": {
            "count": {
              "type": "integer",
              "minimum": 0,
              "maximum": 365
            },
            "unit": {
              "type": "string",
              "enum": [
                "calendar_days",
                "working_days"
              ]
            },
            "from": {
              "type": "string",
              "enum": [
                "cutoff_date",
                "delinquent_day",
                "due_date"
              ]
            }
          }
        },
        "hold": {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "days",
            "from",
            "shorter_by_agreement"
          ],
          "properties": {
            "days": {
              "type": "integer",
              "minimum": 1,
              "maximum": 366
            },
            "from": {
              "type": "string",
              "enum": [
                "bill_issue",
                "receipt"
              ]
            },
            "shorter_by_agreement": {
              "type": "boolean"
            }
          }
        },
        "renewals": {
          "type": "integer",
          "minimum": 0,
          "maximum": 24
        },
        "plan_required": {
          "type": "boolean"
        },
        "on_plan_breach": {
          "type": "string",
          "enum": [
            "hold_ends",
            "hold_stands"
          ]
        }
      }
    },
    "medical_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "medical": {
      "oneOf": [
        {
          "$ref": "#/$defs/medical_rule"
        },
        {
          "$ref": "#/$defs/medical_none"
        }
      ]
    },
    "pledge_rule": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "protects",
        "short_pledge"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "rule"
        },
        "protects": {
          "type": "string",
          "enum": [
            "billing_period",
            "later_of_billing_period_and_pay_by_date",
            "pay_by_date"
          ]
        },
        "short_pledge": {
          "type": "string",
          "enum": [
            "no_protection",
            "protects",
            "when_made_up_or_accepted"
          ]
        }
      }
    },
    "pledge_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "pledge": {
      "oneOf": [
        {
          "$ref": "#/$defs/pledge_rule"
        },
        {
          "$ref": "#/$defs/pledge_none"
        }
      ]
    },
    "debts": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "codes"
      ],
      "properties": {
        "codes": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "estimated_bill",
              "faulty_meter",
              "guarantor_unwritten",
              "late_charge_alone",
              "merchandise",
              "other_service",
              "previous_occupant",
              "rate_error_over_six_months"
            ]
          },
          "maxItems": 8,
          "uniqueItems": true
        }
      }
    },
    "stops": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "notice",
        "disconnect_order",
        "disconnect_execute"
      ],
      "properties": {
        "notice": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/code"
          },
          "maxItems": 64,
          "uniqueItems": true
        },
        "disconnect_order": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/code"
          },
          "maxItems": 64,
          "uniqueItems": true
        },
        "disconnect_execute": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/code"
          },
          "maxItems": 64,
          "uniqueItems": true
        }
      }
    },
    "floor_amount": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "amount"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "amount"
        },
        "amount": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 1000000
        }
      }
    },
    "floor_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "floor": {
      "oneOf": [
        {
          "$ref": "#/$defs/floor_amount"
        },
        {
          "$ref": "#/$defs/floor_none"
        }
      ]
    },
    "charge_flat": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "amount"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "flat"
        },
        "amount": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 1000000
        }
      }
    },
    "charge_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "charge": {
      "oneOf": [
        {
          "$ref": "#/$defs/charge_flat"
        },
        {
          "$ref": "#/$defs/charge_none"
        }
      ]
    }
  }
}$schema$::jsonb, DATE '2026-12-29',
            'When a utility cuts off service: its own rule for one customer class and ground, every part stated — never looser than the law',
            'law/disconnect/disconnect_tariff.v1.schema.json');
END
$kinds$;


-- ----------------------------------------------------------------------------
-- 3. The law and tariff tables, their checks and their comparison
-- ----------------------------------------------------------------------------
CREATE TABLE public.disconnect_rules (
    id                      uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    state_code              text NOT NULL,
    service_type            text NOT NULL,
    owner_types             text[],
    system_kinds            text[],
    commission_jurisdiction boolean,
    owner_span              int4multirange NOT NULL,
    system_span             int4multirange NOT NULL,
    jurisdiction_span       int4range NOT NULL,
    customer_class          text NOT NULL,
    ground                  text NOT NULL,
    effective_from          date NOT NULL,
    effective_to            date,
    source_note             text NOT NULL,
    terms_kind              text NOT NULL,
    terms_version           integer NOT NULL,
    terms_source            text NOT NULL,
    terms                   jsonb NOT NULL,
    created_at              timestamp with time zone DEFAULT now() NOT NULL,
    recorded_txid           bigint,
    closed_at               timestamp with time zone,
    closed_by               text,
    CONSTRAINT disconnect_rules_pkey PRIMARY KEY (id),
    CONSTRAINT disconnect_rules_ground_fkey FOREIGN KEY (ground) REFERENCES public.disconnect_grounds (ground_code),
    CONSTRAINT disconnect_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class)
        REFERENCES public.collections_customer_classes (state_code, service_type, class_code)
);
COMMENT ON TABLE public.disconnect_rules IS
    'v5.4.2-37 (F), on the rule-terms convention. What a state''s law requires before service is cut off, per (state, service, owner types, system kinds, jurisdiction, customer class, ground, dates): one law row of the kind disconnect, platform-held, never edited; the one change is a stamped close above the close floor (the latest day a decision or a medical hold rests on it). No row is unknown law, never permission. Seeded from law/disconnect/disconnect_rules.yaml. In a pledge rule, protects is the end for the amount pledged (pay_by_date: the agency agreement''s; without one, the billing period''s end); in Texas an amount the pledge does not cover is protected to the end of the billing period only (Kyle 2026-12-02). short_pledge says when a pledge smaller than what is owed protects at all: where it says never, or not yet, the pledge protects nothing. What an accepted one does not cover is protected to the end of the billing period alone (Kyle 2026-12-30). How the days are read: earliest after_due and after_delinquent run in full and the cut-off comes the day after the last (after_due 0: the day after the due date); a bill is delinquent the day after it is due and after_delinquent counts from the next day of its unit; day_of_month is the first day a cut-off may come; a request for a medical hold is in time through the last day of file_within, counted from the day after due_date or delinquent_day, or, from cutoff_date, that many days before the cut-off (0: until the gas is cut off); a hold''s last day is the day it runs from plus its days; a notice step''s wait allows what follows on its last day, counted from the day after the sending, and good_for runs through the day of the sending plus its days.';

CREATE TABLE public.disconnect_tariffs (
    id               uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id        uuid NOT NULL,
    state_code       text NOT NULL,
    service_type     text NOT NULL,
    system_kind      text NOT NULL,
    customer_class   text NOT NULL,
    ground           text NOT NULL,
    effective_from   date NOT NULL,
    effective_to     date,
    tariff_reference text NOT NULL,
    terms_kind       text NOT NULL,
    terms_version    integer NOT NULL,
    terms_source     text NOT NULL,
    terms            jsonb NOT NULL,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    recorded_txid    bigint,
    created_by       uuid,
    closed_at        timestamp with time zone,
    closed_by        uuid,
    CONSTRAINT disconnect_tariffs_pkey PRIMARY KEY (id),
    CONSTRAINT disconnect_tariffs_id_tenant_key UNIQUE (id, tenant_id),
    CONSTRAINT disconnect_tariffs_ground_fkey FOREIGN KEY (ground) REFERENCES public.disconnect_grounds (ground_code)
);
COMMENT ON TABLE public.disconnect_tariffs IS
    'v5.4.2-37 (F; K-07; Ryan 2026-11-25, 2026-12-23), on the rule-terms convention. The utility''s own rule for cutting off service, per (tenant, state, service, system, customer class, ground, dates). Every part is stated: "none" is a statement; no row is silence, and nothing is cut off. Never looser than the law that binds the utility (disconnect_tariff_compare), and for nonpayment never without a written notice that says how to dispute the bill. A decision cites the row in force on its own day (Ryan 2026-12-29).';

-- What a document must satisfy beyond its schema.
CREATE OR REPLACE FUNCTION public.disconnect_terms_check(p_what text, p_doc jsonb) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    st    jsonb := p_doc -> 'stops';
BEGIN
    SELECT string_agg(DISTINCT c, ', ') INTO v_bad
      FROM unnest(ARRAY['notice', 'disconnect_order', 'disconnect_execute']) a
     CROSS JOIN LATERAL jsonb_array_elements_text(coalesce(p_doc #> ARRAY['stops', a], '[]'::jsonb)) c
     WHERE NOT EXISTS (SELECT 1 FROM public.collections_conditions k WHERE k.condition_code = c);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: what stops an act is a condition of collections_conditions, not %s [F1b] (v5.4.2-37)', p_what, v_bad),
            ERRCODE = 'check_violation';
    END IF;
    IF jsonb_path_query_first(p_doc, '$.notices.steps[last].wait_until') = '"next_step"'::jsonb THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: its last notice step waits for a next one, and there is none; it waits for the cut-off [F1e] (v5.4.2-37)', p_what),
            ERRCODE = 'check_violation';
    END IF;
    -- What stops an act is the list the core reads: a protection the document
    -- states and the list leaves out would protect nobody. A law that leaves
    -- its list to the utility is asked nothing here; the tariff is.
    IF st ->> 'kind' IN ('delegated', 'unverified') THEN
        RETURN;
    END IF;
    SELECT string_agg(format('%s in %s', q.cond, a.act), ', ' ORDER BY q.cond, a.act) INTO v_bad
      FROM (VALUES ('notice_sequence_incomplete', p_doc #>> '{notices,kind}' IN ('steps', 'rule'), true),
                   ('medical_hold',               p_doc #>> '{medical,kind}' = 'rule', true),
                   ('agency_pledge',              p_doc #>> '{pledge,kind}' = 'rule', true),
                   ('non_disconnectable_debt',    p_doc #> '{debts,codes}' <> '[]'::jsonb, true),
                   ('arrears_below_floor',        p_doc #>> '{floor,kind}' = 'amount', true),
                   ('closed_day',                 p_doc #>> '{closed_days,kind}' = 'rule', false),
                   ('weather_moratorium',         p_doc #>> '{weather,kind}' = 'rule', false)) q(cond, stated, on_order)
     CROSS JOIN (VALUES ('disconnect_order'), ('disconnect_execute')) a(act)
     WHERE q.stated AND (q.on_order OR a.act = 'disconnect_execute') AND NOT coalesce((st -> a.act) ? q.cond, false);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: it states a protection its own list of what stops an act leaves out: %s [F1c] (v5.4.2-37)', p_what, v_bad),
            ERRCODE = 'check_violation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.disconnect_terms_check(text, jsonb) IS
    'v5.4.2-37 (F). What a cut-off document, law or tariff, must satisfy beyond its schema: what stops an act is a collections condition [F1b], and a protection the document states is in that list: a notice sequence, a medical hold, a pledge, barred debts and a floor for an order and a cut-off, closed days and weather for a cut-off [F1c]; the last notice step waits for the cut-off, not for a next step [F1e]. That each notice step has its own name is the template''s check. Raises.';

CREATE OR REPLACE FUNCTION public.disconnect_rule_insert_check(p_row jsonb) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF p_row #>> '{terms,governs}' IS DISTINCT FROM 'law' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('disconnect rule (%s %s, %s, %s): no law leaves a cut-off wholly to the utility, since a bankruptcy stops one; say it part by part [F1d] (v5.4.2-37)', p_row ->> 'state_code', p_row ->> 'service_type', p_row ->> 'customer_class', p_row ->> 'ground'),
            ERRCODE = 'check_violation';
    END IF;
    PERFORM public.disconnect_terms_check(format('disconnect rule (%s %s, %s, %s)', p_row ->> 'state_code', p_row ->> 'service_type', p_row ->> 'customer_class', p_row ->> 'ground'),
                                          p_row -> 'terms');
END;
$fn$;
COMMENT ON FUNCTION public.disconnect_rule_insert_check(jsonb) IS
    'v5.4.2-37 (F). The area predicate of disconnect_rules (rule_tables.insert_check): the document says the law part by part, never leaving the whole to the utility [F1d], and passes disconnect_terms_check. Its class and ground are the foreign keys'' to refuse. Raises.';

CREATE OR REPLACE FUNCTION public.disconnect_tariff_insert_check(p_row jsonb) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_what text := format('disconnect tariff (%s %s, %s, %s)', p_row ->> 'state_code', p_row ->> 'service_type', p_row ->> 'customer_class', p_row ->> 'ground');
BEGIN
    PERFORM public.lateness_tenant_check('disconnect_tariffs', (p_row ->> 'tenant_id')::uuid);
    -- Asked here, before the law is looked for: a ground that does not exist
    -- is a mistake, not unknown law.
    IF NOT EXISTS (SELECT 1 FROM public.disconnect_grounds g WHERE g.ground_code = p_row ->> 'ground') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: %s is not one of disconnect_grounds (v5.4.2-37)', v_what, p_row ->> 'ground'),
            ERRCODE = 'foreign_key_violation', CONSTRAINT = 'disconnect_tariffs_ground_fkey';
    END IF;
    PERFORM public.disconnect_terms_check(v_what, p_row -> 'terms');
    IF p_row ->> 'ground' = 'nonpayment'
       AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_row #> '{terms,notices,steps}', '[]'::jsonb)) s
                        WHERE s ->> 'notice' = 'disconnection_notice' AND (s -> 'contents') ? 'dispute_route') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: nobody is cut off for nonpayment without a written disconnection notice that says how to dispute the bill (dispute_route) [F1a] (v5.4.2-37; Ryan 2026-12-23)', v_what),
            ERRCODE = 'check_violation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.disconnect_tariff_insert_check(jsonb) IS
    'v5.4.2-37 (F). The area predicate of disconnect_tariffs (rule_tables.insert_check): the writer is the row''s own utility; the ground exists; the document passes disconnect_terms_check; for nonpayment, at least one disconnection notice says how to dispute the bill, for every owner (Ryan 2026-12-23) [F1a]. Raises.';

-- Whether a day of the year (month * 100 + day) falls in a season; a window may
-- run over the new year.
CREATE OR REPLACE FUNCTION public.disconnect_in_season(p_season jsonb, p_day integer) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT CASE p_season ->> 'kind' WHEN 'all_year' THEN true WHEN 'window' THEN
             (SELECT CASE WHEN f <= t THEN p_day BETWEEN f AND t ELSE p_day >= f OR p_day <= t END
                FROM (SELECT (p_season ->> 'from_month')::integer * 100 + (p_season ->> 'from_day')::integer AS f,
                             (p_season ->> 'to_month')::integer * 100 + (p_season ->> 'to_day')::integer AS t) w) END
$fn$;
COMMENT ON FUNCTION public.disconnect_in_season(jsonb, integer) IS
    'v5.4.2-37 (F). Whether a day of the year, written month * 100 + day, falls in a weather rule''s season: all_year, or a window that may run over the new year. NULL for a form it does not know.';

-- The dates between two sendings, by the calendar that counts the most: what
-- refuses for good does not turn on the zone (L1). The hours behind UTC of the
-- US zones, 4 (the East in summer) to 10 (Hawaii), and the zones the places
-- carry, which count a change of the clocks between the two as it was lived.
-- No zone is named here: a zone is a place's fact (v5.4.2-28).
CREATE OR REPLACE FUNCTION public.disconnect_notice_days(p_from timestamptz, p_to timestamptz) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT greatest(
      (SELECT max(((p_to - make_interval(hours => h)) AT TIME ZONE 'UTC')::date - ((p_from - make_interval(hours => h)) AT TIME ZONE 'UTC')::date)
         FROM generate_series(4, 10) h),
      (SELECT max((p_to AT TIME ZONE z.name)::date - (p_from AT TIME ZONE z.name)::date)
         FROM (SELECT DISTINCT f.value #>> '{}' AS name FROM public.place_facts f WHERE f.fact_code = 'time_zone') z))
$fn$;
COMMENT ON FUNCTION public.disconnect_notice_days(timestamptz, timestamptz) IS
    'v5.4.2-37 (R2k). The calendar dates between two sendings, the most that any of these counts: 4 to 10 hours behind UTC (Puerto Rico to Hawaii), and every time zone a place carries (place_facts time_zone). Where a premise''s zone is not loaded, two sendings either side of the spring change of the clocks can count one day short. NULL where either is.';

-- The comparison. Each part says what makes the tariff looser than one law row;
-- a form it does not know is refused. A longer wait, a later day, a warmer
-- threshold or a longer list protects more.
CREATE OR REPLACE FUNCTION public.disconnect_tariff_compare(p_tariff jsonb, p_law jsonb) RETURNS text[]
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_row   jsonb;
    v_law   text;
    v_part  text;
    v_why   text;
    v_act   text;
    v_bad   text[] := '{}';
    l       jsonb;      -- the law's part
    t       jsonb;      -- the tariff's
    lc      jsonb;
    tc      jsonb;
    s       jsonb;
    v_at    integer;
    v_next  integer;
BEGIN
    FOR v_row IN SELECT x FROM jsonb_array_elements(p_law) x LOOP
        v_law := format('law row %s (%s, %s; %s)', v_row ->> 'id', v_row ->> 'customer_class', v_row ->> 'ground', v_row #>> '{terms,citation}');
        FOREACH v_part IN ARRAY ARRAY['notices', 'earliest', 'closed_days', 'weather', 'medical', 'pledge', 'debts', 'stops', 'floor', 'charge'] LOOP
            l := v_row #> ARRAY['terms', v_part];
            t := p_tariff #> ARRAY['terms', v_part];
            CONTINUE WHEN l ->> 'kind' IN ('delegated', 'none');
            v_why := NULL;
            IF l ->> 'kind' = 'unverified' THEN
                v_why := format('unverified, so no rule can be measured against it: %s', l ->> 'note');

            ELSIF v_part = 'notices' AND l ->> 'kind' = 'rule' THEN
                -- Each of the law's steps, in order, is met by a later step of
                -- the tariff's own; the first that meets it leaves the most.
                v_at := 0;
                FOR s IN SELECT x FROM jsonb_array_elements(l -> 'steps') x LOOP
                    SELECT min(o.n) INTO v_next
                      FROM jsonb_array_elements(coalesce(t -> 'steps', '[]'::jsonb)) WITH ORDINALITY o(step, n)
                     WHERE o.n > v_at AND o.step ->> 'notice' = s ->> 'notice'
                       AND (o.step -> 'channels') <@ (s -> 'channels')
                       AND (o.step -> 'languages') @> (s -> 'languages')
                       AND (o.step -> 'contents') @> (s -> 'contents')
                       AND o.step #>> '{wait,unit}' = s #>> '{wait,unit}'
                       AND (o.step #>> '{wait,count}')::numeric >= (s #>> '{wait,count}')::numeric
                       -- Days that run before the next step have run by the cut-off too; not the reverse.
                       AND (s ->> 'wait_until' = 'cutoff' OR o.step ->> 'wait_until' = 'next_step')
                       AND (s #>> '{good_for,kind}' = 'no_limit'
                            OR (s #>> '{good_for,kind}' = 'days' AND o.step #>> '{good_for,kind}' = 'days'
                                AND (o.step #>> '{good_for,days}')::numeric <= (s #>> '{good_for,days}')::numeric));
                    IF v_next IS NULL THEN
                        v_why := format('no step of the tariff meets the law''s %s: a %s by %s only, in %s, saying %s, at least %s %s before the %s (days of the other kind cannot be ranked), good for %s',
                                        s ->> 'id', s ->> 'notice', s -> 'channels', s -> 'languages', s -> 'contents', s #>> '{wait,count}', s #>> '{wait,unit}', CASE s ->> 'wait_until' WHEN 'cutoff' THEN 'cut-off' ELSE 'next step' END,
                                        coalesce((s #>> '{good_for,days}') || ' days', 'any time'));
                        EXIT;
                    END IF;
                    v_at := v_next;
                END LOOP;

            ELSIF v_part = 'earliest' AND l ->> 'kind' IN ('after_due', 'after_delinquent') THEN
                -- A bill is delinquent the day after it is due, and the count from
                -- there starts the day after that: a day behind one from the due
                -- date. In working days that day may be no working day, so a law on
                -- the due date is met by no fewer.
                IF NOT coalesce(t ->> 'kind' IN ('after_due', 'after_delinquent') AND t ->> 'unit' = l ->> 'unit'
                                AND (t ->> 'count')::numeric >= (l ->> 'count')::numeric + CASE WHEN l ->> 'kind' = 'after_delinquent' AND t ->> 'kind' = 'after_due' THEN 1
                                                                                                   WHEN l ->> 'kind' = 'after_due' AND t ->> 'kind' = 'after_delinquent' AND l ->> 'unit' = 'calendar_days' THEN -1 ELSE 0 END, false) THEN
                    v_why := format('no cut-off until the day after %s %s from %s; the tariff says %s', l ->> 'count', l ->> 'unit', CASE l ->> 'kind' WHEN 'after_due' THEN 'the due date' ELSE 'the day the bill becomes delinquent' END, t);
                END IF;
            ELSIF v_part = 'earliest' AND l ->> 'kind' = 'day_of_month' THEN
                IF NOT coalesce(t ->> 'kind' = 'day_of_month' AND (t ->> 'day')::numeric >= (l ->> 'day')::numeric, false) THEN
                    v_why := format('no cut-off before day %s of the month; the tariff says %s', l ->> 'day', t);
                END IF;

            ELSIF v_part = 'closed_days' AND l ->> 'kind' = 'rule' THEN
                IF NOT coalesce(t ->> 'kind' = 'rule'
                                AND ((l -> 'staffed_that_day') = 'false'::jsonb OR (t -> 'staffed_that_day') = 'true'::jsonb)
                                AND ((l -> 'staffed_next_day') = 'false'::jsonb OR (t -> 'staffed_next_day') = 'true'::jsonb)
                                AND (t -> 'barred_weekdays') @> (l -> 'barred_weekdays'), false) THEN
                    v_why := format('the law says %s; the tariff says %s', l - 'citation', t);
                END IF;

            ELSIF v_part = 'weather' AND l ->> 'kind' = 'rule' THEN
                lc := l -> 'cold';
                tc := t -> 'cold';
                IF t ->> 'kind' IS DISTINCT FROM 'rule' THEN
                    v_why := format('the law protects in %s; the tariff does not', l - 'citation' - 'kind');
                ELSIF lc ->> 'kind' <> 'none' AND NOT coalesce(
                        -- A test that also asks for yesterday's high protects on fewer
                        -- days than the forecast alone.
                        (tc ->> 'kind' = 'forecast_only'
                         OR (tc ->> 'kind' = 'at_or_below' AND lc ->> 'kind' = 'at_or_below' AND (tc ->> 'day_before_high_f')::numeric >= (lc ->> 'day_before_high_f')::numeric))
                        AND (tc ->> 'forecast_f')::numeric >= (lc ->> 'forecast_f')::numeric
                        -- The low over more hours is as low or lower, and the high over
                        -- fewer hours is as low or lower; and any low is under any high,
                        -- since both periods begin at once.
                        AND CASE lc ->> 'forecast' || '/' || (tc ->> 'forecast')
                                WHEN 'low/low' THEN (tc ->> 'forecast_hours')::numeric >= (lc ->> 'forecast_hours')::numeric
                                WHEN 'high/high' THEN (tc ->> 'forecast_hours')::numeric <= (lc ->> 'forecast_hours')::numeric
                                WHEN 'high/low' THEN true
                                ELSE false END, false) THEN
                    v_why := format('the law''s freeze test is %s; the tariff''s, %s, does not protect on every day it does', lc, tc);
                ELSIF l #>> '{heat,kind}' <> 'none' AND NOT coalesce(t #>> '{heat,kind}' = l #>> '{heat,kind}'
                        AND (t #>> '{heat,days_after}')::numeric >= (l #>> '{heat,days_after}')::numeric, false) THEN
                    v_why := format('the law''s heat rule is %s; the tariff''s, %s', l -> 'heat', t -> 'heat');
                ELSIF EXISTS (SELECT 1 FROM generate_series(DATE '2000-01-01', DATE '2000-12-31', interval '1 day') g(d)
                               CROSS JOIN LATERAL (SELECT to_char(g.d, 'MMDD')::integer AS md) m
                               WHERE coalesce(public.disconnect_in_season(l -> 'season', m.md), true) AND NOT coalesce(public.disconnect_in_season(t -> 'season', m.md), false)) THEN
                    v_why := format('the law protects in %s; the tariff only in %s', l -> 'season', t -> 'season');
                END IF;

            ELSIF v_part = 'medical' AND l ->> 'kind' = 'rule' THEN
                IF NOT coalesce(t ->> 'kind' = 'rule'
                                -- until the cut-off itself is as long as any; else days after the due
                                -- date or delinquency: more is more; days before the cut-off: fewer is more
                                AND ((t #>> '{file_within,from}' = 'cutoff_date' AND (t #>> '{file_within,count}')::numeric = 0)
                                     OR (t #>> '{file_within,unit}' = l #>> '{file_within,unit}'
                                         AND (t #>> '{file_within,from}' = 'cutoff_date') = (l #>> '{file_within,from}' = 'cutoff_date')
                                         AND CASE WHEN l #>> '{file_within,from}' = 'cutoff_date' THEN (t #>> '{file_within,count}')::numeric <= (l #>> '{file_within,count}')::numeric
                                                  ELSE (t #>> '{file_within,count}')::numeric >= (l #>> '{file_within,count}')::numeric
                                                       + CASE WHEN l #>> '{file_within,from}' = 'delinquent_day' AND t #>> '{file_within,from}' = 'due_date' THEN 1
                                                              WHEN l #>> '{file_within,from}' = 'due_date' AND t #>> '{file_within,from}' = 'delinquent_day' AND l #>> '{file_within,unit}' = 'calendar_days' THEN -1 ELSE 0 END END))
                                AND t #>> '{hold,from}' = l #>> '{hold,from}' AND (t #>> '{hold,days}')::numeric >= (l #>> '{hold,days}')::numeric
                                AND ((l #> '{hold,shorter_by_agreement}') = 'true'::jsonb OR (t #> '{hold,shorter_by_agreement}') = 'false'::jsonb)
                                AND (t ->> 'renewals')::numeric >= (l ->> 'renewals')::numeric
                                AND ((l -> 'plan_required') = 'true'::jsonb OR (t -> 'plan_required') = 'false'::jsonb)
                                AND (l ->> 'on_plan_breach' = 'hold_ends' OR t ->> 'on_plan_breach' = 'hold_stands'), false) THEN
                    v_why := format('the law says %s; the tariff says %s', l - 'citation', t);
                END IF;

            ELSIF v_part = 'pledge' AND l ->> 'kind' = 'rule' THEN
                -- The later of two ends is as long as either; the two are not ranked.
                IF NOT coalesce(t ->> 'kind' = 'rule' AND t ->> 'protects' IN (l ->> 'protects', 'later_of_billing_period_and_pay_by_date')
                                AND array_position(ARRAY['no_protection', 'when_made_up_or_accepted', 'protects'], t ->> 'short_pledge')
                                    >= array_position(ARRAY['no_protection', 'when_made_up_or_accepted', 'protects'], l ->> 'short_pledge'), false) THEN
                    v_why := format('the law says %s; the tariff says %s', l - 'citation', t);
                END IF;

            ELSIF v_part = 'debts' AND l ->> 'kind' = 'rule' THEN
                IF NOT coalesce((t -> 'codes') @> (l -> 'codes'), false) THEN
                    v_why := format('the law bars a cut-off for %s; the tariff for %s', l -> 'codes', t -> 'codes');
                END IF;

            ELSIF v_part = 'stops' AND l ->> 'kind' = 'rule' THEN
                FOREACH v_act IN ARRAY ARRAY['notice', 'disconnect_order', 'disconnect_execute'] LOOP
                    IF NOT coalesce((t -> v_act) @> (l -> v_act), false) THEN
                        v_why := concat_ws(', and ', v_why, format('the law stops a %s for %s; the tariff for %s', v_act, l -> v_act, t -> v_act));
                    END IF;
                END LOOP;

            ELSIF v_part = 'floor' AND l ->> 'kind' = 'amount' THEN
                IF NOT coalesce(t ->> 'kind' = 'amount' AND (t ->> 'amount')::numeric >= (l ->> 'amount')::numeric, false) THEN
                    v_why := format('no cut-off for less than %s; the tariff says %s', l ->> 'amount', t);
                END IF;

            ELSIF v_part = 'charge' AND l ->> 'kind' = 'flat' THEN
                IF NOT coalesce(t ->> 'kind' = 'none' OR (t ->> 'kind' = 'flat' AND (t ->> 'amount')::numeric <= (l ->> 'amount')::numeric), false) THEN
                    v_why := format('the law allows at most %s; the tariff charges %s', l ->> 'amount', t);
                END IF;

            ELSE
                v_why := format('a form this comparison does not know (%s)', l);
            END IF;
            IF v_why IS NOT NULL THEN
                v_bad := v_bad || format('%s: %s in %s', v_part, v_why, v_law);
            END IF;
        END LOOP;
    END LOOP;
    RETURN v_bad;
END;
$fn$;
COMMENT ON FUNCTION public.disconnect_tariff_compare(jsonb, jsonb) IS
    'v5.4.2-37 (F). rule_tables.compare_function of disconnect_tariffs: what makes a tariff looser than the law rows of its class and ground, each problem named by its part. A part the law delegates or says has none compares nothing; one nobody has read refuses every tariff. Days of two kinds (working, calendar) cannot be ranked and are refused. A freeze test is no looser where it protects on every day the law''s does: a threshold as warm or warmer, yesterday''s high asked for only where the law asks, a forecast low over as many hours or more (a high over as many or fewer).';

REVOKE ALL ON FUNCTION public.disconnect_terms_check(text, jsonb), public.disconnect_rule_insert_check(jsonb), public.disconnect_tariff_insert_check(jsonb),
    public.disconnect_in_season(jsonb, integer), public.disconnect_notice_days(timestamptz, timestamptz), public.disconnect_tariff_compare(jsonb, jsonb) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.disconnect_terms_check(text, jsonb), public.disconnect_tariff_insert_check(jsonb),
    public.disconnect_in_season(jsonb, integer), public.disconnect_notice_days(timestamptz, timestamptz), public.disconnect_tariff_compare(jsonb, jsonb) TO tally_app;


-- ----------------------------------------------------------------------------
-- 4. The records: tables and columns
-- ----------------------------------------------------------------------------
-- R1. The decision's citations take a second family.
ALTER TABLE public.collections_decision_rules
    ADD COLUMN ground               text,
    ADD COLUMN disconnect_rule_id   uuid,
    ADD COLUMN disconnect_tariff_id uuid,
    ADD CONSTRAINT collections_decision_rules_ground_fkey FOREIGN KEY (ground) REFERENCES public.disconnect_grounds (ground_code),
    ADD CONSTRAINT collections_decision_rules_disconnect_rule_fkey FOREIGN KEY (disconnect_rule_id) REFERENCES public.disconnect_rules (id),
    ADD CONSTRAINT collections_decision_rules_disconnect_tariff_fkey FOREIGN KEY (disconnect_tariff_id, tenant_id) REFERENCES public.disconnect_tariffs (id, tenant_id),
    DROP CONSTRAINT collections_decision_rules_one_rule_check,
    ADD CONSTRAINT collections_decision_rules_one_rule_check
        CHECK (num_nonnulls(late_fee_rule_id, late_fee_tariff_id, disconnect_rule_id, disconnect_tariff_id) = 1),
    ADD CONSTRAINT collections_decision_rules_ground_check
        CHECK ((ground IS NOT NULL) = (num_nonnulls(disconnect_rule_id, disconnect_tariff_id) = 1));
CREATE UNIQUE INDEX collections_decision_rules_disconnect_law_once ON public.collections_decision_rules (decision_id, service_type) WHERE disconnect_rule_id IS NOT NULL;
CREATE UNIQUE INDEX collections_decision_rules_disconnect_tariff_once ON public.collections_decision_rules (decision_id, service_type) WHERE disconnect_tariff_id IS NOT NULL;
CREATE INDEX collections_decision_rules_disconnect_rule_idx ON public.collections_decision_rules (disconnect_rule_id) WHERE disconnect_rule_id IS NOT NULL;
CREATE INDEX collections_decision_rules_disconnect_tariff_idx ON public.collections_decision_rules (disconnect_tariff_id) WHERE disconnect_tariff_id IS NOT NULL;
COMMENT ON TABLE public.collections_decision_rules IS
    'v5.4.2-35 (R4), v5.4.2-36, v5.4.2-37 (R1). One rule a collections decision read: exactly one law or tariff row, for one service and the class the core determined, written in the decision''s own transaction. A late fee cites the late-fee rows, a notice, order or execution the cut-off rows for its ground. governing_date is the database''s: for a late fee the day the bill was first issued (the invoice_date of the first bill of the family that went out, through every correction; Ryan 2026-12-23, 2026-12-29), so a fee change never reaches a bill already sent; for a cut-off the decision''s own evaluation day (Ryan 2026-12-29), so the rule of that day decides. Add-only.';
COMMENT ON COLUMN public.collections_decision_rules.ground IS
    'v5.4.2-37 (R1). Why service would be cut off (disconnect_grounds): the ground of the cut-off row cited. Empty on a late-fee citation.';

-- R4. What the wording says.
ALTER TABLE public.notice_template_versions ADD COLUMN contents text[] DEFAULT '{}'::text[] NOT NULL;
COMMENT ON COLUMN public.notice_template_versions.contents IS
    'v5.4.2-37 (R4). What this wording says, as notice_contents codes: the supervisor who approves the wording approves this list with it, and it is fixed from then. A cut-off rests on a notice only where its wording says what the rule''s step requires.';

-- R7. The day a pledge was received.
ALTER TABLE public.agency_pledges ADD COLUMN received_on date;
COMMENT ON COLUMN public.agency_pledges.received_on IS
    'v5.4.2-37 (R7; Ryan 2026-11-25). The day the utility received the pledge, which decides the billing period it protects (16 TAC 7.460(b)(2)): the one this day falls in. Never before pledged_on, never after the day it was keyed. Required; empty only on a row older than this column.';

-- R3. The day a cut-off notice names.
CREATE TABLE public.disconnect_notice_facts (
    communication_id uuid NOT NULL,
    tenant_id        uuid NOT NULL,
    cutoff_date      date NOT NULL,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT disconnect_notice_facts_pkey PRIMARY KEY (communication_id),
    CONSTRAINT disconnect_notice_facts_communication_fkey FOREIGN KEY (communication_id, tenant_id) REFERENCES public.communications (id, tenant_id),
    CONSTRAINT disconnect_notice_facts_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT disconnect_notice_facts_date_check CHECK (isfinite(cutoff_date))
);
COMMENT ON TABLE public.disconnect_notice_facts IS
    'v5.4.2-37 (R3). The day a disconnection notice says service will be cut off, one row per notice, written in the notice''s own transaction: the notice names it, so nothing is cut off before it. A copy names no day of its own. Add-only.';

-- R2. The sendings a decision rests on.
CREATE TABLE public.collections_decision_notices (
    id               uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id        uuid NOT NULL,
    decision_id      uuid NOT NULL,
    service_type     text NOT NULL,
    step_id          text NOT NULL,
    communication_id uuid NOT NULL,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT collections_decision_notices_pkey PRIMARY KEY (id),
    CONSTRAINT collections_decision_notices_once_key UNIQUE (decision_id, service_type, step_id, communication_id),
    CONSTRAINT collections_decision_notices_decision_fkey FOREIGN KEY (decision_id, tenant_id) REFERENCES public.collections_decisions (id, tenant_id),
    CONSTRAINT collections_decision_notices_communication_fkey FOREIGN KEY (communication_id, tenant_id) REFERENCES public.communications (id, tenant_id),
    CONSTRAINT collections_decision_notices_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id)
);
CREATE INDEX collections_decision_notices_communication_idx ON public.collections_decision_notices (communication_id);
CREATE INDEX collections_decision_notices_tenant_idx ON public.collections_decision_notices (tenant_id);
COMMENT ON TABLE public.collections_decision_notices IS
    'v5.4.2-37 (R2). One sending an order or an execution rests on, the service it warned of, and the step of that service''s tariff it is: two tariffs may give their steps the same names. A sheet that warns of two services is cited for each. A sending is in one language, so a step that requires two has two sendings; one sheet in two languages is recorded as two. Written in the decision''s own transaction; an eligible decision''s are checked at commit. Add-only.';

-- R5. The weather, platform-held.
CREATE TABLE public.weather_station_readings (
    id            uuid DEFAULT gen_random_uuid() NOT NULL,
    station_code  text NOT NULL,
    reading_date  date NOT NULL,
    high_f        numeric(4,1) NOT NULL,
    low_f         numeric(4,1) NOT NULL,
    source_ref    text NOT NULL,
    supersedes_id uuid,
    recorded_at   timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT weather_station_readings_pkey PRIMARY KEY (id),
    CONSTRAINT weather_station_readings_supersedes_fkey FOREIGN KEY (supersedes_id) REFERENCES public.weather_station_readings (id),
    CONSTRAINT weather_station_readings_station_check CHECK (station_code ~ '^[A-Z0-9]{3,12}$'),
    CONSTRAINT weather_station_readings_degrees_check CHECK (low_f BETWEEN -100 AND 150 AND high_f BETWEEN low_f AND 150),
    CONSTRAINT weather_station_readings_source_check CHECK (source_ref ~ '[[:alnum:]]')
);
CREATE UNIQUE INDEX weather_station_readings_first_once ON public.weather_station_readings (station_code, reading_date) WHERE supersedes_id IS NULL;
CREATE UNIQUE INDEX weather_station_readings_superseded_once ON public.weather_station_readings (supersedes_id) WHERE supersedes_id IS NOT NULL;
COMMENT ON TABLE public.weather_station_readings IS
    'v5.4.2-37 (R5; CI-080). One station''s high and low for one day that is over, in degrees Fahrenheit. Platform-held: the weather feed writes it, every utility reads it. Add-only: a correction names the entry it corrects, and a decision made from the earlier one keeps it. NaN is refused by the degrees check.';

CREATE TABLE public.weather_forecasts (
    id            uuid DEFAULT gen_random_uuid() NOT NULL,
    station_code  text NOT NULL,
    issued_at     timestamp with time zone NOT NULL,
    hours         integer NOT NULL,
    high_f        numeric(4,1) NOT NULL,
    low_f         numeric(4,1) NOT NULL,
    source_ref    text NOT NULL,
    supersedes_id uuid,
    recorded_at   timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT weather_forecasts_pkey PRIMARY KEY (id),
    CONSTRAINT weather_forecasts_supersedes_fkey FOREIGN KEY (supersedes_id) REFERENCES public.weather_forecasts (id),
    CONSTRAINT weather_forecasts_station_check CHECK (station_code ~ '^[A-Z0-9]{3,12}$'),
    CONSTRAINT weather_forecasts_hours_check CHECK (hours BETWEEN 1 AND 240),
    CONSTRAINT weather_forecasts_degrees_check CHECK (low_f BETWEEN -100 AND 150 AND high_f BETWEEN low_f AND 150),
    CONSTRAINT weather_forecasts_source_check CHECK (source_ref ~ '[[:alnum:]]')
);
CREATE UNIQUE INDEX weather_forecasts_first_once ON public.weather_forecasts (station_code, issued_at, hours) WHERE supersedes_id IS NULL;
CREATE UNIQUE INDEX weather_forecasts_superseded_once ON public.weather_forecasts (supersedes_id) WHERE supersedes_id IS NOT NULL;
COMMENT ON TABLE public.weather_forecasts IS
    'v5.4.2-37 (R5; CI-080). The highest and lowest temperature a forecast expects at a station over the hours after it was issued, in degrees Fahrenheit. Platform-held and add-only: a correction names the entry it corrects; a new issue is a new forecast.';

CREATE TABLE public.heat_advisories (
    id              uuid DEFAULT gen_random_uuid() NOT NULL,
    county_place_id uuid NOT NULL,
    starts_on       date NOT NULL,
    ends_on         date NOT NULL,
    source_ref      text NOT NULL,
    supersedes_id   uuid,
    recorded_at     timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT heat_advisories_pkey PRIMARY KEY (id),
    CONSTRAINT heat_advisories_county_fkey FOREIGN KEY (county_place_id) REFERENCES public.places (id),
    CONSTRAINT heat_advisories_supersedes_fkey FOREIGN KEY (supersedes_id) REFERENCES public.heat_advisories (id),
    CONSTRAINT heat_advisories_days_check CHECK (isfinite(starts_on) AND isfinite(ends_on) AND ends_on >= starts_on),
    CONSTRAINT heat_advisories_source_check CHECK (source_ref ~ '[[:alnum:]]')
);
CREATE UNIQUE INDEX heat_advisories_first_once ON public.heat_advisories (county_place_id, starts_on) WHERE supersedes_id IS NULL;
CREATE UNIQUE INDEX heat_advisories_superseded_once ON public.heat_advisories (supersedes_id) WHERE supersedes_id IS NOT NULL;
COMMENT ON TABLE public.heat_advisories IS
    'v5.4.2-37 (R5; CI-080). A heat advisory for a county, first and last day. Platform-held and add-only: one extended or called off early is corrected by an entry of the same county and first day naming the one it corrects.';

CREATE TABLE public.collections_decision_weather (
    id               uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id        uuid NOT NULL,
    decision_id      uuid NOT NULL,
    reading_id       uuid,
    forecast_id      uuid,
    heat_advisory_id uuid,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT collections_decision_weather_pkey PRIMARY KEY (id),
    CONSTRAINT collections_decision_weather_decision_fkey FOREIGN KEY (decision_id, tenant_id) REFERENCES public.collections_decisions (id, tenant_id),
    CONSTRAINT collections_decision_weather_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT collections_decision_weather_reading_fkey FOREIGN KEY (reading_id) REFERENCES public.weather_station_readings (id),
    CONSTRAINT collections_decision_weather_forecast_fkey FOREIGN KEY (forecast_id) REFERENCES public.weather_forecasts (id),
    CONSTRAINT collections_decision_weather_advisory_fkey FOREIGN KEY (heat_advisory_id) REFERENCES public.heat_advisories (id),
    CONSTRAINT collections_decision_weather_one_record_check CHECK (num_nonnulls(reading_id, forecast_id, heat_advisory_id) = 1)
);
CREATE INDEX collections_decision_weather_decision_idx ON public.collections_decision_weather (decision_id);
CREATE INDEX collections_decision_weather_tenant_idx ON public.collections_decision_weather (tenant_id);
COMMENT ON TABLE public.collections_decision_weather IS
    'v5.4.2-37 (R5; CI-080). One weather record a decision read, so the decision can be replayed: exactly one reading, forecast or advisory, not since corrected, written in the decision''s own transaction. Whether the weather stops the cut-off is the core''s to judge. Add-only.';

-- R6. What a medical hold was granted under.
CREATE TABLE public.medical_hold_terms (
    enrollment_id         uuid NOT NULL,
    tenant_id             uuid NOT NULL,
    request_received_on   date NOT NULL,
    statement_received_on date NOT NULL,
    hold_days             integer NOT NULL,
    shorter_agreed_on     date,
    state_code            text NOT NULL,
    service_type          text NOT NULL,
    system_kind           text NOT NULL,
    customer_class        text NOT NULL,
    disconnect_rule_id    uuid NOT NULL,
    disconnect_tariff_id  uuid NOT NULL,
    created_at            timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT medical_hold_terms_pkey PRIMARY KEY (enrollment_id),
    CONSTRAINT medical_hold_terms_enrollment_fkey FOREIGN KEY (enrollment_id) REFERENCES public.customer_program_enrollments (id),
    CONSTRAINT medical_hold_terms_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT medical_hold_terms_rule_fkey FOREIGN KEY (disconnect_rule_id) REFERENCES public.disconnect_rules (id),
    CONSTRAINT medical_hold_terms_tariff_fkey FOREIGN KEY (disconnect_tariff_id, tenant_id) REFERENCES public.disconnect_tariffs (id, tenant_id),
    CONSTRAINT medical_hold_terms_days_check CHECK (hold_days BETWEEN 1 AND 366),
    CONSTRAINT medical_hold_terms_dates_check CHECK (isfinite(request_received_on) AND isfinite(statement_received_on) AND isfinite(shorter_agreed_on))
);
CREATE INDEX medical_hold_terms_rule_idx ON public.medical_hold_terms (disconnect_rule_id);
CREATE INDEX medical_hold_terms_tariff_idx ON public.medical_hold_terms (disconnect_tariff_id);
CREATE INDEX medical_hold_terms_tenant_idx ON public.medical_hold_terms (tenant_id);
COMMENT ON TABLE public.medical_hold_terms IS
    'v5.4.2-37 (R6). What a medical hold was granted under, one row per hold (a customer_program_enrollments row of medical_certificate): the days the customer''s request and the physician''s statement arrived, its length in days, the day the customer and the utility agreed to fewer than the rule gives (NULL: they did not), and the nonpayment cut-off law and tariff rows in force the day the later of the two arrived. Written once, while the hold is pending; a mistake is a new hold. A hold is not activated without it, unless brought over from the old system.';

-- R8. The Commission's leave to omit a language.
CREATE TABLE public.notice_language_exemptions (
    id                  uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id           uuid NOT NULL,
    language            text NOT NULL,
    effective_from      date NOT NULL,
    effective_to        date,
    regulator_reference text NOT NULL,
    created_at          timestamp with time zone DEFAULT now() NOT NULL,
    created_by          uuid,
    ended_at            timestamp with time zone,
    ended_by            uuid,
    CONSTRAINT notice_language_exemptions_pkey PRIMARY KEY (id),
    CONSTRAINT notice_language_exemptions_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT notice_language_exemptions_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users (id),
    CONSTRAINT notice_language_exemptions_ended_by_fkey FOREIGN KEY (ended_by) REFERENCES public.users (id),
    CONSTRAINT notice_language_exemptions_language_check CHECK (language = ANY (ARRAY['es'::text, 'vi'::text, 'zh'::text, 'ko'::text])),
    CONSTRAINT notice_language_exemptions_range_check CHECK (isfinite(effective_from) AND (effective_to IS NULL OR (isfinite(effective_to) AND effective_to > effective_from))),
    CONSTRAINT notice_language_exemptions_reference_check CHECK (regulator_reference ~ '[[:alnum:]]'),
    CONSTRAINT notice_language_exemptions_no_overlap EXCLUDE USING gist (tenant_id WITH =, language WITH =, daterange(effective_from, effective_to, '[)') WITH &&)
);
COMMENT ON TABLE public.notice_language_exemptions IS
    'v5.4.2-37 (R8; 16 TAC 7.45(3)). The regulator''s leave for this utility to send its notices without a language, from effective_from until the day before effective_to, with the regulator''s reference. It excuses a missing sending; it does not loosen the utility''s tariff. English is never exempt. Its one change is an end, given once and never before the day of a sending a decision rested on it for.';


-- ----------------------------------------------------------------------------
-- 5. The close floors, the registration, the Texas rows
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.disconnect_rule_close_floor(p_rule_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT greatest(
        (SELECT max(c.governing_date) FROM public.collections_decision_rules c WHERE c.disconnect_rule_id = p_rule_id),
        (SELECT max(greatest(t.request_received_on, t.statement_received_on)) FROM public.medical_hold_terms t WHERE t.disconnect_rule_id = p_rule_id
            AND EXISTS (SELECT 1 FROM public.customer_program_enrollment_events v WHERE v.enrollment_id = t.enrollment_id AND v.to_status = 'active')))
$fn$;
COMMENT ON FUNCTION public.disconnect_rule_close_floor(uuid) IS
    'v5.4.2-37 (R1, R6). The close floor of a disconnect_rules row: the latest day on which a decision citing it was made, or the request and the physician''s statement were both in for an activated medical hold granted under it; or NULL. A hold never activated holds nothing.';

CREATE OR REPLACE FUNCTION public.disconnect_tariff_close_floor(p_tariff_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT greatest(
        (SELECT max(c.governing_date) FROM public.collections_decision_rules c WHERE c.disconnect_tariff_id = p_tariff_id),
        (SELECT max(greatest(t.request_received_on, t.statement_received_on)) FROM public.medical_hold_terms t WHERE t.disconnect_tariff_id = p_tariff_id
            AND EXISTS (SELECT 1 FROM public.customer_program_enrollment_events v WHERE v.enrollment_id = t.enrollment_id AND v.to_status = 'active')),
        -- a notice is measured by the rule of the day it went out (R3f); before
        -- 10:00 UTC it may still have been the day before where it was sent (L1)
        (SELECT max(d.earliest)
           FROM public.disconnect_tariffs t
           JOIN public.collections_decision_rules nr ON nr.tenant_id = t.tenant_id AND nr.state_code = t.state_code AND nr.service_type = t.service_type AND nr.system_kind = t.system_kind
                AND nr.customer_class = t.customer_class AND nr.ground = t.ground AND nr.disconnect_tariff_id IS NOT NULL
           JOIN public.communications n ON n.collections_decision_id = nr.decision_id AND n.tenant_id = nr.tenant_id AND n.kind = 'disconnection_notice'
                AND n.copies_communication_id IS NULL AND NOT n.is_load
          CROSS JOIN LATERAL (SELECT (n.sent_at AT TIME ZONE 'UTC')::date AS latest, (n.sent_at AT TIME ZONE 'UTC')::date - CASE WHEN (n.sent_at AT TIME ZONE 'UTC')::time < '10:00' THEN 1 ELSE 0 END AS earliest) d
          WHERE t.id = p_tariff_id AND daterange(t.effective_from, t.effective_to, '[)') && daterange(d.earliest, d.latest, '[]')))
$fn$;
COMMENT ON FUNCTION public.disconnect_tariff_close_floor(uuid) IS
    'v5.4.2-37 (R1, R3, R6). The close floor of a disconnect_tariffs row: the latest day on which a decision citing it was made, a disconnection notice it governs went out (the customer''s own, not a copy or one brought over; the earliest day it may have been where it was sent), or the request and the physician''s statement were both in for an activated medical hold granted under it; or NULL. A hold never activated holds nothing.';
REVOKE ALL ON FUNCTION public.disconnect_rule_close_floor(uuid), public.disconnect_tariff_close_floor(uuid) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.disconnect_tariff_close_floor(uuid) TO tally_app;

DO $register$
BEGIN
    PERFORM public.rule_table_register('public.disconnect_rules', 'law', 'disconnect', ARRAY['customer_class', 'ground'], ARRAY[]::text[],
                                       'public.disconnect_rule_close_floor(uuid)', 'public.disconnect_rule_insert_check(jsonb)');
    PERFORM public.rule_table_register('public.disconnect_tariffs', 'tariff', 'disconnect_tariff', ARRAY['customer_class', 'ground'], ARRAY[]::text[],
                                       'public.disconnect_tariff_close_floor(uuid)', 'public.disconnect_tariff_insert_check(jsonb)',
                                       'public.disconnect_rules', 'public.disconnect_tariff_compare(jsonb,jsonb)');
END
$register$;

-- The Texas rows (law/disconnect/disconnect_rules.seed.sql, embedded verbatim).
-- Generated by tools/law/lawc.py emit — do not edit; edit the law file and re-emit.
-- Each call inserts its law row, or finds it unchanged, or raises (public.rule_row_seed, v5.4.2-17).
-- source: law/disconnect/disconnect_rules.yaml sha256 ee50e13717d657e8607e1b95ae61274fbebb5ac266b67332c0511fd59353b8be
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"2023-12-05","effective_to":null,"ground":"nonpayment","owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45(4): the Termination Notice and its 5 working days (C), days with no staff (F), debts that cannot ground a cut-off (E), illness (H); 16 TAC 7.460: freezes and agency pledges. In force from 7.460's latest amendment (effective December 5, 2023), the only text read; earlier days have no row. A pledge protects the amount pledged to the later of the billing period's end and the agency's pay-by date; what it does not cover, to the end of the billing period. A short pledge protects nothing, not even to the end of the billing period, until the customer pays the rest or the utility accepts it (Kyle, 2026-12-02). The five working days, and the time to ask for a medical hold, are counted from the first working day after the bill becomes delinquent, which is the day after it is due. Due Monday, January 25, 2027, a bill is delinquent January 26; the five are January 27, 28, 29, February 1 and 2; the first day for a cut-off is February 3, the day after the fifth, and the last day to ask for a medical hold is February 2. The notice's five may run beside them, allow the cut-off on the fifth working day after mailing, and the cut-off clears both. A payment plan or a medical hold stops the notice too. A broken plan does not shorten the hold's 20 days. The freeze forecast is the high: predicted to remain at or below 32 F over the 24 hours after the cut-off (all Kyle, 2026-12-30). A bankruptcy: 11 U.S.C. 366. The senior delay: Tex. Util. Code 182.002. Inside a city 7.45 yields to standards the city has set (its opening paragraph); the row binds everywhere, the protective reading.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"delegated\",\"note\":\"A charge at the cut-off is the utility's filed tariff.\"},\"citation\":\"16 TAC 7.45(4); 16 TAC 7.460\",\"closed_days\":{\"barred_weekdays\":[],\"citation\":\"16 TAC 7.45(4)(F)\",\"kind\":\"rule\",\"staffed_next_day\":true,\"staffed_that_day\":true},\"debts\":{\"citation\":\"16 TAC 7.45(4)(E)\",\"codes\":[\"previous_occupant\",\"merchandise\",\"other_service\",\"guarantor_unwritten\",\"rate_error_over_six_months\",\"faulty_meter\",\"estimated_bill\"],\"kind\":\"rule\"},\"earliest\":{\"citation\":\"16 TAC 7.45(4)(C)\",\"count\":5,\"kind\":\"after_delinquent\",\"unit\":\"working_days\"},\"floor\":{\"citation\":\"16 TAC 7.45(4)\",\"kind\":\"none\"},\"governs\":\"law\",\"medical\":{\"citation\":\"16 TAC 7.45(4)(H)\",\"file_within\":{\"count\":5,\"from\":\"delinquent_day\",\"unit\":\"working_days\"},\"hold\":{\"days\":20,\"from\":\"receipt\",\"shorter_by_agreement\":true},\"kind\":\"rule\",\"on_plan_breach\":\"hold_stands\",\"plan_required\":true,\"renewals\":0},\"notices\":{\"citation\":\"16 TAC 7.45(4)(C)\",\"kind\":\"rule\",\"steps\":[{\"channels\":[\"mail\",\"certified_mail\",\"hand_delivery\"],\"contents\":[\"termination_words\",\"cutoff_date\",\"where_to_pay\",\"emergency_relief\"],\"good_for\":{\"kind\":\"no_limit\"},\"id\":\"n1\",\"languages\":[\"en\",\"es\"],\"notice\":\"disconnection_notice\",\"wait\":{\"count\":5,\"unit\":\"working_days\"},\"wait_until\":\"cutoff\"}]},\"pledge\":{\"citation\":\"16 TAC 7.460(b)(2)\",\"kind\":\"rule\",\"protects\":\"later_of_billing_period_and_pay_by_date\",\"short_pledge\":\"when_made_up_or_accepted\"},\"stops\":{\"citation\":\"16 TAC 7.45(4), (6)(D); 16 TAC 7.460; 11 U.S.C. 366; Tex. Util. Code 182.002\",\"disconnect_execute\":[\"agency_pledge\",\"bankruptcy_stay\",\"closed_day\",\"dispute\",\"elderly_due_date_delay\",\"medical_hold\",\"non_disconnectable_debt\",\"notice_sequence_incomplete\",\"payment_arrangement\",\"weather_moratorium\"],\"disconnect_order\":[\"agency_pledge\",\"bankruptcy_stay\",\"dispute\",\"elderly_due_date_delay\",\"medical_hold\",\"non_disconnectable_debt\",\"notice_sequence_incomplete\",\"payment_arrangement\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\",\"medical_hold\",\"payment_arrangement\"]},\"weather\":{\"citation\":\"16 TAC 7.460(b)(1)\",\"cold\":{\"day_before_high_f\":32,\"forecast\":\"high\",\"forecast_f\":32,\"forecast_hours\":24,\"kind\":\"at_or_below\"},\"heat\":{\"kind\":\"none\"},\"kind\":\"rule\",\"season\":{\"kind\":\"all_year\"}}}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_residential
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"2004-07-12","effective_to":null,"ground":"nonpayment","owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45(4): the Termination Notice and its 5 working days (C), days with no staff (F), debts that cannot ground a cut-off (E). The five working days are counted from the first working day after the bill becomes delinquent (Kyle's reading of (C), 2026-12-30). Due Monday, January 25, 2027, a bill is delinquent January 26; the five are January 27, 28, 29, February 1 and 2; the first day for a cut-off is February 3, the day after the fifth. The notice's five may run beside them and allow the cut-off on the fifth working day after mailing. The payment plan (C) speaks of is (2)(D)'s, for residential accounts; a plan's effect here is the utility's own rule. The illness rule (H) and 16 TAC 7.460 name residential customers only. A bankruptcy: 11 U.S.C. 366.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"delegated\",\"note\":\"A charge at the cut-off is the utility's filed tariff.\"},\"citation\":\"16 TAC 7.45(4)\",\"closed_days\":{\"barred_weekdays\":[],\"citation\":\"16 TAC 7.45(4)(F)\",\"kind\":\"rule\",\"staffed_next_day\":true,\"staffed_that_day\":true},\"debts\":{\"citation\":\"16 TAC 7.45(4)(E)\",\"codes\":[\"previous_occupant\",\"merchandise\",\"other_service\",\"guarantor_unwritten\",\"rate_error_over_six_months\",\"faulty_meter\",\"estimated_bill\"],\"kind\":\"rule\"},\"earliest\":{\"citation\":\"16 TAC 7.45(4)(C)\",\"count\":5,\"kind\":\"after_delinquent\",\"unit\":\"working_days\"},\"floor\":{\"citation\":\"16 TAC 7.45(4)\",\"kind\":\"none\"},\"governs\":\"law\",\"medical\":{\"citation\":\"16 TAC 7.45(4)(H)\",\"kind\":\"none\"},\"notices\":{\"citation\":\"16 TAC 7.45(4)(C)\",\"kind\":\"rule\",\"steps\":[{\"channels\":[\"mail\",\"certified_mail\",\"hand_delivery\"],\"contents\":[\"termination_words\",\"cutoff_date\",\"where_to_pay\",\"emergency_relief\"],\"good_for\":{\"kind\":\"no_limit\"},\"id\":\"n1\",\"languages\":[\"en\",\"es\"],\"notice\":\"disconnection_notice\",\"wait\":{\"count\":5,\"unit\":\"working_days\"},\"wait_until\":\"cutoff\"}]},\"pledge\":{\"citation\":\"16 TAC 7.460(b)(2)\",\"kind\":\"none\"},\"stops\":{\"citation\":\"16 TAC 7.45(4), (6)(D); 11 U.S.C. 366\",\"disconnect_execute\":[\"bankruptcy_stay\",\"closed_day\",\"dispute\",\"non_disconnectable_debt\",\"notice_sequence_incomplete\"],\"disconnect_order\":[\"bankruptcy_stay\",\"dispute\",\"non_disconnectable_debt\",\"notice_sequence_incomplete\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"citation\":\"16 TAC 7.460(b)\",\"kind\":\"none\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_small_commercial
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"2004-07-12","effective_to":null,"ground":"nonpayment","owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45, opening paragraph: the section reaches residential and small commercial customers; a larger customer's cut-off is the utility's tariff. A bankruptcy still stops it: 11 U.S.C. 366.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"},\"citation\":\"16 TAC 7.45 (opening paragraph); 11 U.S.C. 366\",\"closed_days\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"},\"debts\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"},\"earliest\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"},\"floor\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"},\"governs\":\"law\",\"medical\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"},\"notices\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23).\"},\"pledge\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"},\"stops\":{\"citation\":\"11 U.S.C. 366\",\"disconnect_execute\":[\"bankruptcy_stay\"],\"disconnect_order\":[\"bankruptcy_stay\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"kind\":\"delegated\",\"note\":\"The utility's tariff.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_other
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"1997-09-01","effective_to":null,"ground":"nonpayment","owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility, so 16 TAC 7.45 and 7.460 do not bind it; its own tariff decides (K-07). Three rules still bind it: no cut-off for a previous occupant's debt (Tex. Loc. Gov't Code 552.0025(a)); none before a senior's delayed due date (Tex. Util. Code 182.002: a public or private entity); and none through a bankruptcy (11 U.S.C. 366). Dated, as the other city rows, from the Utilities Code; the previous occupant's rule is older (Acts 1989, ch. 304, in force August 28, 1989; numbered 402.0025 until April 1, 2009).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"citation\":\"Tex. Util. Code 101.003(7), 182.002; Tex. Loc. Gov't Code 552.0025(a); 11 U.S.C. 366\",\"closed_days\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"debts\":{\"citation\":\"Tex. Loc. Gov't Code 552.0025(a)\",\"codes\":[\"previous_occupant\"],\"kind\":\"rule\"},\"earliest\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"floor\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"governs\":\"law\",\"medical\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"notices\":{\"kind\":\"delegated\",\"note\":\"The city's tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23).\"},\"pledge\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"stops\":{\"citation\":\"11 U.S.C. 366; Tex. Util. Code 182.002; Tex. Loc. Gov't Code 552.0025(a)\",\"disconnect_execute\":[\"bankruptcy_stay\",\"elderly_due_date_delay\",\"non_disconnectable_debt\"],\"disconnect_order\":[\"bankruptcy_stay\",\"elderly_due_date_delay\",\"non_disconnectable_debt\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"kind\":\"delegated\",\"note\":\"No weather law read binds a Texas city; its tariff says so or says none.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_residential
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"1997-09-01","effective_to":null,"ground":"nonpayment","owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility, so 16 TAC 7.45 and 7.460 do not bind it; its own tariff decides (K-07). Two rules still bind it: no cut-off for a previous occupant's debt (Tex. Loc. Gov't Code 552.0025(a)), and none through a bankruptcy (11 U.S.C. 366). Dated, as the other city rows, from the Utilities Code; the previous occupant's rule is older (Acts 1989, ch. 304, in force August 28, 1989; numbered 402.0025 until April 1, 2009).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"citation\":\"Tex. Util. Code 101.003(7); Tex. Loc. Gov't Code 552.0025(a); 11 U.S.C. 366\",\"closed_days\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"debts\":{\"citation\":\"Tex. Loc. Gov't Code 552.0025(a)\",\"codes\":[\"previous_occupant\"],\"kind\":\"rule\"},\"earliest\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"floor\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"governs\":\"law\",\"medical\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"notices\":{\"kind\":\"delegated\",\"note\":\"The city's tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23).\"},\"pledge\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"stops\":{\"citation\":\"11 U.S.C. 366; Tex. Loc. Gov't Code 552.0025(a)\",\"disconnect_execute\":[\"bankruptcy_stay\",\"non_disconnectable_debt\"],\"disconnect_order\":[\"bankruptcy_stay\",\"non_disconnectable_debt\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"kind\":\"delegated\",\"note\":\"No weather law read binds a Texas city; its tariff says so or says none.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_small_commercial
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"1997-09-01","effective_to":null,"ground":"nonpayment","owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility, so 16 TAC 7.45 and 7.460 do not bind it; its own tariff decides (K-07). Two rules still bind it: no cut-off for a previous occupant's debt (Tex. Loc. Gov't Code 552.0025(a)), and none through a bankruptcy (11 U.S.C. 366). Dated, as the other city rows, from the Utilities Code; the previous occupant's rule is older (Acts 1989, ch. 304, in force August 28, 1989; numbered 402.0025 until April 1, 2009).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"citation\":\"Tex. Util. Code 101.003(7); Tex. Loc. Gov't Code 552.0025(a); 11 U.S.C. 366\",\"closed_days\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"debts\":{\"citation\":\"Tex. Loc. Gov't Code 552.0025(a)\",\"codes\":[\"previous_occupant\"],\"kind\":\"rule\"},\"earliest\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"floor\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"governs\":\"law\",\"medical\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"notices\":{\"kind\":\"delegated\",\"note\":\"The city's tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23).\"},\"pledge\":{\"kind\":\"delegated\",\"note\":\"The city's tariff.\"},\"stops\":{\"citation\":\"11 U.S.C. 366; Tex. Loc. Gov't Code 552.0025(a)\",\"disconnect_execute\":[\"bankruptcy_stay\",\"non_disconnectable_debt\"],\"disconnect_order\":[\"bankruptcy_stay\",\"non_disconnectable_debt\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"kind\":\"delegated\",\"note\":\"No weather law read binds a Texas city; its tariff says so or says none.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_other
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"1997-09-01","effective_to":null,"ground":"nonpayment","owner_types":["political_subdivision","special_district"],"service_type":"gas","source_note":"Whether 16 TAC 7.45 and 7.460 bind a district's or county's gas system has not been read, so no cut-off tariff can be written under this row until it is. Two rules bind any owner: a bankruptcy (11 U.S.C. 366) and a senior's delayed due date (Tex. Util. Code 182.002).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"citation\":\"11 U.S.C. 366; Tex. Util. Code 182.002\",\"closed_days\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"debts\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"earliest\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"floor\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"governs\":\"law\",\"medical\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"notices\":{\"kind\":\"unverified\",\"note\":\"What law governs a cut-off by a district's or county's gas system has not been read.\"},\"pledge\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"stops\":{\"citation\":\"11 U.S.C. 366; Tex. Util. Code 182.002\",\"disconnect_execute\":[\"bankruptcy_stay\",\"elderly_due_date_delay\"],\"disconnect_order\":[\"bankruptcy_stay\",\"elderly_due_date_delay\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"kind\":\"unverified\",\"note\":\"Not read.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_district_county_residential
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"1997-09-01","effective_to":null,"ground":"nonpayment","owner_types":["political_subdivision","special_district"],"service_type":"gas","source_note":"Whether 16 TAC 7.45 and 7.460 bind a district's or county's gas system has not been read, so no cut-off tariff can be written under this row until it is. A bankruptcy stops a cut-off by any owner: 11 U.S.C. 366.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"citation\":\"11 U.S.C. 366\",\"closed_days\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"debts\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"earliest\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"floor\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"governs\":\"law\",\"medical\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"notices\":{\"kind\":\"unverified\",\"note\":\"What law governs a cut-off by a district's or county's gas system has not been read.\"},\"pledge\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"stops\":{\"citation\":\"11 U.S.C. 366\",\"disconnect_execute\":[\"bankruptcy_stay\"],\"disconnect_order\":[\"bankruptcy_stay\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"kind\":\"unverified\",\"note\":\"Not read.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_district_county_small_commercial
SELECT public.rule_row_seed('public.disconnect_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"1997-09-01","effective_to":null,"ground":"nonpayment","owner_types":["political_subdivision","special_district"],"service_type":"gas","source_note":"16 TAC 7.45 reaches residential and small commercial customers only (its opening paragraph); what else governs a district's or county's gas system has not been read, so no cut-off tariff can be written under this row until it is. A bankruptcy stops a cut-off by any owner: 11 U.S.C. 366.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"disconnect","terms_source":"{\"charge\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"citation\":\"11 U.S.C. 366\",\"closed_days\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"debts\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"earliest\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"floor\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"governs\":\"law\",\"medical\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"notices\":{\"kind\":\"unverified\",\"note\":\"What law governs a cut-off by a district's or county's gas system has not been read.\"},\"pledge\":{\"kind\":\"unverified\",\"note\":\"Not read.\"},\"stops\":{\"citation\":\"11 U.S.C. 366\",\"disconnect_execute\":[\"bankruptcy_stay\"],\"disconnect_order\":[\"bankruptcy_stay\"],\"kind\":\"rule\",\"notice\":[\"bankruptcy_stay\"]},\"weather\":{\"kind\":\"unverified\",\"note\":\"Not read.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_district_county_other


-- ----------------------------------------------------------------------------
-- 6. The guards of the citations (R1, R6)
-- ----------------------------------------------------------------------------
-- One pair of cut-off rows, judged for a utility, service, system, state, class
-- and ground on a day. Locks both rows against a close until commit. A row in
-- force that is another customer's, utility's or ground's is p_tag_whose; one
-- not in force that day, p_tag_when.
CREATE OR REPLACE FUNCTION public.disconnect_rules_cite(p_what text, p_tag_whose text, p_tag_when text, p_rule_id uuid, p_tariff_id uuid,
    p_tenant_id uuid, p_service_type text, p_system_kind text, p_state_code text, p_customer_class text, p_ground text, p_on date) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_expected uuid;
    l          public.disconnect_rules%ROWTYPE;
    t          public.disconnect_tariffs%ROWTYPE;
BEGIN
    IF p_rule_id IS NOT NULL THEN
        SELECT * INTO l FROM public.disconnect_rules r WHERE r.id = p_rule_id;
        IF FOUND AND (l.state_code, l.service_type, l.customer_class, l.ground) IS DISTINCT FROM (p_state_code, p_service_type, p_customer_class, p_ground) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: law row %s is about %s %s, %s customers, %s; it is cited for %s %s, %s customers, %s [%s] (v5.4.2-37)', p_what, p_rule_id,
                                 l.state_code, l.service_type, l.customer_class, l.ground, p_state_code, p_service_type, p_customer_class, p_ground, p_tag_whose),
                ERRCODE = 'check_violation';
        END IF;
        BEGIN
            PERFORM public.rule_row_cite('public.disconnect_rules', p_rule_id, p_on);
        EXCEPTION WHEN check_violation THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: %s; the rule of that day decides [%s] (v5.4.2-37; Ryan 2026-12-29)', p_what, SQLERRM, p_tag_when),
                ERRCODE = 'check_violation';
        END;
        -- Resolved after the cited row's lock is held, so a close in flight
        -- has either committed (and is seen) or waits.
        v_expected := public.rule_law_row_as_of('public.disconnect_rules', p_tenant_id, p_service_type, p_system_kind, p_state_code,
                                                jsonb_build_object('customer_class', p_customer_class, 'ground', p_ground), p_on);
        IF v_expected IS DISTINCT FROM p_rule_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: law row %s is not the one that binds this utility for %s customers and %s on %s (that is %s) [%s] (v5.4.2-37)', p_what, p_rule_id, p_customer_class, p_ground, p_on, v_expected, p_tag_whose),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    IF p_tariff_id IS NOT NULL THEN
        SELECT * INTO t FROM public.disconnect_tariffs x WHERE x.id = p_tariff_id AND x.tenant_id = p_tenant_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: this utility has no cut-off tariff row %s (v5.4.2-37)', p_what, p_tariff_id),
                ERRCODE = 'foreign_key_violation', CONSTRAINT = 'collections_decision_rules_disconnect_tariff_fkey';
        END IF;
        IF (t.state_code, t.service_type, t.system_kind, t.customer_class, t.ground) IS DISTINCT FROM (p_state_code, p_service_type, p_system_kind, p_customer_class, p_ground) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: tariff row %s is about %s %s (%s), %s customers, %s; it is cited for %s %s (%s), %s customers, %s [%s] (v5.4.2-37)', p_what, p_tariff_id,
                                 t.state_code, t.service_type, t.system_kind, t.customer_class, t.ground, p_state_code, p_service_type, p_system_kind, p_customer_class, p_ground, p_tag_whose),
                ERRCODE = 'check_violation';
        END IF;
        BEGIN
            PERFORM public.rule_row_cite('public.disconnect_tariffs', p_tariff_id, p_on);
        EXCEPTION WHEN check_violation THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: %s; the rule of that day decides [%s] (v5.4.2-37; Ryan 2026-12-29)', p_what, SQLERRM, p_tag_when),
                ERRCODE = 'check_violation';
        END;
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.disconnect_rules_cite(text, text, text, uuid, uuid, uuid, text, text, text, text, text, date) IS
    'v5.4.2-37 (R1, R6). Checks a cited cut-off law row and tariff row (either may be NULL) for a utility, service, system, state, class and ground on a day: each about exactly those, in force that day, the law row the one that binds the utility, the tariff row the utility''s own. Holds both rows'' shared locks to commit, so a close waits and counts the citation. Raises, with the caller''s tags: whose row it is, and when it was in force.';
REVOKE ALL ON FUNCTION public.disconnect_rules_cite(text, text, text, uuid, uuid, uuid, text, text, text, text, text, date) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.disconnect_rules_cite(text, text, text, uuid, uuid, uuid, text, text, text, text, text, date) TO tally_app;

-- The services an act would stop. For an order or an execution: its meter's, or
-- those of every meter deployed at the premises that day. For a notice: of
-- those, the ones its bill charges for at these premises; all of them, where the
-- bill charges for no service at all. A premises with no meter: the bill's
-- services there. '{}': no meter and no bill says. NULL: the bill charges for
-- service, and for none the act could stop here.
CREATE OR REPLACE FUNCTION public.disconnect_services(p_decision public.collections_decisions) RETURNS text[]
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    WITH metered AS (
        SELECT DISTINCT m.service_type
          FROM public.meter_deployments x JOIN public.meters m ON m.id = x.meter_id
         WHERE x.location_id = p_decision.location_id AND daterange(x.install_date, x.removal_date, '[)') @> p_decision.evaluation_date
           AND (p_decision.meter_id IS NULL OR m.id = p_decision.meter_id)
    ), child AS (    -- the bills inside a consolidated one
        SELECT b.id, coalesce(b.location_id = p_decision.location_id, true) AS here, b.status = 'void' AND b.first_issued_at IS NOT NULL AS void,
               b.status <> 'void' AND public.is_invoice_issued(b.status) AS live
          FROM public.invoices b WHERE b.parent_invoice_id = p_decision.invoice_id AND b.tenant_id = p_decision.tenant_id
    ), charged AS (
        SELECT DISTINCT l.service_type, coalesce(b.location_id = p_decision.location_id, true) AS here
          FROM public.invoices b JOIN public.invoice_line_items l ON l.invoice_id = b.id
         WHERE (CASE WHEN EXISTS (SELECT 1 FROM child) THEN b.id IN (SELECT c.id FROM child c WHERE c.live) ELSE b.id = p_decision.invoice_id END)
           AND l.service_type <> 'general'
    ), silent AS (    -- the bill does not say: it charges no service (of a consolidated one, its bill here does not, and none was voided here)
        SELECT 1 WHERE CASE WHEN EXISTS (SELECT 1 FROM child)
                            THEN NOT EXISTS (SELECT 1 FROM charged WHERE here) AND EXISTS (SELECT 1 FROM child WHERE here AND live) AND NOT EXISTS (SELECT 1 FROM child WHERE here AND void)
                            ELSE NOT EXISTS (SELECT 1 FROM charged) END
    ), stopped AS (
        SELECT service_type FROM metered WHERE EXISTS (SELECT 1 FROM silent) OR service_type IN (SELECT service_type FROM charged WHERE here)
        UNION
        SELECT service_type FROM charged WHERE here AND NOT EXISTS (SELECT 1 FROM metered)
    )
    SELECT CASE WHEN EXISTS (SELECT 1 FROM stopped) THEN (SELECT array_agg(service_type ORDER BY service_type) FROM stopped)
                WHEN EXISTS (SELECT 1 FROM silent) THEN '{}'::text[] END
$fn$;
COMMENT ON FUNCTION public.disconnect_services(public.collections_decisions) IS
    'v5.4.2-37 (R1). The services a notice, order or execution would stop: its meter''s, or those of the meters deployed at its premises on its evaluation day; for a notice, those of them its bill charges for at these premises (of a consolidated bill, its issued, unvoided children alone: its own lines name no premises), or all of them where the bill charges for no service. Where the premises has no meter, the bill''s services there. Empty where neither says; NULL where the bill charges for service and for none the act could stop here, or where what it charged was voided inside it.';
REVOKE ALL ON FUNCTION public.disconnect_services(public.collections_decisions) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.disconnect_services(public.collections_decisions) TO tally_app;

-- -36's guard (tu.sql's latest), a rule for each kind of row (R4g and R1f).
CREATE OR REPLACE FUNCTION public.enforce_collections_decision_rule() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    d          public.collections_decisions%ROWTYPE;
    v_cutoff   boolean := num_nonnulls(NEW.disconnect_rule_id, NEW.disconnect_tariff_id) > 0;
    v_service  boolean;
    v_state    boolean;
    v_services text[];
    v_first    uuid;
BEGIN
    PERFORM public.lateness_tenant_check('collections_decision_rules', NEW.tenant_id);
    -- A row naming two rules, or none, is the CHECK's to refuse.
    IF num_nonnulls(NEW.late_fee_rule_id, NEW.late_fee_tariff_id, NEW.disconnect_rule_id, NEW.disconnect_tariff_id) <> 1 THEN
        NEW.governing_date := coalesce(NEW.governing_date, (pg_catalog.now() AT TIME ZONE 'UTC')::date);
        RETURN NEW;
    END IF;
    SELECT * INTO d FROM public.collections_decisions x WHERE x.id = NEW.decision_id AND x.tenant_id = NEW.tenant_id;
    IF NOT FOUND OR d.recorded_txid IS DISTINCT FROM txid_current() THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s: its rules are cited in the transaction that records it, never later [%s] (v5.4.2-35)', NEW.decision_id, CASE WHEN v_cutoff THEN 'R1g' ELSE 'R4h' END),
            ERRCODE = 'check_violation';
    END IF;
    IF v_cutoff THEN
        IF d.act NOT IN ('notice', 'disconnect_order', 'disconnect_execute') THEN
            RAISE EXCEPTION USING
                MESSAGE = format('collections decision %s is about a %s: only a notice, a cut-off order or a cut-off cites a cut-off rule [R1f] (v5.4.2-37)', d.id, d.act),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.ground IS NULL THEN    -- the CHECK's to refuse
            NEW.governing_date := d.evaluation_date;
            RETURN NEW;
        END IF;
        v_services := public.disconnect_services(d);
        IF v_services IS NULL OR (v_services <> '{}' AND NOT NEW.service_type = ANY (v_services))
           OR NOT EXISTS (SELECT 1 FROM public.service_locations s WHERE s.id = d.location_id AND s.state = NEW.state_code) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('collections decision %s: it would stop %s at its premises, not %s in %s [R1e] (v5.4.2-37)', d.id, coalesce(v_services::text, 'nothing its bill charges for'), NEW.service_type, NEW.state_code),
                ERRCODE = 'check_violation';
        END IF;
        -- Ryan 2026-12-29: the rule of the day the act is decided. An
        -- execution is decided on the day of the cut-off (-26 C3h).
        NEW.governing_date := d.evaluation_date;
        PERFORM public.disconnect_rules_cite(format('collections decision %s', d.id), 'R1c', 'R1d', NEW.disconnect_rule_id, NEW.disconnect_tariff_id,
                                             NEW.tenant_id, NEW.service_type, NEW.system_kind, NEW.state_code, NEW.customer_class, NEW.ground, NEW.governing_date);
        RETURN NEW;
    END IF;
    IF d.act <> 'late_fee' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s is about a %s, not a late fee: it cites no late-fee rule [R4g] (v5.4.2-35)', d.id, d.act),
            ERRCODE = 'check_violation';
    END IF;
    -- A consolidated bill's services and premises are its own and its issued,
    -- unvoided child bills'. Where none names a premise, the state is the one the
    -- utility serves under (lateness_rules_cite reads its profile).
    SELECT coalesce(bool_or(EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = b.id AND l.service_type = NEW.service_type)), false),
           coalesce(bool_or(s.state = NEW.state_code), true)
      INTO v_service, v_state
      FROM public.invoices b LEFT JOIN public.service_locations s ON s.id = b.location_id
     WHERE b.id = d.invoice_id OR (b.parent_invoice_id = d.invoice_id AND b.tenant_id = NEW.tenant_id AND b.status <> 'void' AND public.is_invoice_issued(b.status));
    IF NOT v_service OR NOT v_state THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s: its bill carries no %s charge at a premise in %s [R4i] (v5.4.2-35)', d.id, NEW.service_type, NEW.state_code),
            ERRCODE = 'check_violation';
    END IF;
    -- v5.4.2-36: the first bill of the family that went out, not an original
    -- that never did. The bill's own, where none has (a credit memo's family). The id
    -- first: under row security a condition that computes it reads every bill.
    v_first := coalesce(public.invoice_lineage_first_issued(d.invoice_id), d.invoice_id);
    SELECT i.invoice_date INTO NEW.governing_date FROM public.invoices i WHERE i.id = v_first;
    -- No rule is held for a day to come: one bill with a mistyped date would
    -- otherwise keep a whole state's law row from ever being closed.
    IF NEW.governing_date > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s: its bill is dated %s, which has not come; it cites no rule [R4k] (v5.4.2-35)', d.id, NEW.governing_date),
            ERRCODE = 'check_violation';
    END IF;
    PERFORM public.lateness_rules_cite(format('collections decision %s', d.id), 'R4d', 'public.late_fee_rules', NEW.late_fee_rule_id, 'public.late_fee_tariffs', NEW.late_fee_tariff_id,
                                       NEW.tenant_id, NEW.service_type, NEW.system_kind, NEW.state_code, NEW.customer_class, NEW.governing_date);
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_collections_decision_rule() IS
    'v5.4.2-35 (R4), v5.4.2-36, v5.4.2-37 (R1). BEFORE INSERT on collections_decision_rules, under READ COMMITTED (rule_row_cite asserts it): written in the decision''s own transaction [R4h, R1g]. A cut-off row: the decision is a notice, order or execution [R1f]; the service is one it would stop, in the premises'' state, and a notice''s bill charges for it there [R1e]; governing_date is the decision''s evaluation day; the row is about that service, class and ground and is this utility''s or binds it [R1c], and is in force that day [R1d]. A late-fee row: the decision is about a late fee [R4g]; the bill, or an issued, unvoided child of a consolidated bill, carries that service, at a premise in that state (a bill naming no premise: the state of the utility''s profile) [R4i]; governing_date is the date on the first bill of the family that went out (invoice_lineage_first_issued; the bill''s own where none has) and has come [R4k]; the row cited is in force that day and is the law binding this utility, or its own tariff, for the class [R4d].';


-- ----------------------------------------------------------------------------
-- 7. The guards of the notices (R2, R3, R4, R8)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_notice_contents() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.contents IS NOT DISTINCT FROM OLD.contents THEN
            RETURN NEW;
        END IF;
        IF OLD.status <> 'draft' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('notice template version %s is %s: what its wording says is fixed with the wording; a change is a new version [T2b] (v5.4.2-37)', OLD.id, OLD.status),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    SELECT string_agg(coalesce(c, 'nothing'), ', ') INTO v_bad FROM unnest(NEW.contents) c
     WHERE c IS NULL OR NOT EXISTS (SELECT 1 FROM public.notice_contents k WHERE k.content_code = c);
    IF v_bad IS NOT NULL OR cardinality(NEW.contents) <> (SELECT count(DISTINCT c) FROM unnest(NEW.contents) c) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s: what wording says comes from notice_contents, each once (%s) [R4] (v5.4.2-37)', NEW.id, coalesce('unknown: ' || v_bad, 'one named twice')),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_contents() IS
    'v5.4.2-37 (R4). BEFORE INSERT OR UPDATE on notice_template_versions, after -34''s version guard: contents lists notice_contents codes, each once [R4], and is fixed once the version is approved [T2b].';
CREATE TRIGGER b_enforce_notice_contents BEFORE INSERT OR UPDATE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION public.enforce_notice_contents();
ALTER TABLE public.notice_template_versions ENABLE ALWAYS TRIGGER b_enforce_notice_contents;

CREATE OR REPLACE FUNCTION public.enforce_disconnect_notice_fact() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    c public.communications%ROWTYPE;
BEGIN
    PERFORM public.lateness_tenant_check('disconnect_notice_facts', NEW.tenant_id);
    SELECT * INTO c FROM public.communications x WHERE x.id = NEW.communication_id AND x.tenant_id = NEW.tenant_id;
    IF NOT FOUND OR c.kind <> 'disconnection_notice' OR c.copies_communication_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication %s: only a disconnection notice of this utility that is not a copy names the day of a cut-off [R3c] (v5.4.2-37)', NEW.communication_id),
            ERRCODE = 'check_violation';
    END IF;
    IF c.recorded_at IS DISTINCT FROM pg_catalog.now() THEN    -- -34 stamps it with its transaction's start
        RAISE EXCEPTION USING
            MESSAGE = format('communication %s: the day it names is written in the transaction that records it, never later [R3e] (v5.4.2-37)', NEW.communication_id),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.cutoff_date < (c.sent_at AT TIME ZONE 'UTC')::date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication %s: it names %s, before it was sent (%s) [R3b] (v5.4.2-37)', NEW.communication_id, NEW.cutoff_date, (c.sent_at AT TIME ZONE 'UTC')::date),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_disconnect_notice_fact() IS
    'v5.4.2-37 (R3). BEFORE INSERT on disconnect_notice_facts: the communication is this utility''s own disconnection notice, not a copy [R3c]; recorded in this transaction [R3e]; and the day it names is not before the day it was sent [R3b].';
CREATE TRIGGER b_enforce_disconnect_notice_fact BEFORE INSERT ON public.disconnect_notice_facts FOR EACH ROW EXECUTE FUNCTION public.enforce_disconnect_notice_fact();
ALTER TABLE public.disconnect_notice_facts ENABLE ALWAYS TRIGGER b_enforce_disconnect_notice_fact;

CREATE OR REPLACE FUNCTION public.require_disconnect_notice_fact() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.disconnect_notice_facts f WHERE f.communication_id = NEW.id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication %s: a disconnection notice names the day service will be cut off (disconnect_notice_facts) [R3a] (v5.4.2-37)', NEW.id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$fn$;
COMMENT ON FUNCTION public.require_disconnect_notice_fact() IS
    'v5.4.2-37 (R3). At commit, on a disconnection notice that is not a copy and not brought over from the old system: the day it names is recorded [R3a].';
CREATE CONSTRAINT TRIGGER zz_require_disconnect_notice_fact AFTER INSERT ON public.communications
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.kind = 'disconnection_notice' AND NEW.copies_communication_id IS NULL AND NOT NEW.is_load)
    EXECUTE FUNCTION public.require_disconnect_notice_fact();
ALTER TABLE public.communications ENABLE ALWAYS TRIGGER zz_require_disconnect_notice_fact;

CREATE OR REPLACE FUNCTION public.enforce_collections_decision_notice() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    d public.collections_decisions%ROWTYPE;
BEGIN
    PERFORM public.lateness_tenant_check('collections_decision_notices', NEW.tenant_id);
    PERFORM public.assert_rule_read_committed('citing a notice');
    SELECT * INTO d FROM public.collections_decisions x WHERE x.id = NEW.decision_id AND x.tenant_id = NEW.tenant_id;
    IF NOT FOUND OR d.recorded_txid IS DISTINCT FROM txid_current() THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s: its notices are cited in the transaction that records it, never later [R1g] (v5.4.2-37)', NEW.decision_id),
            ERRCODE = 'check_violation';
    END IF;
    IF d.act NOT IN ('disconnect_order', 'disconnect_execute') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s is about a %s: only a cut-off order or a cut-off rests on a notice [R2j] (v5.4.2-37)', d.id, d.act),
            ERRCODE = 'check_violation';
    END IF;
    -- Held to commit, so an exemption is not ended under a decision that may
    -- rest on it; one being ended is waited for, and read as ended at commit.
    PERFORM 1 FROM public.notice_language_exemptions x WHERE x.tenant_id = NEW.tenant_id AND x.effective_to IS NULL ORDER BY x.id FOR SHARE;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_collections_decision_notice() IS
    'v5.4.2-37 (R2). BEFORE INSERT on collections_decision_notices, under READ COMMITTED: written in the decision''s own transaction [R1g]; the decision is an order or an execution [R2j]. Holds the utility''s open language exemptions to commit. What the notice must be is checked at commit, against the tariff the decision cites (enforce_disconnect_rules_cited).';
CREATE TRIGGER b_enforce_collections_decision_notice BEFORE INSERT ON public.collections_decision_notices FOR EACH ROW EXECUTE FUNCTION public.enforce_collections_decision_notice();
ALTER TABLE public.collections_decision_notices ENABLE ALWAYS TRIGGER b_enforce_collections_decision_notice;

CREATE OR REPLACE FUNCTION public.disconnect_languages_missing(p_decision_id uuid) RETURNS text[]
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT coalesce(array_agg(DISTINCT format('%s in %s', s.step ->> 'id', g.lang)), '{}')
      FROM public.collections_decision_rules r
      JOIN public.disconnect_tariffs t ON t.id = r.disconnect_tariff_id
     CROSS JOIN LATERAL jsonb_array_elements(coalesce(t.terms #> '{notices,steps}', '[]'::jsonb)) s(step)
     CROSS JOIN LATERAL jsonb_array_elements_text(s.step -> 'languages') g(lang)
     WHERE r.decision_id = p_decision_id
       AND NOT EXISTS (SELECT 1 FROM public.collections_decision_notices n JOIN public.communications c ON c.id = n.communication_id
                        WHERE n.decision_id = p_decision_id AND n.service_type = r.service_type AND n.step_id = s.step ->> 'id'
                          AND (c.language = g.lang
                               OR EXISTS (SELECT 1 FROM public.notice_language_exemptions x
                                           WHERE x.tenant_id = r.tenant_id AND x.language = g.lang
                                             AND daterange(x.effective_from, x.effective_to, '[)') @> (c.sent_at AT TIME ZONE 'UTC')::date)))
$fn$;
COMMENT ON FUNCTION public.disconnect_languages_missing(uuid) IS
    'v5.4.2-37 (R2, R8). The languages a decision''s tariff requires of a notice step that no cited sending of that step carries, and that no exemption excuses on the day such a sending went out. Empty when none is missing.';
REVOKE ALL ON FUNCTION public.disconnect_languages_missing(uuid) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.disconnect_languages_missing(uuid) TO tally_app;

CREATE OR REPLACE FUNCTION public.enforce_notice_language_exemption() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_user uuid;
BEGIN
    IF TG_OP = 'INSERT' THEN
        PERFORM public.lateness_tenant_check('notice_language_exemptions', NEW.tenant_id);
        NEW.ended_at := NULL;
        NEW.ended_by := NULL;
        RETURN NEW;
    END IF;
    PERFORM public.assert_rule_read_committed('ending a language exemption');
    IF OLD.effective_to IS NOT NULL OR NEW.effective_to IS NULL
       OR (to_jsonb(NEW) - 'effective_to') IS DISTINCT FROM (to_jsonb(OLD) - 'effective_to') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice_language_exemptions %s: its one change is an end, given once [R8b] (v5.4.2-37)', OLD.id),
            ERRCODE = 'check_violation';
    END IF;
    BEGIN
        v_user := NULLIF(pg_catalog.current_setting('app.user_id', true), '')::uuid;
    EXCEPTION WHEN OTHERS THEN
        v_user := NULL;
    END;
    NEW.ended_at := pg_catalog.now();
    NEW.ended_by := (SELECT u.id FROM public.users u WHERE u.id = v_user AND (u.tenant_id = NEW.tenant_id OR u.role = 'platform_admin'));
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_language_exemption() IS
    'v5.4.2-37 (R8). BEFORE INSERT OR UPDATE on notice_language_exemptions: the writer is the utility''s own; the one change is an end, given once, under READ COMMITTED, stamped with who and when [R8b].';
CREATE TRIGGER b_enforce_notice_language_exemption BEFORE INSERT OR UPDATE ON public.notice_language_exemptions FOR EACH ROW EXECUTE FUNCTION public.enforce_notice_language_exemption();
ALTER TABLE public.notice_language_exemptions ENABLE ALWAYS TRIGGER b_enforce_notice_language_exemption;

CREATE OR REPLACE FUNCTION public.enforce_notice_exemption_unrelied() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_dec     uuid;
    v_missing text[];
BEGIN
    FOR v_dec IN SELECT DISTINCT d.id FROM public.collections_decisions d
                   JOIN public.collections_decision_notices n ON n.decision_id = d.id
                   JOIN public.communications c ON c.id = n.communication_id
                  WHERE d.tenant_id = NEW.tenant_id AND d.outcome = 'eligible'
                    AND (c.sent_at AT TIME ZONE 'UTC')::date >= NEW.effective_to LOOP
        v_missing := public.disconnect_languages_missing(v_dec);
        IF cardinality(v_missing) > 0 THEN
            RAISE EXCEPTION USING
                MESSAGE = format('notice_language_exemptions %s cannot end on %s: decision %s rests on a notice sent under it on or after that day (%s) [R8a] (v5.4.2-37)', NEW.id, NEW.effective_to, v_dec, array_to_string(v_missing, ', ')),
                ERRCODE = 'check_violation';
        END IF;
    END LOOP;
    RETURN NULL;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_exemption_unrelied() IS
    'v5.4.2-37 (R8). AFTER UPDATE on notice_language_exemptions: an end leaves every eligible decision''s notices in the languages its tariff requires, or excused [R8a]. A decision being recorded holds the exemption, so the end waits and then sees it.';
CREATE TRIGGER c_enforce_notice_exemption_unrelied AFTER UPDATE ON public.notice_language_exemptions FOR EACH ROW EXECUTE FUNCTION public.enforce_notice_exemption_unrelied();
ALTER TABLE public.notice_language_exemptions ENABLE ALWAYS TRIGGER c_enforce_notice_exemption_unrelied;


-- ----------------------------------------------------------------------------
-- 8. The weather's guards (R5)
-- ----------------------------------------------------------------------------
-- One lock per thing observed: a correction takes it alone, a decision that
-- reads the entry shares it.
CREATE OR REPLACE FUNCTION public.weather_lock_key(p_table text, p_row jsonb) RETURNS bigint
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT hashtextextended(concat_ws('/', p_table, p_row ->> 'station_code', p_row ->> 'reading_date',
                                      extract(epoch FROM (p_row ->> 'issued_at')::timestamptz)::text, p_row ->> 'hours', p_row ->> 'county_place_id', p_row ->> 'starts_on'), 0)
$fn$;
COMMENT ON FUNCTION public.weather_lock_key(text, jsonb) IS
    'v5.4.2-37 (R5). The advisory lock of one thing observed: a station''s day, a station''s forecast of so many hours issued at an instant, a county''s advisory from a day.';
REVOKE ALL ON FUNCTION public.weather_lock_key(text, jsonb) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.weather_lock_key(text, jsonb) TO tally_app;

CREATE OR REPLACE FUNCTION public.enforce_weather_entry() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_row   jsonb;
    v_same  text := CASE TG_TABLE_NAME WHEN 'weather_station_readings' THEN 't.station_code = $1.station_code AND t.reading_date = $1.reading_date'
                                       WHEN 'weather_forecasts' THEN 't.station_code = $1.station_code AND t.issued_at = $1.issued_at AND t.hours = $1.hours'
                                       ELSE 't.county_place_id = $1.county_place_id AND t.starts_on = $1.starts_on' END;
    v_live  uuid;
    v_at    timestamptz;
BEGIN
    PERFORM public.assert_rule_read_committed(format('an entry of %s', TG_TABLE_NAME));
    NEW.recorded_at := pg_catalog.now();
    v_row := to_jsonb(NEW);
    IF (TG_TABLE_NAME = 'weather_station_readings' AND NOT coalesce((v_row ->> 'reading_date')::date < (pg_catalog.now() AT TIME ZONE 'UTC')::date AND isfinite((v_row ->> 'reading_date')::date), false))
       OR (TG_TABLE_NAME = 'weather_forecasts' AND NOT coalesce((v_row ->> 'issued_at')::timestamptz <= pg_catalog.now() AND isfinite((v_row ->> 'issued_at')::timestamptz), false)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: a day is read once it is over, and a forecast once it is issued (%s) [R5e] (v5.4.2-37)', TG_TABLE_NAME, coalesce(v_row ->> 'reading_date', v_row ->> 'issued_at')),
            ERRCODE = 'check_violation';
    END IF;
    IF TG_TABLE_NAME = 'heat_advisories' AND NOT EXISTS (SELECT 1 FROM public.places p WHERE p.id = (v_row ->> 'county_place_id')::uuid AND p.kind_code = 'county') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('heat_advisories: %s is not a county (v5.4.2-37)', v_row ->> 'county_place_id'),
            ERRCODE = 'foreign_key_violation';
    END IF;
    PERFORM pg_advisory_xact_lock(public.weather_lock_key(TG_TABLE_NAME, v_row));
    EXECUTE format('SELECT t.id, t.recorded_at FROM public.%I t WHERE %s AND NOT EXISTS (SELECT 1 FROM public.%I s WHERE s.supersedes_id = t.id)', TG_TABLE_NAME, v_same, TG_TABLE_NAME)
       INTO v_live, v_at USING NEW;
    IF NEW.supersedes_id IS DISTINCT FROM v_live THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: the live entry for this is %s; a second entry is a correction and names that one (this one names %s) [R5d] (v5.4.2-37)',
                             TG_TABLE_NAME, coalesce(v_live::text, 'none'), coalesce(NEW.supersedes_id::text, 'none')),
            ERRCODE = 'check_violation';
    END IF;
    IF v_at > NEW.recorded_at THEN    -- lesson history-stamped-at-xact-start
        RAISE EXCEPTION USING
            MESSAGE = format('%s: entry %s was recorded after this transaction began; retry the correction (v5.4.2-37)', TG_TABLE_NAME, v_live),
            ERRCODE = 'serialization_failure';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_weather_entry() IS
    'v5.4.2-37 (R5). BEFORE INSERT on the three weather tables, under READ COMMITTED and one lock per thing observed: a day that is over, a forecast already issued [R5e]; an advisory''s place is a county; the first entry names nothing and every later one names the live entry of the same thing [R5d]. Stamps recorded_at.';

CREATE OR REPLACE FUNCTION public.enforce_collections_decision_weather() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    d       public.collections_decisions%ROWTYPE;
    v_table text;
    v_id    uuid := coalesce(NEW.reading_id, NEW.forecast_id, NEW.heat_advisory_id);
    v_row   jsonb;
    v_next  uuid;
BEGIN
    PERFORM public.lateness_tenant_check('collections_decision_weather', NEW.tenant_id);
    PERFORM public.assert_rule_read_committed('citing the weather');
    -- Two records, or none, are the CHECK's to refuse.
    IF num_nonnulls(NEW.reading_id, NEW.forecast_id, NEW.heat_advisory_id) <> 1 THEN
        RETURN NEW;
    END IF;
    SELECT * INTO d FROM public.collections_decisions x WHERE x.id = NEW.decision_id AND x.tenant_id = NEW.tenant_id;
    IF NOT FOUND OR d.recorded_txid IS DISTINCT FROM txid_current() THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s: the weather it read is cited in the transaction that records it, never later [R1g] (v5.4.2-37)', NEW.decision_id),
            ERRCODE = 'check_violation';
    END IF;
    IF d.act NOT IN ('disconnect_order', 'disconnect_execute') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s is about a %s: only a cut-off order or a cut-off reads the weather [R5f] (v5.4.2-37)', d.id, d.act),
            ERRCODE = 'check_violation';
    END IF;
    v_table := CASE WHEN NEW.reading_id IS NOT NULL THEN 'weather_station_readings' WHEN NEW.forecast_id IS NOT NULL THEN 'weather_forecasts' ELSE 'heat_advisories' END;
    EXECUTE format('SELECT to_jsonb(t) FROM public.%I t WHERE t.id = $1', v_table) INTO v_row USING v_id;
    IF v_row IS NULL THEN    -- the foreign key's to refuse
        RETURN NEW;
    END IF;
    PERFORM pg_advisory_xact_lock_shared(public.weather_lock_key(v_table, v_row));
    EXECUTE format('SELECT s.id FROM public.%I s WHERE s.supersedes_id = $1', v_table) INTO v_next USING v_id;
    IF v_next IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s: entry %s of %s has been corrected by %s; read that one [R5b] (v5.4.2-37)', d.id, v_id, v_table, v_next),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_collections_decision_weather() IS
    'v5.4.2-37 (R5). BEFORE INSERT on collections_decision_weather, under READ COMMITTED: written in the decision''s own transaction [R1g]; the decision is an order or an execution [R5f]; the entry has not been corrected [R5b]. Shares the lock a correction takes, to commit. A later correction leaves the citation as it was: it is what the decision read.';
CREATE TRIGGER b_enforce_collections_decision_weather BEFORE INSERT ON public.collections_decision_weather FOR EACH ROW EXECUTE FUNCTION public.enforce_collections_decision_weather();
ALTER TABLE public.collections_decision_weather ENABLE ALWAYS TRIGGER b_enforce_collections_decision_weather;


-- ----------------------------------------------------------------------------
-- 9. At commit: a decision that may cut off service rests on its rules, its
--    notices and the weather (R1, R2, R3, R5)
-- ----------------------------------------------------------------------------
-- Whether a cut-off has already been carried out on a notice. Asked when a
-- decision cites it, and again when a crew's visit is recorded: two cut-offs may
-- both be decided before either is carried out.
CREATE OR REPLACE FUNCTION public.disconnect_notice_used(p_communication_id uuid, p_decision_id uuid, p_meter_id uuid) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT EXISTS (
        SELECT 1 FROM public.collections_decision_notices u
          JOIN public.collections_decisions ud ON ud.id = u.decision_id AND ud.act = 'disconnect_execute'
          JOIN public.service_order_field_visits f ON f.collections_decision_id = ud.id AND f.outcome = 'executed'
          JOIN public.service_orders o ON o.id = f.service_order_id
         WHERE u.communication_id = p_communication_id AND ud.id <> p_decision_id
           AND o.collections_decision_id IS DISTINCT FROM p_decision_id    -- an order's own cut-off is not an earlier one
           -- It still serves another meter, one already there before that day:
           -- a meter set since is the same service, restored.
           AND (p_meter_id IS NULL OR f.expected_meter_id IS NULL OR f.expected_meter_id = p_meter_id
                OR NOT EXISTS (SELECT 1 FROM public.meter_deployments m
                                WHERE m.meter_id = p_meter_id AND m.location_id = o.location_id
                                  AND m.install_date < (f.arrived_at AT TIME ZONE 'UTC')::date
                                  AND (m.removal_date IS NULL OR m.removal_date > (f.arrived_at AT TIME ZONE 'UTC')::date))))
$fn$;
COMMENT ON FUNCTION public.disconnect_notice_used(uuid, uuid, uuid) IS
    'v5.4.2-37 (R2m). Whether a cut-off other than the decision''s own has been carried out on this notice, for this meter, for a meter nobody named, or for one set at the premises on or after that cut-off''s day. A visit that cut nothing off uses nothing.';
REVOKE ALL ON FUNCTION public.disconnect_notice_used(uuid, uuid, uuid) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.disconnect_notice_used(uuid, uuid, uuid) TO tally_app;

CREATE OR REPLACE FUNCTION public.enforce_visit_notice_unused() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_used uuid;
BEGIN
    SELECT x.communication_id INTO v_used FROM public.collections_decision_notices x
     WHERE x.decision_id = NEW.collections_decision_id AND public.disconnect_notice_used(x.communication_id, x.decision_id, NEW.expected_meter_id)
     ORDER BY x.communication_id LIMIT 1;
    IF FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('field visit: service has already been cut off on communication %s, which decision %s rests on; another cut-off needs its own notice [R2m] (v5.4.2-37)', v_used, NEW.collections_decision_id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_visit_notice_unused() IS
    'v5.4.2-37 (R2m). BEFORE INSERT on service_order_field_visits, on an executed one: no notice its decision rests on has served a cut-off already. Named to run after b_enforce_field_visit, which holds the premises'' cut-off lock and finds the meter, so of two visits at once the second sees the first.';
REVOKE ALL ON FUNCTION public.enforce_visit_notice_unused() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER c_enforce_visit_notice_unused BEFORE INSERT ON public.service_order_field_visits
    FOR EACH ROW WHEN (NEW.outcome = 'executed') EXECUTE FUNCTION public.enforce_visit_notice_unused();
ALTER TABLE public.service_order_field_visits ENABLE ALWAYS TRIGGER c_enforce_visit_notice_unused;

CREATE OR REPLACE FUNCTION public.enforce_disconnect_rules_cited() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_what     text := format('collections decision %s (%s)', NEW.id, NEW.act);
    v_services text[] := public.disconnect_services(NEW);
    v_service  text;
    v_law      public.collections_decision_rules%ROWTYPE;
    v_tariff   public.collections_decision_rules%ROWTYPE;
    r_law      public.disconnect_rules%ROWTYPE;
    r_tariff   public.disconnect_tariffs%ROWTYPE;
    v_loose    text[];
    v_steps    jsonb;
    s          jsonb;
    n          record;
    v_known    text[] := '{}';
    v_day      date;
    v_said     text[];
    v_named    date;
    v_missing  text[];
    v_bad      text;
    v_cold     jsonb;
    v_count    integer;
    v_wait     text;
    v_first    date;       -- the step's first sending, and its last
    v_last     date;
    v_prior    jsonb;      -- the step before, and its last sending
    v_gone     date;
    v_left     timestamptz;    -- the step's last sending
    v_begun    timestamptz;    -- its first
    v_between  integer;
    v_since    timestamptz;    -- the last of the step before
    v_early    integer;
    v_honest   boolean;
    v_used     uuid[];     -- the sendings this service's steps have taken
BEGIN
    IF v_services IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: its bill charges for no service it could stop at these premises [R1e] (v5.4.2-37)', v_what),
            ERRCODE = 'check_violation';
    END IF;
    IF v_services = '{}' THEN    -- no meter and no bill says: what it cites
        SELECT coalesce(array_agg(DISTINCT c.service_type ORDER BY c.service_type), '{service}') INTO v_services
          FROM public.collections_decision_rules c WHERE c.decision_id = NEW.id;
    END IF;
    FOREACH v_service IN ARRAY v_services LOOP
        SELECT * INTO v_law FROM public.collections_decision_rules c WHERE c.decision_id = NEW.id AND c.service_type = v_service AND c.disconnect_rule_id IS NOT NULL;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: no law row is cited for the %s it would stop [R1a] (v5.4.2-37)', v_what, v_service),
                ERRCODE = 'check_violation';
        END IF;
        SELECT * INTO v_tariff FROM public.collections_decision_rules c WHERE c.decision_id = NEW.id AND c.service_type = v_service AND c.disconnect_tariff_id IS NOT NULL;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: no tariff row is cited for the %s it would stop; where the utility has no rule nobody is cut off (no_rule_in_force) [R1b] (v5.4.2-37)', v_what, v_service),
                ERRCODE = 'check_violation';
        END IF;
        IF (v_law.customer_class, v_law.ground, v_law.system_kind, v_law.state_code) IS DISTINCT FROM (v_tariff.customer_class, v_tariff.ground, v_tariff.system_kind, v_tariff.state_code) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: its %s law is cited for %s customers and %s, its tariff for %s and %s [R1c] (v5.4.2-37)', v_what, v_service, v_law.customer_class, v_law.ground, v_tariff.customer_class, v_tariff.ground),
                ERRCODE = 'check_violation';
        END IF;
        SELECT * INTO r_law FROM public.disconnect_rules r WHERE r.id = v_law.disconnect_rule_id;
        SELECT * INTO r_tariff FROM public.disconnect_tariffs t WHERE t.id = v_tariff.disconnect_tariff_id;
        -- Measured again, by the same comparison as when the tariff was
        -- written: the law may have tightened since.
        v_loose := public.disconnect_tariff_compare(to_jsonb(r_tariff), jsonb_build_array(to_jsonb(r_law)));
        IF cardinality(v_loose) > 0 THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: the tariff it cites for %s is now looser than the law: %s [R1h] (v5.4.2-37)', v_what, v_service, array_to_string(v_loose, '; ')),
                ERRCODE = 'check_violation';
        END IF;
        CONTINUE WHEN NEW.act = 'notice';

        -- R2: every step has its sendings, and every sending is good for it.
        v_steps := coalesce(r_tariff.terms #> '{notices,steps}', '[]'::jsonb);
        v_prior := NULL;
        v_gone := NULL;    -- each service's steps are their own
        v_since := NULL;
        v_used := '{}';
        FOR s IN SELECT x FROM jsonb_array_elements(v_steps) x LOOP
            v_known := v_known || (v_service || '/' || (s ->> 'id'));
            v_count := 0;
            v_first := NULL;
            v_last := NULL;
            v_left := NULL;
            v_begun := NULL;
            FOR n IN SELECT c.* FROM public.collections_decision_notices x JOIN public.communications c ON c.id = x.communication_id
                      WHERE x.decision_id = NEW.id AND x.service_type = v_service AND x.step_id = s ->> 'id' ORDER BY c.sent_at, c.id LOOP
                v_count := v_count + 1;
                IF n.id = ANY (v_used) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s is cited for two steps; one sending is one step [R2k] (v5.4.2-37)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                v_used := v_used || n.id;
                v_day := (n.sent_at AT TIME ZONE 'UTC')::date;
                v_first := least(v_first, v_day);
                v_last := greatest(v_last, v_day);
                -- Before 10:00 UTC it may still have been the day before where it
                -- was sent (L1): what refuses for good allows for either.
                v_early := CASE WHEN (n.sent_at AT TIME ZONE 'UTC')::time < '10:00' THEN 1 ELSE 0 END;
                v_left := greatest(v_left, n.sent_at);
                v_begun := least(v_begun, n.sent_at);
                IF n.copies_communication_id IS NOT NULL THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s is a copy sent to someone else, not the customer''s notice [R2c] (v5.4.2-37)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                IF n.is_load THEN    -- L4
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s was brought over from the old system; the utility sends its own notice [R2n] (v5.4.2-37)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                IF n.kind IS DISTINCT FROM s ->> 'notice' OR NOT (s -> 'channels') ? n.channel THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: step %s is a %s by %s; communication %s is a %s by %s [R2d] (v5.4.2-37)', v_what, s ->> 'id', s ->> 'notice', s -> 'channels', n.id, n.kind, n.channel),
                        ERRCODE = 'check_violation';
                END IF;
                -- A disconnection notice threatens what its own decision was
                -- about: that customer, premises, meter, service and ground.
                IF n.customer_id IS DISTINCT FROM NEW.customer_id OR n.location_id IS DISTINCT FROM NEW.location_id
                   OR (n.kind = 'disconnection_notice' AND NOT EXISTS (
                           SELECT 1 FROM public.collections_decisions nd JOIN public.collections_decision_rules nr ON nr.decision_id = nd.id
                            WHERE nd.id = n.collections_decision_id AND (nd.meter_id IS NULL OR nd.meter_id = NEW.meter_id)
                              AND nr.service_type = v_service AND nr.ground = v_tariff.ground)) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s did not give this customer notice of a cut-off of %s at these premises for %s [R2b] (v5.4.2-37)', v_what, n.id, v_service, v_tariff.ground),
                        ERRCODE = 'check_violation';
                END IF;
                -- A bill cancelled, or paid, takes its notice with it: what is
                -- owed since then has had none. Of a consolidated bill, the notice
                -- stands on a bill inside it, for this service at these premises,
                -- issued by the time it went out and still owed; one that charges
                -- no service counts only where none here charged this one.
                IF EXISTS (SELECT 1 FROM public.invoices b WHERE b.id = n.invoice_id AND (b.status = 'void' OR (b.status = 'paid' AND v_tariff.ground = 'nonpayment')))
                   OR (EXISTS (SELECT 1 FROM public.invoices b WHERE b.parent_invoice_id = n.invoice_id AND b.tenant_id = n.tenant_id)
                       AND NOT EXISTS (
                           SELECT 1 FROM public.invoices b
                            WHERE b.parent_invoice_id = n.invoice_id AND b.tenant_id = n.tenant_id AND coalesce(b.location_id = n.location_id, true)
                              AND b.status <> 'void' AND public.is_invoice_issued(b.status) AND NOT (b.status = 'paid' AND v_tariff.ground = 'nonpayment')
                              AND coalesce(b.first_issued_at, '-infinity') <= n.sent_at    -- brought over without its day: long ago (-10)
                              AND (EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = b.id AND l.service_type = v_service)
                                   OR (NOT EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = b.id AND l.service_type <> 'general')
                                       AND NOT EXISTS (SELECT 1 FROM public.invoices o JOIN public.invoice_line_items l ON l.invoice_id = o.id
                                                        WHERE o.parent_invoice_id = n.invoice_id AND o.tenant_id = n.tenant_id AND coalesce(o.location_id = n.location_id, true)
                                                          AND coalesce(o.first_issued_at, CASE WHEN o.status <> 'void' AND public.is_invoice_issued(o.status) THEN '-infinity'::timestamptz END) <= n.sent_at AND l.service_type = v_service))))) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: the bill communication %s was about has been paid or voided; what is owed now needs its own notice [R2l] (v5.4.2-37)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                -- An agency's payment returned by the bank: the day the notice
                -- named is spent, and the customer is told again (Kyle 2026-12-02).
                -- Returned is what the ledger says, in part or whole, on the day
                -- it says; failing that, or where the bank's code ended it, the day
                -- the payment's end was recorded. A
                -- refund to the agency is no payment of its own. Meant for one bill
                -- or line, it counts where that is the notice's: its bill, the one
                -- around it, or one inside it for this service here; a bill and its
                -- corrections are one.
                IF n.kind = 'disconnection_notice' AND v_tariff.ground = 'nonpayment' AND EXISTS (
                       SELECT 1 FROM public.payments p
                        CROSS JOIN LATERAL (
                              SELECT max(l.created_at) AS at FROM public.account_ledger l
                               WHERE l.id = ANY (public.ledger_tree_ids(public.cash_arrival_entry('payment', p.id))) AND l.transaction_type = 'nsf'
                                 AND l.amount + coalesce((SELECT sum(u.amount) FROM public.account_ledger u WHERE u.id = ANY (public.ledger_tree_ids(l.id))), 0) > 0) back
                        WHERE p.tenant_id = NEW.tenant_id AND p.customer_id = NEW.customer_id AND p.payer_class = 'agency' AND p.payment_method <> 'refund'
                          AND greatest(back.at, CASE WHEN (p.status = 'nsf' AND back.at IS NULL) OR (p.status = 'reversed' AND p.return_code IS NOT NULL)
                                                     THEN coalesce(p.status_recorded_at, p.created_at) END) >= n.sent_at
                          AND (p.restricted_to_invoice_id IS NULL OR EXISTS (
                                   SELECT 1 FROM (SELECT n.invoice_id AS id
                                                  UNION ALL SELECT i.parent_invoice_id FROM public.invoices i WHERE i.id = n.invoice_id
                                                  UNION ALL SELECT b.id FROM public.invoices b
                                                   WHERE b.parent_invoice_id = n.invoice_id AND coalesce(b.location_id = n.location_id, true)
                                                     AND (EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = b.id AND l.service_type = v_service)
                                                          OR NOT EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = b.id AND l.service_type <> 'general'))) x
                                    WHERE x.id IS NOT NULL AND public.invoice_lineage_root(x.id) = public.invoice_lineage_root(p.restricted_to_invoice_id)))
                          AND (p.restricted_to_line_item_id IS NULL OR EXISTS (
                                   SELECT 1 FROM public.invoice_line_items l WHERE l.id = p.restricted_to_line_item_id AND l.service_type IN (v_service, 'general')))) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: an agency''s payment was returned after communication %s went out; the customer is given notice again [R2o] (v5.4.2-37; Kyle 2026-12-02)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                -- What stops a notice spends one already out (Kyle 2026-12-30): a
                -- payment plan, a medical hold, or a stay or moratorium that stood at
                -- any time since it went out, where the utility's rule has it stop a
                -- notice. A bankruptcy stays open to the court's discharge, for years,
                -- so only one recorded since the notice spends it; whether an open one
                -- still protects is the core's (11 U.S.C. 366). Each stands until its
                -- end is recorded; a medical hold,
                -- until its last day too, an evening's sending being that day's (L1).
                IF n.kind = 'disconnection_notice' AND EXISTS (
                       SELECT 1 FROM public.customer_program_enrollments e
                         JOIN public.customer_program_enrollment_events v ON v.enrollment_id = e.id AND v.to_status = 'active'
                        WHERE e.tenant_id = NEW.tenant_id AND e.customer_id = NEW.customer_id
                          AND (r_tariff.terms #> '{stops,notice}') ? CASE e.program_type WHEN 'medical_certificate' THEN 'medical_hold' WHEN 'payment_arrangement' THEN 'payment_arrangement' WHEN 'bankruptcy_automatic_stay' THEN 'bankruptcy_stay'
                                                                                           WHEN 'military_deployment_scra' THEN 'military_scra' WHEN 'regulatory_moratorium' THEN 'regulatory_moratorium' ELSE '' END
                          AND NOT (e.program_type = 'medical_certificate' AND coalesce(e.effective_end_date < v_day - v_early, false))
                          AND NOT (e.program_type = 'bankruptcy_automatic_stay' AND v.recorded_at <= n.sent_at)
                          AND NOT EXISTS (SELECT 1 FROM public.customer_program_enrollment_events w
                                           WHERE w.enrollment_id = e.id AND w.from_status = 'active' AND w.recorded_at >= v.recorded_at AND w.recorded_at <= n.sent_at)) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: a payment plan or a hold stood after communication %s went out; a later cut-off needs a new notice, with a new date [R2p] (v5.4.2-37; Kyle 2026-12-30)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                -- One that came back told nobody. Back after the cut-off, it is
                -- not in this decision, and the cut-off stands.
                IF EXISTS (SELECT 1 FROM public.communication_events o WHERE o.communication_id = n.id AND o.outcome IN ('bounced', 'returned')) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s came back; correct the address and send a new notice, with a new date [R2q] (v5.4.2-37; Kyle 2026-12-30)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                -- One warning, one cut-off (of a meter).
                IF public.disconnect_notice_used(n.id, NEW.id, NEW.meter_id) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: service has already been cut off on communication %s; another cut-off needs its own notice [R2m] (v5.4.2-37)', v_what, n.id),
                        ERRCODE = 'check_violation';
                END IF;
                IF v_day > NEW.evaluation_date THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s went out %s, after the day decided (%s) [R2h] (v5.4.2-37)', v_what, n.id, v_day, NEW.evaluation_date),
                        ERRCODE = 'check_violation';
                END IF;
                IF NEW.evaluation_date - v_day < (s #>> '{wait,count}')::integer THEN    -- L2
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s went out %s, %s days before; step %s waits %s %s [R2g] (v5.4.2-37)', v_what, n.id, v_day, NEW.evaluation_date - v_day, s ->> 'id', s #>> '{wait,count}', s #>> '{wait,unit}'),
                        ERRCODE = 'check_violation';
                END IF;
                IF s #>> '{good_for,kind}' = 'days' AND NEW.evaluation_date - v_day > (s #>> '{good_for,days}')::integer THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: communication %s went out %s, %s days before; step %s is good for %s days, then a new notice is sent [R2i] (v5.4.2-37)', v_what, n.id, v_day, NEW.evaluation_date - v_day, s ->> 'id', s #>> '{good_for,days}'),
                        ERRCODE = 'check_violation';
                END IF;
                SELECT v.contents INTO v_said FROM public.notice_template_variants x JOIN public.notice_template_versions v ON v.id = x.version_id WHERE x.id = n.template_variant_id;
                SELECT string_agg(k, ', ') INTO v_bad FROM jsonb_array_elements_text(s -> 'contents') k WHERE NOT coalesce(k = ANY (v_said), false);
                IF v_bad IS NOT NULL THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('%s: the wording of communication %s does not say %s, which step %s requires [R2f] (v5.4.2-37)', v_what, n.id, v_bad, s ->> 'id'),
                        ERRCODE = 'check_violation';
                END IF;
                IF n.kind = 'disconnection_notice' THEN
                    SELECT f.cutoff_date INTO v_named FROM public.disconnect_notice_facts f WHERE f.communication_id = n.id;
                    -- The day it named, by the utility's rule in force the day it
                    -- went out, for what it was decided on: a notice too short
                    -- when it went out is not mended by waiting. The rule of the
                    -- day of the cut-off is asked above, of the days that passed
                    -- (R2g). A step since renamed: the longest wait of its kind.
                    -- Each day it may have gone out, by that day's own rule.
                    SELECT bool_or(v_named - w.day >= w.wait), string_agg(DISTINCT w.wait::text, ' or ') INTO v_honest, v_wait
                      FROM (SELECT q.day, coalesce(max((o.step #>> '{wait,count}')::integer) FILTER (WHERE o.step ->> 'id' = s ->> 'id'), max((o.step #>> '{wait,count}')::integer)) AS wait
                              FROM (SELECT v_day - k AS day FROM generate_series(0, v_early) k) q
                              JOIN public.collections_decision_rules nr ON nr.decision_id = n.collections_decision_id AND nr.disconnect_tariff_id IS NOT NULL AND nr.service_type = v_service
                              JOIN public.disconnect_tariffs nt ON nt.tenant_id = nr.tenant_id AND nt.state_code = nr.state_code AND nt.service_type = nr.service_type
                                   AND nt.system_kind = nr.system_kind AND nt.customer_class = nr.customer_class AND nt.ground = nr.ground
                                   AND daterange(nt.effective_from, nt.effective_to, '[)') @> q.day
                             CROSS JOIN LATERAL jsonb_array_elements(coalesce(nt.terms #> '{notices,steps}', '[]'::jsonb)) o(step)
                             WHERE o.step ->> 'notice' = n.kind
                             GROUP BY q.day) w;
                    IF v_wait IS NULL THEN
                        RAISE EXCEPTION USING
                            MESSAGE = format('%s: the utility had no rule for such a notice in force on %s, when communication %s went out, so nothing says what day it could name [R3f] (v5.4.2-37)', v_what, v_day, n.id),
                            ERRCODE = 'check_violation';
                    END IF;
                    IF NOT v_honest THEN
                        RAISE EXCEPTION USING
                            MESSAGE = format('%s: communication %s went out %s and named %s; the rule it was sent under gives at least %s days, so it warned of nothing [R3f] (v5.4.2-37)', v_what, n.id, v_day, v_named, v_wait),
                            ERRCODE = 'check_violation';
                    END IF;
                    -- A notice sent before -37 names no day.
                    IF v_named IS NULL OR (NEW.act = 'disconnect_execute' AND v_named > NEW.evaluation_date) THEN
                        RAISE EXCEPTION USING
                            MESSAGE = format('%s: communication %s says service will be cut off on %s; nobody is cut off before the day their notice names [R3d] (v5.4.2-37)', v_what, n.id, coalesce(v_named::text, 'no day')),
                            ERRCODE = 'check_violation';
                    END IF;
                END IF;
            END LOOP;
            IF v_count = 0 THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('%s: no sending is cited for step %s of its %s tariff [R2a] (v5.4.2-37)', v_what, s ->> 'id', v_service),
                    ERRCODE = 'check_violation';
            END IF;
            -- In order (CI-068). Every step's days have run by the act (R2g); a
            -- step that says so, before the next goes out.
            IF v_first < v_gone THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('%s: step %s went out %s, before step %s (%s), which comes first [R2k] (v5.4.2-37)', v_what, s ->> 'id', v_first, v_prior ->> 'id', v_gone),
                    ERRCODE = 'check_violation';
            END IF;
            v_between := public.disconnect_notice_days(v_since, v_begun);
            IF v_prior ->> 'wait_until' = 'next_step' AND v_between < (v_prior #>> '{wait,count}')::integer THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('%s: step %s went out %s days after step %s; that one waits %s %s before the next [R2k] (v5.4.2-37)', v_what, s ->> 'id', v_between, v_prior ->> 'id', v_prior #>> '{wait,count}', v_prior #>> '{wait,unit}'),
                    ERRCODE = 'check_violation';
            END IF;
            v_prior := s;
            v_gone := v_last;
            v_since := v_left;
        END LOOP;

        -- R5: what the freeze rule asks about was read. An order waits for the
        -- day of the cut-off; what the readings mean is the core's to judge.
        v_cold := r_tariff.terms #> '{weather,cold}';
        CONTINUE WHEN NEW.act <> 'disconnect_execute' OR r_tariff.terms #>> '{weather,kind}' = 'none' OR v_cold ->> 'kind' = 'none'
                   OR NOT coalesce(public.disconnect_in_season(r_tariff.terms #> '{weather,season}', to_char(NEW.evaluation_date, 'MMDD')::integer), true);
        IF v_cold ->> 'kind' <> 'forecast_only' THEN
            SELECT count(*), string_agg(w.reading_date::text, ', ') FILTER (WHERE w.reading_date <> NEW.evaluation_date - 1) INTO v_count, v_bad
              FROM public.collections_decision_weather x JOIN public.weather_station_readings w ON w.id = x.reading_id WHERE x.decision_id = NEW.id;
            IF v_count = 0 THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('%s: its freeze rule asks for the high of the day before, and no reading is cited; what was not read stops the cut-off [R5a] (v5.4.2-37)', v_what),
                    ERRCODE = 'check_violation';
            ELSIF v_bad IS NOT NULL THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('%s: its freeze rule asks for the high of %s; it cites a reading of %s [R5c] (v5.4.2-37)', v_what, NEW.evaluation_date - 1, v_bad),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
        -- The low over more hours than the rule's is as low or lower, so it
        -- protects as much; the high over more hours may hide that the rule's
        -- own hours stay cold, so there the hours are the rule's exactly.
        SELECT count(*), string_agg(format('%s hours issued %s', w.hours, w.issued_at), ', ')
                 FILTER (WHERE (w.issued_at AT TIME ZONE 'UTC')::date NOT BETWEEN NEW.evaluation_date - 1 AND NEW.evaluation_date
                            OR w.hours < (v_cold ->> 'forecast_hours')::integer
                            -- its hours reach as far as the rule's do from the day's first moment
                            OR w.issued_at + make_interval(hours => w.hours) < (NEW.evaluation_date::timestamp AT TIME ZONE 'UTC') + make_interval(hours => (v_cold ->> 'forecast_hours')::integer)
                            OR (v_cold ->> 'forecast' = 'high' AND w.hours <> (v_cold ->> 'forecast_hours')::integer))
          INTO v_count, v_bad
          FROM public.collections_decision_weather x JOIN public.weather_forecasts w ON w.id = x.forecast_id WHERE x.decision_id = NEW.id;
        IF v_count = 0 THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: its freeze rule asks for a forecast, and none is cited; what was not read stops the cut-off [R5a] (v5.4.2-37)', v_what),
                ERRCODE = 'check_violation';
        ELSIF v_bad IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: its freeze rule asks for the %s over the %s hours after the cut-off, issued that day or the day before; it cites %s [R5c] (v5.4.2-37)', v_what, v_cold ->> 'forecast', v_cold ->> 'forecast_hours', v_bad),
                ERRCODE = 'check_violation';
        END IF;
        IF (SELECT count(DISTINCT coalesce(r.station_code, f.station_code)) FROM public.collections_decision_weather x
              LEFT JOIN public.weather_station_readings r ON r.id = x.reading_id LEFT JOIN public.weather_forecasts f ON f.id = x.forecast_id
             WHERE x.decision_id = NEW.id) > 1 THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: the reading and the forecast it cites are of two places; one station answers for a premises [R5g] (v5.4.2-37)', v_what),
                ERRCODE = 'check_violation';
        END IF;
    END LOOP;
    IF NEW.act = 'notice' THEN
        RETURN NULL;
    END IF;
    SELECT string_agg(DISTINCT format('%s for %s', x.step_id, x.service_type), ', ') INTO v_bad FROM public.collections_decision_notices x
     WHERE x.decision_id = NEW.id AND NOT (x.service_type || '/' || x.step_id) = ANY (v_known);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: its tariff has no step %s [R2a] (v5.4.2-37)', v_what, v_bad),
            ERRCODE = 'check_violation';
    END IF;
    v_missing := public.disconnect_languages_missing(NEW.id);
    IF cardinality(v_missing) > 0 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: no notice was sent for step %s, and no exemption covered the day one was [R2e] (v5.4.2-37)', v_what, array_to_string(v_missing, ', ')),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_disconnect_rules_cited() IS
    'v5.4.2-37 (R1, R2, R3, R5). At commit, on an eligible notice, cut-off order or cut-off (the trigger''s WHEN): for every service it would stop it cites one law row [R1a] and one tariff row [R1b], for one class, ground, system and state [R1c], the tariff no looser than the law [R1h]. An order or a cut-off also cites, for every step of each tariff, at least one sending [R2a], each of them the customer''s own and not a copy [R2c], sent by this system [R2n], of the step''s kind and channel [R2d], for this customer, premises, meter, service and ground [R2b], about a bill neither void nor, for nonpayment, paid [R2l], not one a cut-off has already rested on [R2m], none an agency''s payment was returned after [R2o] or a payment plan or hold that stops a notice stood after [R2p], none that came back [R2q], sent by the day decided [R2h], long enough before [R2g] and not too long [R2i], in wording that says what the step requires [R2f], naming a day the utility''s rule in force when it went out allowed [R3f]; the steps in order, one sending to a step, and the days of a step that waits for the next run before it [R2k]; and each language is sent, or excused that day [R2e]. A cut-off comes no earlier than the day its notice names [R3d], and, where its tariff has a freeze rule in season, cites the high of the day before and a forecast of that day or the day before that covers the rule''s hours from that day [R5a, R5c], of one station [R5g]. A blocked or unevaluable decision may cite what it found.';
REVOKE ALL ON FUNCTION public.enforce_disconnect_rules_cited() FROM PUBLIC, tally_app, tally_core;
CREATE CONSTRAINT TRIGGER z_enforce_disconnect_rules_cited AFTER INSERT ON public.collections_decisions
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.act IN ('notice', 'disconnect_order', 'disconnect_execute') AND NEW.outcome = 'eligible')
    EXECUTE FUNCTION public.enforce_disconnect_rules_cited();
ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER z_enforce_disconnect_rules_cited;


-- ----------------------------------------------------------------------------
-- 10. A medical hold's terms (R6), a pledge's day (R7)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_medical_hold_terms() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    e       public.customer_program_enrollments%ROWTYPE;
    v_today date := (pg_catalog.now() AT TIME ZONE 'UTC')::date;
BEGIN
    PERFORM public.lateness_tenant_check('medical_hold_terms', NEW.tenant_id);
    PERFORM public.assert_rule_read_committed('a medical hold''s terms');
    -- The enrollment first (-33's order): an activation in flight is waited for.
    SELECT * INTO e FROM public.customer_program_enrollments x WHERE x.id = NEW.enrollment_id FOR UPDATE;
    IF NOT FOUND OR e.tenant_id IS DISTINCT FROM NEW.tenant_id OR e.program_type <> 'medical_certificate' OR e.status <> 'pending_application' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a medical hold''s terms are written on a medical_certificate enrollment of this utility, while it is pending [R6b] (v5.4.2-37)', NEW.enrollment_id),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.request_received_on > v_today OR NEW.statement_received_on > v_today THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: the request (%s) and the physician''s statement (%s) have arrived by today [R6e] (v5.4.2-37)', NEW.enrollment_id, NEW.request_received_on, NEW.statement_received_on),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.shorter_agreed_on > v_today THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a shorter hold is agreed by today, not on %s [R6e] (v5.4.2-37)', NEW.enrollment_id, NEW.shorter_agreed_on),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.shorter_agreed_on < least(NEW.request_received_on, NEW.statement_received_on) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a shorter hold is agreed once the hold is asked for (%s), not on %s [R6e] (v5.4.2-37)', NEW.enrollment_id, least(NEW.request_received_on, NEW.statement_received_on), NEW.shorter_agreed_on),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_medical_hold_terms() IS
    'v5.4.2-37 (R6). BEFORE INSERT on medical_hold_terms, holding the enrollment: a pending medical_certificate enrollment of this utility [R6b]; no day it gives is to come [R6e]. The rules it names are judged at activation.';
CREATE TRIGGER b_enforce_medical_hold_terms BEFORE INSERT ON public.medical_hold_terms FOR EACH ROW EXECUTE FUNCTION public.enforce_medical_hold_terms();
ALTER TABLE public.medical_hold_terms ENABLE ALWAYS TRIGGER b_enforce_medical_hold_terms;

-- A pending hold with terms is not made something else (-33 F2 covers the plan's).
CREATE OR REPLACE FUNCTION public.enforce_medical_hold_type() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF EXISTS (SELECT 1 FROM public.medical_hold_terms t WHERE t.enrollment_id = OLD.id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: its type is fixed once a medical hold''s terms hang on it; to correct one, cancel it and enroll anew [R6b] (v5.4.2-37)', OLD.id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_medical_hold_type() IS
    'v5.4.2-37 (R6). BEFORE UPDATE on customer_program_enrollments, where its type changes: refused once a medical hold''s terms hang on it [R6b]. Terms are written holding the enrollment, so the two serialize (-33 pins the change to READ COMMITTED).';
CREATE TRIGGER b_enforce_medical_hold_type BEFORE UPDATE ON public.customer_program_enrollments
    FOR EACH ROW WHEN (NEW.program_type IS DISTINCT FROM OLD.program_type) EXECUTE FUNCTION public.enforce_medical_hold_type();
ALTER TABLE public.customer_program_enrollments ENABLE ALWAYS TRIGGER b_enforce_medical_hold_type;

CREATE OR REPLACE FUNCTION public.require_medical_hold_terms() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    e      public.customer_program_enrollments%ROWTYPE;
    t      public.medical_hold_terms%ROWTYPE;
    v_law  jsonb;
    v_tar  jsonb;
    v_days integer;
    v_in   date;
BEGIN
    IF NEW.to_status IS DISTINCT FROM 'active' THEN
        RETURN NEW;
    END IF;
    SELECT * INTO e FROM public.customer_program_enrollments x WHERE x.id = NEW.enrollment_id;
    IF e.program_type IS DISTINCT FROM 'medical_certificate' THEN
        RETURN NEW;
    END IF;
    SELECT * INTO t FROM public.medical_hold_terms x WHERE x.enrollment_id = NEW.enrollment_id;
    IF NOT FOUND THEN
        IF NEW.is_load THEN    -- brought over: the old system may not say
            RETURN NEW;
        END IF;
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a medical hold is granted with its terms: when the request and the physician''s statement arrived, for how long, and under which rule [R6a] (v5.4.2-37)', NEW.enrollment_id),
            ERRCODE = 'check_violation';
    END IF;
    -- 16 TAC 7.45(4)(H): from the receipt of the request and the statement.
    v_in := greatest(t.request_received_on, t.statement_received_on);
    PERFORM public.disconnect_rules_cite(format('medical hold %s', NEW.enrollment_id), 'R6d', 'R6d', t.disconnect_rule_id, t.disconnect_tariff_id,
                                         t.tenant_id, t.service_type, t.system_kind, t.state_code, t.customer_class, 'nonpayment', v_in);
    SELECT r.terms -> 'medical' INTO v_law FROM public.disconnect_rules r WHERE r.id = t.disconnect_rule_id;
    SELECT r.terms -> 'medical' INTO v_tar FROM public.disconnect_tariffs r WHERE r.id = t.disconnect_tariff_id;
    v_days := greatest((v_law #>> '{hold,days}')::integer, (v_tar #>> '{hold,days}')::integer);
    -- Fewer days only where law and tariff both let the two sides agree to it.
    IF t.hold_days < v_days
       AND (t.shorter_agreed_on IS NULL OR (v_law ->> 'kind' = 'rule' AND (v_law #> '{hold,shorter_by_agreement}') IS DISTINCT FROM 'true'::jsonb)
            OR (v_tar #> '{hold,shorter_by_agreement}') IS DISTINCT FROM 'true'::jsonb) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('medical hold %s: %s days, where the rule it was granted under gives %s; fewer only where the rule lets the customer agree to it, with the day they did [R6c] (v5.4.2-37)', NEW.enrollment_id, t.hold_days, v_days),
            ERRCODE = 'check_violation';
    END IF;
    IF t.shorter_agreed_on IS NOT NULL AND t.hold_days >= coalesce(v_days, 0) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('medical hold %s: %s days is no shorter than the rule''s %s, so there was nothing to agree on %s [R6c] (v5.4.2-37)', NEW.enrollment_id, t.hold_days, v_days, t.shorter_agreed_on),
            ERRCODE = 'check_violation';
    END IF;
    IF e.effective_start_date > v_in THEN
        RAISE EXCEPTION USING
            MESSAGE = format('medical hold %s: it starts %s; it protects from the day the request and the statement were both in, %s [R6g] (v5.4.2-37)', NEW.enrollment_id, e.effective_start_date, v_in),
            ERRCODE = 'check_violation';
    END IF;
    IF coalesce(v_tar #>> '{hold,from}', 'receipt') = 'receipt' AND e.effective_end_date < v_in + t.hold_days THEN
        RAISE EXCEPTION USING
            MESSAGE = format('medical hold %s: it ends %s, before its %s days from %s have run (%s) [R6f] (v5.4.2-37)', NEW.enrollment_id, e.effective_end_date, t.hold_days, v_in, v_in + t.hold_days),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.require_medical_hold_terms() IS
    'v5.4.2-37 (R6). BEFORE INSERT on customer_program_enrollment_events, after -33''s guard (which holds the enrollment FOR UPDATE): a medical hold is activated with its terms, unless brought over [R6a]; the nonpayment cut-off rows it names are this customer''s and were in force the day the later of the request and the statement arrived [R6d]; it is no shorter than they give, unless both let the customer agree to fewer days and the day of the agreement is given [R6c]; it starts by that day [R6g]; and, counted from it, does not end before its days have run [R6f] (L6).';
CREATE TRIGGER e_require_medical_hold_terms BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION public.require_medical_hold_terms();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER e_require_medical_hold_terms;

CREATE OR REPLACE FUNCTION public.enforce_agency_pledge_received() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF NEW.received_on IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'a pledge carries the day the utility received it (received_on): it decides which billing period is protected [R7a] (v5.4.2-37; Ryan 2026-11-25)',
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.received_on < NEW.pledged_on OR NEW.received_on > (NEW.created_at AT TIME ZONE 'UTC')::date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('a pledge is received no earlier than it was made (%s) and no later than the day it is keyed (%s), not %s [R7b] (v5.4.2-37)', NEW.pledged_on, (NEW.created_at AT TIME ZONE 'UTC')::date, NEW.received_on),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_agency_pledge_received() IS
    'v5.4.2-37 (R7; Ryan 2026-11-25). BEFORE INSERT on agency_pledges, after its recorded time is stamped: received_on is given [R7a], not before pledged_on and not after the day keyed [R7b]. The table is add-only, so it is written once.';
CREATE TRIGGER enforce_agency_pledge_received BEFORE INSERT ON public.agency_pledges FOR EACH ROW EXECUTE FUNCTION public.enforce_agency_pledge_received();
ALTER TABLE public.agency_pledges ENABLE ALWAYS TRIGGER enforce_agency_pledge_received;

-- A pledge smaller than what is owed, accepted by the utility (Kyle 2026-12-02).
CREATE TABLE public.agency_pledge_acceptances (
    agency_pledge_id uuid NOT NULL,
    tenant_id        uuid NOT NULL,
    accepted_on      date NOT NULL,
    reason           text NOT NULL,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    created_by       uuid NOT NULL,
    CONSTRAINT agency_pledge_acceptances_pkey PRIMARY KEY (agency_pledge_id),
    CONSTRAINT agency_pledge_acceptances_pledge_fkey FOREIGN KEY (agency_pledge_id, tenant_id) REFERENCES public.agency_pledges (id, tenant_id),
    CONSTRAINT agency_pledge_acceptances_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT agency_pledge_acceptances_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users (id),
    CONSTRAINT agency_pledge_acceptances_reason_check CHECK (reason ~ '[[:alnum:]]')
);
CREATE INDEX agency_pledge_acceptances_tenant_idx ON public.agency_pledge_acceptances (tenant_id);
CREATE INDEX agency_pledge_acceptances_created_by_idx ON public.agency_pledge_acceptances (created_by);
COMMENT ON TABLE public.agency_pledge_acceptances IS
    'v5.4.2-37 (R7; Kyle 2026-12-02). A pledge smaller than what is owed, which the utility accepted as enough: the day, why, and who (the session''s user). One per pledge, written once. It lets the pledge protect the amount pledged, to the end the rule''s protects names; what the pledge does not cover is protected to the end of the billing period only. A pledge made by phone protects nothing until its writing arrives, accepted or not. Whether a pledge is short, and what a short one does without this, are the core''s to judge by the rule''s short_pledge.';
CREATE OR REPLACE FUNCTION public.enforce_agency_pledge_acceptance() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    l public.agency_pledges%ROWTYPE;
BEGIN
    PERFORM public.lateness_tenant_check('agency_pledge_acceptances', NEW.tenant_id);
    PERFORM public.suspense_require_read_committed('a pledge acceptance');
    PERFORM pg_catalog.pg_advisory_xact_lock(public.cash_source_lock_key('agency_pledge', NEW.agency_pledge_id));
    SELECT * INTO l FROM public.agency_pledges x WHERE x.id = NEW.agency_pledge_id AND x.tenant_id = NEW.tenant_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('pledge %s is not visible in this tenant (v5.4.2-37)', NEW.agency_pledge_id),
            ERRCODE = 'foreign_key_violation', CONSTRAINT = 'agency_pledge_acceptances_pledge_fkey';
    END IF;
    IF EXISTS (SELECT 1 FROM public.agency_pledge_events e WHERE e.agency_pledge_id = l.id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('pledge %s has been withdrawn, has lapsed or was recorded in error: there is nothing to accept [R7c] (v5.4.2-37)', l.id),
            ERRCODE = 'check_violation';
    END IF;
    IF NOT coalesce(NEW.accepted_on BETWEEN coalesce(l.received_on, l.pledged_on) AND (NEW.created_at AT TIME ZONE 'UTC')::date, false) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('a pledge is accepted no earlier than it is received (%s) and no later than the day that is keyed (%s), not %s [R7d] (v5.4.2-37)', coalesce(l.received_on, l.pledged_on), (NEW.created_at AT TIME ZONE 'UTC')::date, NEW.accepted_on),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_agency_pledge_acceptance() IS
    'v5.4.2-37 (R7). BEFORE INSERT on agency_pledge_acceptances, holding the pledge as its events do: this utility''s, not ended [R7c]; accepted between the day it was received and the day this is keyed [R7d].';
CREATE TRIGGER b_enforce_agency_pledge_acceptance BEFORE INSERT ON public.agency_pledge_acceptances FOR EACH ROW EXECUTE FUNCTION public.enforce_agency_pledge_acceptance();
ALTER TABLE public.agency_pledge_acceptances ENABLE ALWAYS TRIGGER b_enforce_agency_pledge_acceptance;

REVOKE ALL ON FUNCTION public.enforce_agency_pledge_acceptance(), public.enforce_notice_contents(), public.enforce_disconnect_notice_fact(), public.require_disconnect_notice_fact(), public.enforce_collections_decision_notice(),
    public.enforce_notice_language_exemption(), public.enforce_notice_exemption_unrelied(), public.enforce_weather_entry(), public.enforce_collections_decision_weather(),
    public.enforce_medical_hold_terms(), public.enforce_medical_hold_type(), public.require_medical_hold_terms(), public.enforce_agency_pledge_received() FROM PUBLIC, tally_app, tally_core;


-- ----------------------------------------------------------------------------
-- 11. Row security, history, grants of the records
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['disconnect_notice_facts', 'collections_decision_notices', 'collections_decision_weather', 'medical_hold_terms', 'agency_pledge_acceptances', 'notice_language_exemptions'] LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
        EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY', t);
        EXECUTE format('CREATE POLICY tenant_isolation ON public.%I USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())))', t);
        EXECUTE format('CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION public.stamp_log_created_at()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER a_stamp_created_at', t);
        EXECUTE format('CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER no_truncate', t);
        EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, tally_app, tally_core', t);
        EXECUTE format('GRANT SELECT, INSERT ON public.%I TO tally_app', t);
        EXECUTE format('GRANT SELECT ON public.%I TO tally_core', t);
        IF t IN ('notice_language_exemptions', 'agency_pledge_acceptances') THEN
            EXECUTE format('CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION public.stamp_lateness_recorder()', t);
            EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER a_stamp_recorder', t);
        END IF;
        IF t = 'notice_language_exemptions' THEN    -- its one change is its end
            EXECUTE format('CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.enforce_no_hard_delete()', t);
            EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER no_hard_delete', t);
            EXECUTE format('GRANT UPDATE (effective_to) ON public.%I TO tally_app', t);
        ELSE
            EXECUTE format('CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only()', t);
            EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER append_only', t);
        END IF;
    END LOOP;
    -- The platform's: the feed writes them as the owner.
    FOREACH t IN ARRAY ARRAY['weather_station_readings', 'weather_forecasts', 'heat_advisories'] LOOP
        EXECUTE format('CREATE TRIGGER b_enforce_weather_entry BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION public.enforce_weather_entry()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER b_enforce_weather_entry', t);
        EXECUTE format('CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER append_only', t);
        EXECUTE format('CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER no_truncate', t);
        EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, tally_app, tally_core', t);
        EXECUTE format('GRANT SELECT ON public.%I TO tally_app, tally_core', t);
    END LOOP;
END $$;


-- ----------------------------------------------------------------------------
-- 12. Invariants: -37's own; -26's, -33's, -34's and -35's carried
--    forward with their lists refilled (-37 adds triggers, columns and a rule
--    family to tables and functions they pin). Filled by
--    tests/v5.4.2-37/fill-manifest.py; only the lists differ from tu.sql.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assert_disconnect_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE CONSTRAINT TRIGGER z_enforce_disconnect_rules_cited AFTER INSERT ON public.collections_decisions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.act = ANY (ARRAY[''notice''::text, ''disconnect_order''::text, ''disconnect_execute''::text])) AND (new.outcome = ''eligible''::text))) EXECUTE FUNCTION enforce_disconnect_rules_cited() | A',
        'CREATE CONSTRAINT TRIGGER zz_require_disconnect_notice_fact AFTER INSERT ON public.communications DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.kind = ''disconnection_notice''::text) AND (new.copies_communication_id IS NULL) AND (NOT new.is_load))) EXECUTE FUNCTION require_disconnect_notice_fact() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.agency_pledge_acceptances FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decision_notices FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decision_weather FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.disconnect_grounds FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.disconnect_notice_facts FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.heat_advisories FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.medical_hold_terms FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.notice_contents FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.weather_forecasts FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.weather_station_readings FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.agency_pledge_acceptances FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decision_notices FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decision_weather FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.disconnect_notice_facts FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.medical_hold_terms FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.notice_language_exemptions FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.agency_pledge_acceptances FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.notice_language_exemptions FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER b_enforce_agency_pledge_acceptance BEFORE INSERT ON public.agency_pledge_acceptances FOR EACH ROW EXECUTE FUNCTION enforce_agency_pledge_acceptance() | A',
        'CREATE TRIGGER b_enforce_collections_decision_notice BEFORE INSERT ON public.collections_decision_notices FOR EACH ROW EXECUTE FUNCTION enforce_collections_decision_notice() | A',
        'CREATE TRIGGER b_enforce_collections_decision_weather BEFORE INSERT ON public.collections_decision_weather FOR EACH ROW EXECUTE FUNCTION enforce_collections_decision_weather() | A',
        'CREATE TRIGGER b_enforce_disconnect_notice_fact BEFORE INSERT ON public.disconnect_notice_facts FOR EACH ROW EXECUTE FUNCTION enforce_disconnect_notice_fact() | A',
        'CREATE TRIGGER b_enforce_medical_hold_terms BEFORE INSERT ON public.medical_hold_terms FOR EACH ROW EXECUTE FUNCTION enforce_medical_hold_terms() | A',
        'CREATE TRIGGER b_enforce_medical_hold_type BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW WHEN ((new.program_type IS DISTINCT FROM old.program_type)) EXECUTE FUNCTION enforce_medical_hold_type() | A',
        'CREATE TRIGGER b_enforce_notice_contents BEFORE INSERT OR UPDATE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION enforce_notice_contents() | A',
        'CREATE TRIGGER b_enforce_notice_language_exemption BEFORE INSERT OR UPDATE ON public.notice_language_exemptions FOR EACH ROW EXECUTE FUNCTION enforce_notice_language_exemption() | A',
        'CREATE TRIGGER b_enforce_weather_entry BEFORE INSERT ON public.heat_advisories FOR EACH ROW EXECUTE FUNCTION enforce_weather_entry() | A',
        'CREATE TRIGGER b_enforce_weather_entry BEFORE INSERT ON public.weather_forecasts FOR EACH ROW EXECUTE FUNCTION enforce_weather_entry() | A',
        'CREATE TRIGGER b_enforce_weather_entry BEFORE INSERT ON public.weather_station_readings FOR EACH ROW EXECUTE FUNCTION enforce_weather_entry() | A',
        'CREATE TRIGGER c_enforce_notice_exemption_unrelied AFTER UPDATE ON public.notice_language_exemptions FOR EACH ROW EXECUTE FUNCTION enforce_notice_exemption_unrelied() | A',
        'CREATE TRIGGER c_enforce_visit_notice_unused BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW WHEN ((new.outcome = ''executed''::text)) EXECUTE FUNCTION enforce_visit_notice_unused() | A',
        'CREATE TRIGGER enforce_agency_pledge_received BEFORE INSERT ON public.agency_pledges FOR EACH ROW EXECUTE FUNCTION enforce_agency_pledge_received() | A',
        'CREATE TRIGGER e_require_medical_hold_terms BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_medical_hold_terms() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_language_exemptions FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.agency_pledge_acceptances FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decision_notices FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decision_weather FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.disconnect_grounds FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.disconnect_notice_facts FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.heat_advisories FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.medical_hold_terms FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_contents FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_language_exemptions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.weather_forecasts FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.weather_station_readings FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'agency_pledge_acceptances agency_pledge_acceptances_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'agency_pledge_acceptances agency_pledge_acceptances_pkey PRIMARY KEY (agency_pledge_id)',
        'agency_pledge_acceptances agency_pledge_acceptances_pledge_fkey FOREIGN KEY (agency_pledge_id, tenant_id) REFERENCES agency_pledges(id, tenant_id)',
        'agency_pledge_acceptances agency_pledge_acceptances_reason_check CHECK ((reason ~ ''[[:alnum:]]''::text))',
        'agency_pledge_acceptances agency_pledge_acceptances_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'collections_decision_notices collections_decision_notices_communication_fkey FOREIGN KEY (communication_id, tenant_id) REFERENCES communications(id, tenant_id)',
        'collections_decision_notices collections_decision_notices_decision_fkey FOREIGN KEY (decision_id, tenant_id) REFERENCES collections_decisions(id, tenant_id)',
        'collections_decision_notices collections_decision_notices_once_key UNIQUE (decision_id, service_type, step_id, communication_id)',
        'collections_decision_notices collections_decision_notices_pkey PRIMARY KEY (id)',
        'collections_decision_notices collections_decision_notices_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'collections_decision_weather collections_decision_weather_advisory_fkey FOREIGN KEY (heat_advisory_id) REFERENCES heat_advisories(id)',
        'collections_decision_weather collections_decision_weather_decision_fkey FOREIGN KEY (decision_id, tenant_id) REFERENCES collections_decisions(id, tenant_id)',
        'collections_decision_weather collections_decision_weather_forecast_fkey FOREIGN KEY (forecast_id) REFERENCES weather_forecasts(id)',
        'collections_decision_weather collections_decision_weather_one_record_check CHECK ((num_nonnulls(reading_id, forecast_id, heat_advisory_id) = 1))',
        'collections_decision_weather collections_decision_weather_pkey PRIMARY KEY (id)',
        'collections_decision_weather collections_decision_weather_reading_fkey FOREIGN KEY (reading_id) REFERENCES weather_station_readings(id)',
        'collections_decision_weather collections_decision_weather_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'disconnect_grounds disconnect_grounds_code_check CHECK ((ground_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'disconnect_grounds disconnect_grounds_pkey PRIMARY KEY (ground_code)',
        'disconnect_grounds disconnect_grounds_source_note_check CHECK ((source_note ~ ''[[:alnum:]]''::text))',
        'disconnect_notice_facts disconnect_notice_facts_communication_fkey FOREIGN KEY (communication_id, tenant_id) REFERENCES communications(id, tenant_id)',
        'disconnect_notice_facts disconnect_notice_facts_date_check CHECK (isfinite(cutoff_date))',
        'disconnect_notice_facts disconnect_notice_facts_pkey PRIMARY KEY (communication_id)',
        'disconnect_notice_facts disconnect_notice_facts_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'disconnect_rules disconnect_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class) REFERENCES collections_customer_classes(state_code, service_type, class_code)',
        'disconnect_rules disconnect_rules_ground_fkey FOREIGN KEY (ground) REFERENCES disconnect_grounds(ground_code)',
        'disconnect_tariffs disconnect_tariffs_ground_fkey FOREIGN KEY (ground) REFERENCES disconnect_grounds(ground_code)',
        'disconnect_tariffs disconnect_tariffs_id_tenant_key UNIQUE (id, tenant_id)',
        'heat_advisories heat_advisories_county_fkey FOREIGN KEY (county_place_id) REFERENCES places(id)',
        'heat_advisories heat_advisories_days_check CHECK ((isfinite(starts_on) AND isfinite(ends_on) AND (ends_on >= starts_on)))',
        'heat_advisories heat_advisories_pkey PRIMARY KEY (id)',
        'heat_advisories heat_advisories_source_check CHECK ((source_ref ~ ''[[:alnum:]]''::text))',
        'heat_advisories heat_advisories_supersedes_fkey FOREIGN KEY (supersedes_id) REFERENCES heat_advisories(id)',
        'medical_hold_terms medical_hold_terms_dates_check CHECK ((isfinite(request_received_on) AND isfinite(statement_received_on) AND isfinite(shorter_agreed_on)))',
        'medical_hold_terms medical_hold_terms_days_check CHECK (((hold_days >= 1) AND (hold_days <= 366)))',
        'medical_hold_terms medical_hold_terms_enrollment_fkey FOREIGN KEY (enrollment_id) REFERENCES customer_program_enrollments(id)',
        'medical_hold_terms medical_hold_terms_pkey PRIMARY KEY (enrollment_id)',
        'medical_hold_terms medical_hold_terms_rule_fkey FOREIGN KEY (disconnect_rule_id) REFERENCES disconnect_rules(id)',
        'medical_hold_terms medical_hold_terms_tariff_fkey FOREIGN KEY (disconnect_tariff_id, tenant_id) REFERENCES disconnect_tariffs(id, tenant_id)',
        'medical_hold_terms medical_hold_terms_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'notice_contents notice_contents_code_check CHECK ((content_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'notice_contents notice_contents_pkey PRIMARY KEY (content_code)',
        'notice_language_exemptions notice_language_exemptions_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'notice_language_exemptions notice_language_exemptions_ended_by_fkey FOREIGN KEY (ended_by) REFERENCES users(id)',
        'notice_language_exemptions notice_language_exemptions_language_check CHECK ((language = ANY (ARRAY[''es''::text, ''vi''::text, ''zh''::text, ''ko''::text])))',
        'notice_language_exemptions notice_language_exemptions_no_overlap EXCLUDE USING gist (tenant_id WITH =, language WITH =, daterange(effective_from, effective_to, ''[)''::text) WITH &&)',
        'notice_language_exemptions notice_language_exemptions_pkey PRIMARY KEY (id)',
        'notice_language_exemptions notice_language_exemptions_range_check CHECK ((isfinite(effective_from) AND ((effective_to IS NULL) OR (isfinite(effective_to) AND (effective_to > effective_from)))))',
        'notice_language_exemptions notice_language_exemptions_reference_check CHECK ((regulator_reference ~ ''[[:alnum:]]''::text))',
        'notice_language_exemptions notice_language_exemptions_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'weather_forecasts weather_forecasts_degrees_check CHECK ((((low_f >= (''-100''::integer)::numeric) AND (low_f <= (150)::numeric)) AND ((high_f >= low_f) AND (high_f <= (150)::numeric))))',
        'weather_forecasts weather_forecasts_hours_check CHECK (((hours >= 1) AND (hours <= 240)))',
        'weather_forecasts weather_forecasts_pkey PRIMARY KEY (id)',
        'weather_forecasts weather_forecasts_source_check CHECK ((source_ref ~ ''[[:alnum:]]''::text))',
        'weather_forecasts weather_forecasts_station_check CHECK ((station_code ~ ''^[A-Z0-9]{3,12}$''::text))',
        'weather_forecasts weather_forecasts_supersedes_fkey FOREIGN KEY (supersedes_id) REFERENCES weather_forecasts(id)',
        'weather_station_readings weather_station_readings_degrees_check CHECK ((((low_f >= (''-100''::integer)::numeric) AND (low_f <= (150)::numeric)) AND ((high_f >= low_f) AND (high_f <= (150)::numeric))))',
        'weather_station_readings weather_station_readings_pkey PRIMARY KEY (id)',
        'weather_station_readings weather_station_readings_source_check CHECK ((source_ref ~ ''[[:alnum:]]''::text))',
        'weather_station_readings weather_station_readings_station_check CHECK ((station_code ~ ''^[A-Z0-9]{3,12}$''::text))',
        'weather_station_readings weather_station_readings_supersedes_fkey FOREIGN KEY (supersedes_id) REFERENCES weather_station_readings(id)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'agency_pledge_acceptances | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'collections_decision_notices | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'collections_decision_weather | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'disconnect_grounds | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'disconnect_notice_facts | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'disconnect_rules | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'disconnect_tariffs | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'heat_advisories | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'medical_hold_terms | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'notice_contents | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'notice_language_exemptions | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'weather_forecasts | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'weather_station_readings | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'assert_rule_read_committed(text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | bbe697c1556aa47d7af712bb3f7a1d0c',
        'disconnect_in_season(jsonb,integer) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 18e7d1ffb0b36ed071834c65eac96743',
        'disconnect_languages_missing(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 055fdc8f731570248a701d6da6c4e82b',
        'disconnect_notice_days(timestamp with time zone,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | ca21365158bb2deb91a4ed4138fdce69',
        'disconnect_notice_used(uuid,uuid,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 2ece5d4c0c438f19257c039957b8d1d1',
        'disconnect_rule_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 8c34c476ce68f47a99182c8c4fc7c619',
        'disconnect_rule_insert_check(jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 5d9740fe6314e6eca509c2caa031da39',
        'disconnect_rules_cite(text,text,text,uuid,uuid,uuid,text,text,text,text,text,date) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 27f6d8a578baf080fde38dbb2ecdaf10',
        'disconnect_services(collections_decisions) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 3927b3fecb6ba1f414fd5436dbc73c9a',
        'disconnect_tariff_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 2a1cddd3a8cbf89d1751ab58a23557f0',
        'disconnect_tariff_compare(jsonb,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | e2390de96ed18bc4a5ed7ba12365ceea',
        'disconnect_tariff_insert_check(jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 1e34ed506f0bec7a0aff658397fb72db',
        'disconnect_terms_check(text,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | e56a359f67befdeddbdcf089d66268d9',
        'enforce_agency_pledge_acceptance() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 16b23a7e8337cc03621cd9685b67e6c9',
        'enforce_agency_pledge_received() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | a5faff180174c9d75fb839a1e44b9c38',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_collections_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | efbcf1af725d232c5880344d5e529360',
        'enforce_collections_decision_notice() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 08b34c234a27a8112576efecbf2d83df',
        'enforce_collections_decision_rule() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 635e20ce43284ce10c54e065298903c6',
        'enforce_collections_decision_weather() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 94f23f278c32d3ba532a439acf9194f6',
        'enforce_communication() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 3736f2909db2cbea4e95be49cb569b5a',
        'enforce_disconnect_notice_fact() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | db3b928517429c9b29a25c7116af2c64',
        'enforce_disconnect_rules_cited() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 908f31a08bc9b09ea67d62bd3d89c808',
        'enforce_medical_hold_terms() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | afb567fe2c03f6c3fa76d74a32801709',
        'enforce_medical_hold_type() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 2ba3fca419be845885a2fd5e6c6a1d8e',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_notice_contents() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 131b546c8fab98923fb9c2c8943a8f6e',
        'enforce_notice_exemption_unrelied() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 29e8062cbeb0e8c2803416d20c1fa3f5',
        'enforce_notice_language_exemption() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 8bf8a3d1ca07947acff26783a2b26682',
        'enforce_visit_notice_unused() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 5098cdaae47365bc88d13dafb83b1394',
        'enforce_weather_entry() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 014a24332356eb4e81949ab17f784981',
        'is_invoice_issued(text) | false | i | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ae7902d156c2325132cef9149cae622f',
        'lateness_tenant_check(text,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | a6930e96ce5020a20b048358ec2a1502',
        'require_disconnect_notice_fact() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 0a4a7452b02d0e1aac40a2d18a26478d',
        'require_medical_hold_terms() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | ce04a3ee527937953f2de6d5fd80745c',
        'rule_law_row_as_of(regclass,uuid,text,text,text,jsonb,date) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ad13b28249e9193bcada04283b362943',
        'rule_row_cite(regclass,uuid,date) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 2275e986ae8318c8c0ada095dd6c23db',
        'stamp_lateness_recorder() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 30a9f6a87fd828ec91683e7c3d01b529',
        'stamp_log_created_at() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 557d1880e43c1e30af14dbb05b16ece3',
        'weather_lock_key(text,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | bd12021a74560dfa849685167df1cc39'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'agency_pledge_acceptances | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'collections_decision_notices | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'collections_decision_weather | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'disconnect_notice_facts | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'medical_hold_terms | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'notice_language_exemptions | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_columns CONSTANT text[] := ARRAY[
        -- @@COLUMNS@@
        'agency_pledge_acceptances.accepted_on | date | true | -',
        'agency_pledge_acceptances.agency_pledge_id | uuid | true | -',
        'agency_pledge_acceptances.created_at | timestamp with time zone | true | -',
        'agency_pledge_acceptances.created_by | uuid | true | -',
        'agency_pledge_acceptances.reason | text | true | -',
        'agency_pledge_acceptances.tenant_id | uuid | true | -',
        'agency_pledges.received_on | date | false | -',
        'collections_decision_notices.communication_id | uuid | true | -',
        'collections_decision_notices.created_at | timestamp with time zone | true | -',
        'collections_decision_notices.decision_id | uuid | true | -',
        'collections_decision_notices.id | uuid | true | -',
        'collections_decision_notices.service_type | text | true | -',
        'collections_decision_notices.step_id | text | true | -',
        'collections_decision_notices.tenant_id | uuid | true | -',
        'collections_decision_weather.created_at | timestamp with time zone | true | -',
        'collections_decision_weather.decision_id | uuid | true | -',
        'collections_decision_weather.forecast_id | uuid | false | -',
        'collections_decision_weather.heat_advisory_id | uuid | false | -',
        'collections_decision_weather.id | uuid | true | -',
        'collections_decision_weather.reading_id | uuid | false | -',
        'collections_decision_weather.tenant_id | uuid | true | -',
        'disconnect_grounds.description | text | true | -',
        'disconnect_grounds.ground_code | text | true | -',
        'disconnect_grounds.source_note | text | true | -',
        'disconnect_notice_facts.communication_id | uuid | true | -',
        'disconnect_notice_facts.created_at | timestamp with time zone | true | -',
        'disconnect_notice_facts.cutoff_date | date | true | -',
        'disconnect_notice_facts.tenant_id | uuid | true | -',
        'disconnect_rules.closed_at | timestamp with time zone | false | -',
        'disconnect_rules.closed_by | text | false | -',
        'disconnect_rules.commission_jurisdiction | boolean | false | -',
        'disconnect_rules.created_at | timestamp with time zone | true | -',
        'disconnect_rules.customer_class | text | true | -',
        'disconnect_rules.effective_from | date | true | -',
        'disconnect_rules.effective_to | date | false | -',
        'disconnect_rules.ground | text | true | -',
        'disconnect_rules.id | uuid | true | -',
        'disconnect_rules.jurisdiction_span | int4range | true | -',
        'disconnect_rules.owner_span | int4multirange | true | -',
        'disconnect_rules.owner_types | text[] | false | -',
        'disconnect_rules.recorded_txid | bigint | false | -',
        'disconnect_rules.service_type | text | true | -',
        'disconnect_rules.source_note | text | true | -',
        'disconnect_rules.state_code | text | true | -',
        'disconnect_rules.system_kinds | text[] | false | -',
        'disconnect_rules.system_span | int4multirange | true | -',
        'disconnect_rules.terms | jsonb | true | -',
        'disconnect_rules.terms_kind | text | true | -',
        'disconnect_rules.terms_source | text | true | -',
        'disconnect_rules.terms_version | integer | true | -',
        'disconnect_tariffs.closed_at | timestamp with time zone | false | -',
        'disconnect_tariffs.closed_by | uuid | false | -',
        'disconnect_tariffs.created_at | timestamp with time zone | true | -',
        'disconnect_tariffs.created_by | uuid | false | -',
        'disconnect_tariffs.customer_class | text | true | -',
        'disconnect_tariffs.effective_from | date | true | -',
        'disconnect_tariffs.effective_to | date | false | -',
        'disconnect_tariffs.ground | text | true | -',
        'disconnect_tariffs.id | uuid | true | -',
        'disconnect_tariffs.recorded_txid | bigint | false | -',
        'disconnect_tariffs.service_type | text | true | -',
        'disconnect_tariffs.state_code | text | true | -',
        'disconnect_tariffs.system_kind | text | true | -',
        'disconnect_tariffs.tariff_reference | text | true | -',
        'disconnect_tariffs.tenant_id | uuid | true | -',
        'disconnect_tariffs.terms | jsonb | true | -',
        'disconnect_tariffs.terms_kind | text | true | -',
        'disconnect_tariffs.terms_source | text | true | -',
        'disconnect_tariffs.terms_version | integer | true | -',
        'heat_advisories.county_place_id | uuid | true | -',
        'heat_advisories.ends_on | date | true | -',
        'heat_advisories.id | uuid | true | -',
        'heat_advisories.recorded_at | timestamp with time zone | true | -',
        'heat_advisories.source_ref | text | true | -',
        'heat_advisories.starts_on | date | true | -',
        'heat_advisories.supersedes_id | uuid | false | -',
        'medical_hold_terms.created_at | timestamp with time zone | true | -',
        'medical_hold_terms.customer_class | text | true | -',
        'medical_hold_terms.disconnect_rule_id | uuid | true | -',
        'medical_hold_terms.disconnect_tariff_id | uuid | true | -',
        'medical_hold_terms.enrollment_id | uuid | true | -',
        'medical_hold_terms.hold_days | integer | true | -',
        'medical_hold_terms.request_received_on | date | true | -',
        'medical_hold_terms.service_type | text | true | -',
        'medical_hold_terms.shorter_agreed_on | date | false | -',
        'medical_hold_terms.state_code | text | true | -',
        'medical_hold_terms.statement_received_on | date | true | -',
        'medical_hold_terms.system_kind | text | true | -',
        'medical_hold_terms.tenant_id | uuid | true | -',
        'notice_contents.content_code | text | true | -',
        'notice_contents.description | text | true | -',
        'notice_language_exemptions.created_at | timestamp with time zone | true | -',
        'notice_language_exemptions.created_by | uuid | false | -',
        'notice_language_exemptions.effective_from | date | true | -',
        'notice_language_exemptions.effective_to | date | false | {tally_app=w/tally}',
        'notice_language_exemptions.ended_at | timestamp with time zone | false | -',
        'notice_language_exemptions.ended_by | uuid | false | -',
        'notice_language_exemptions.id | uuid | true | -',
        'notice_language_exemptions.language | text | true | -',
        'notice_language_exemptions.regulator_reference | text | true | -',
        'notice_language_exemptions.tenant_id | uuid | true | -',
        'notice_template_versions.contents | text[] | true | -',
        'weather_forecasts.high_f | numeric(4,1) | true | -',
        'weather_forecasts.hours | integer | true | -',
        'weather_forecasts.id | uuid | true | -',
        'weather_forecasts.issued_at | timestamp with time zone | true | -',
        'weather_forecasts.low_f | numeric(4,1) | true | -',
        'weather_forecasts.recorded_at | timestamp with time zone | true | -',
        'weather_forecasts.source_ref | text | true | -',
        'weather_forecasts.station_code | text | true | -',
        'weather_forecasts.supersedes_id | uuid | false | -',
        'weather_station_readings.high_f | numeric(4,1) | true | -',
        'weather_station_readings.id | uuid | true | -',
        'weather_station_readings.low_f | numeric(4,1) | true | -',
        'weather_station_readings.reading_date | date | true | -',
        'weather_station_readings.recorded_at | timestamp with time zone | true | -',
        'weather_station_readings.source_ref | text | true | -',
        'weather_station_readings.station_code | text | true | -',
        'weather_station_readings.supersedes_id | uuid | false | -'
    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['disconnect_grounds', 'notice_contents', 'disconnect_notice_facts', 'collections_decision_notices', 'weather_station_readings', 'weather_forecasts', 'heat_advisories', 'collections_decision_weather', 'medical_hold_terms', 'notice_language_exemptions'];
    c_newtabs CONSTANT text[] := c_tabset;
    c_oldcols CONSTANT text[] := ARRAY['notice_template_versions.contents', 'agency_pledges.received_on'];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX agency_pledge_acceptances_created_by_idx ON public.agency_pledge_acceptances USING btree (created_by)',
        'CREATE INDEX agency_pledge_acceptances_tenant_idx ON public.agency_pledge_acceptances USING btree (tenant_id)',
        'CREATE INDEX collections_decision_notices_communication_idx ON public.collections_decision_notices USING btree (communication_id)',
        'CREATE INDEX collections_decision_notices_tenant_idx ON public.collections_decision_notices USING btree (tenant_id)',
        'CREATE INDEX collections_decision_weather_decision_idx ON public.collections_decision_weather USING btree (decision_id)',
        'CREATE INDEX collections_decision_weather_tenant_idx ON public.collections_decision_weather USING btree (tenant_id)',
        'CREATE INDEX medical_hold_terms_rule_idx ON public.medical_hold_terms USING btree (disconnect_rule_id)',
        'CREATE INDEX medical_hold_terms_tariff_idx ON public.medical_hold_terms USING btree (disconnect_tariff_id)',
        'CREATE INDEX medical_hold_terms_tenant_idx ON public.medical_hold_terms USING btree (tenant_id)',
        'CREATE INDEX notice_language_exemptions_no_overlap ON public.notice_language_exemptions USING gist (tenant_id, language, daterange(effective_from, effective_to, ''[)''::text))',
        'CREATE UNIQUE INDEX agency_pledge_acceptances_pkey ON public.agency_pledge_acceptances USING btree (agency_pledge_id)',
        'CREATE UNIQUE INDEX collections_decision_notices_once_key ON public.collections_decision_notices USING btree (decision_id, service_type, step_id, communication_id)',
        'CREATE UNIQUE INDEX collections_decision_notices_pkey ON public.collections_decision_notices USING btree (id)',
        'CREATE UNIQUE INDEX collections_decision_weather_pkey ON public.collections_decision_weather USING btree (id)',
        'CREATE UNIQUE INDEX disconnect_grounds_pkey ON public.disconnect_grounds USING btree (ground_code)',
        'CREATE UNIQUE INDEX disconnect_notice_facts_pkey ON public.disconnect_notice_facts USING btree (communication_id)',
        'CREATE UNIQUE INDEX heat_advisories_first_once ON public.heat_advisories USING btree (county_place_id, starts_on) WHERE (supersedes_id IS NULL)',
        'CREATE UNIQUE INDEX heat_advisories_pkey ON public.heat_advisories USING btree (id)',
        'CREATE UNIQUE INDEX heat_advisories_superseded_once ON public.heat_advisories USING btree (supersedes_id) WHERE (supersedes_id IS NOT NULL)',
        'CREATE UNIQUE INDEX medical_hold_terms_pkey ON public.medical_hold_terms USING btree (enrollment_id)',
        'CREATE UNIQUE INDEX notice_contents_pkey ON public.notice_contents USING btree (content_code)',
        'CREATE UNIQUE INDEX notice_language_exemptions_pkey ON public.notice_language_exemptions USING btree (id)',
        'CREATE UNIQUE INDEX weather_forecasts_first_once ON public.weather_forecasts USING btree (station_code, issued_at, hours) WHERE (supersedes_id IS NULL)',
        'CREATE UNIQUE INDEX weather_forecasts_pkey ON public.weather_forecasts USING btree (id)',
        'CREATE UNIQUE INDEX weather_forecasts_superseded_once ON public.weather_forecasts USING btree (supersedes_id) WHERE (supersedes_id IS NOT NULL)',
        'CREATE UNIQUE INDEX weather_station_readings_first_once ON public.weather_station_readings USING btree (station_code, reading_date) WHERE (supersedes_id IS NULL)',
        'CREATE UNIQUE INDEX weather_station_readings_pkey ON public.weather_station_readings USING btree (id)',
        'CREATE UNIQUE INDEX weather_station_readings_superseded_once ON public.weather_station_readings USING btree (supersedes_id) WHERE (supersedes_id IS NOT NULL)'
    ]::text[];
BEGIN
    -- Every trigger on the ten new tables, exactly, and every -37 trigger on an older table, with its enabled mode.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
           FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
          WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
         EXCEPT SELECT unnest(c_triggers))
        UNION ALL
        (SELECT unnest(c_triggers)
         EXCEPT SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text
                  FROM pg_catalog.pg_trigger t WHERE NOT t.tgisinternal)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 trigger is missing, changed, unlisted or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every column of the ten new tables and the two rule tables, and -37's
    -- columns on older tables, with its type, NOT NULL and column grants.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || pg_catalog.format_type(a.atttypid, a.atttypmod) || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-') AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
            AND (c.relname = ANY (c_newtabs) OR c.relname || '.' || a.attname = ANY (c_oldcols)
                 OR c.relname IN ('disconnect_rules', 'disconnect_tariffs'))
         EXCEPT SELECT unnest(c_columns))
        UNION ALL
        (SELECT unnest(c_columns)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || pg_catalog.format_type(a.atttypid, a.atttypmod) || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 column is missing or unlisted, lost NOT NULL, or changed its type, nullability or column grants:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every index of the ten new tables, exactly, and -37's on an older one.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT i.indexdef AS x FROM pg_catalog.pg_indexes i
          WHERE i.schemaname = 'public' AND i.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_indexes))
        UNION ALL
        (SELECT unnest(c_indexes)
         EXCEPT SELECT i.indexdef FROM pg_catalog.pg_indexes i WHERE i.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 index is missing, changed or unlisted:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-') AS x
           FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_policies))
        UNION ALL
        (SELECT unnest(c_policies)
         EXCEPT SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                       || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                  FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-37 table''s row-security policy is missing, changed or unlisted:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_disconnect_guard_invariants() IS
    'v5.4.2-37. Raises invalid_grant_operation (0LP01) unless, as built: every trigger on -37''s ten tables (exactly) and -37''s triggers on collections_decisions, communications, notice_template_versions, customer_program_enrollments, customer_program_enrollment_events and agency_pledges, with their modes; the constraints of those tables and the keys the rule tables add; the grants, row security, policies, columns (NOT NULL, column grants) and indexes of the ten; the grants and columns of the two rule tables, and the two columns added to older tables; -37''s functions and the helpers its guards rest on, by body, settings and grants. The rule tables'' shared parts are assert_rule_table_invariants''s; collections_decision_rules is assert_lateness_guard_invariants''s.';
REVOKE ALL ON FUNCTION public.assert_disconnect_guard_invariants() FROM PUBLIC;

-- @@CARRIED assert_lateness_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_lateness_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE CONSTRAINT TRIGGER z_enforce_late_fee_rules_cited AFTER INSERT ON public.collections_decisions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.act = ''late_fee''::text) AND (new.outcome = ''eligible''::text))) EXECUTE FUNCTION enforce_late_fee_rules_cited() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_customer_classes FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decision_rules FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decision_rules FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER b_enforce_collections_decision_rule BEFORE INSERT ON public.collections_decision_rules FOR EACH ROW EXECUTE FUNCTION enforce_collections_decision_rule() | A',
        'CREATE TRIGGER b_enforce_due_date_delay_event BEFORE INSERT ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION enforce_due_date_delay_event() | A',
        'CREATE TRIGGER b_enforce_due_date_delay_request BEFORE INSERT ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION enforce_due_date_delay_request() | A',
        'CREATE TRIGGER b_enforce_payment_plan_rules BEFORE INSERT OR UPDATE ON public.payment_plan_terms FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_rules() | A',
        'CREATE TRIGGER b_enforce_utility_calendar_entry BEFORE INSERT ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION enforce_utility_calendar_entry() | A',
        'CREATE TRIGGER b_enforce_utility_calendar_entry BEFORE INSERT ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION enforce_utility_calendar_entry() | A',
        'CREATE TRIGGER d_require_payment_plan_rules BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_payment_plan_rules() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_customer_classes FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decision_rules FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.due_date_delay_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.due_date_delay_requests FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.utility_calendar_days FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.utility_calendar_weeks FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'collections_customer_classes collections_customer_classes_class_code_check CHECK ((class_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'collections_customer_classes collections_customer_classes_pkey PRIMARY KEY (state_code, service_type, class_code)',
        'collections_customer_classes collections_customer_classes_source_note_check CHECK ((source_note ~ ''[[:alnum:]]''::text))',
        'collections_decision_rules collections_decision_rules_decision_fkey FOREIGN KEY (decision_id, tenant_id) REFERENCES collections_decisions(id, tenant_id)',
        'collections_decision_rules collections_decision_rules_disconnect_rule_fkey FOREIGN KEY (disconnect_rule_id) REFERENCES disconnect_rules(id)',
        'collections_decision_rules collections_decision_rules_disconnect_tariff_fkey FOREIGN KEY (disconnect_tariff_id, tenant_id) REFERENCES disconnect_tariffs(id, tenant_id)',
        'collections_decision_rules collections_decision_rules_ground_check CHECK (((ground IS NOT NULL) = (num_nonnulls(disconnect_rule_id, disconnect_tariff_id) = 1)))',
        'collections_decision_rules collections_decision_rules_ground_fkey FOREIGN KEY (ground) REFERENCES disconnect_grounds(ground_code)',
        'collections_decision_rules collections_decision_rules_late_fee_rule_fkey FOREIGN KEY (late_fee_rule_id) REFERENCES late_fee_rules(id)',
        'collections_decision_rules collections_decision_rules_late_fee_tariff_fkey FOREIGN KEY (late_fee_tariff_id, tenant_id) REFERENCES late_fee_tariffs(id, tenant_id)',
        'collections_decision_rules collections_decision_rules_one_rule_check CHECK ((num_nonnulls(late_fee_rule_id, late_fee_tariff_id, disconnect_rule_id, disconnect_tariff_id) = 1))',
        'collections_decision_rules collections_decision_rules_pkey PRIMARY KEY (id)',
        'collections_decision_rules collections_decision_rules_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'due_date_delay_events due_date_delay_events_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'due_date_delay_events due_date_delay_events_pkey PRIMARY KEY (id)',
        'due_date_delay_events due_date_delay_events_request_fkey FOREIGN KEY (request_id, tenant_id) REFERENCES due_date_delay_requests(id, tenant_id)',
        'due_date_delay_events due_date_delay_events_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'due_date_delay_events due_date_delay_events_type_check CHECK ((event_type = ANY (ARRAY[''proof_accepted''::text, ''ended''::text])))',
        'due_date_delay_requests due_date_delay_requests_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'due_date_delay_requests due_date_delay_requests_id_tenant_key UNIQUE (id, tenant_id)',
        'due_date_delay_requests due_date_delay_requests_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'due_date_delay_requests due_date_delay_requests_location_fkey FOREIGN KEY (location_id, tenant_id) REFERENCES service_locations(id, tenant_id)',
        'due_date_delay_requests due_date_delay_requests_pkey PRIMARY KEY (id)',
        'due_date_delay_requests due_date_delay_requests_scope_check CHECK ((scope = ANY (ARRAY[''one_bill''::text, ''this_and_later''::text])))',
        'due_date_delay_requests due_date_delay_requests_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'late_fee_rules late_fee_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class) REFERENCES collections_customer_classes(state_code, service_type, class_code)',
        'late_fee_tariffs late_fee_tariffs_id_tenant_key UNIQUE (id, tenant_id)',
        'payment_due_rules payment_due_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class) REFERENCES collections_customer_classes(state_code, service_type, class_code)',
        'payment_plan_rules payment_plan_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class) REFERENCES collections_customer_classes(state_code, service_type, class_code)',
        'payment_plan_tariffs payment_plan_tariffs_id_tenant_key UNIQUE (id, tenant_id)',
        'payment_plan_terms payment_plan_terms_plan_rule_fkey FOREIGN KEY (plan_rule_id) REFERENCES payment_plan_rules(id)',
        'payment_plan_terms payment_plan_terms_plan_tariff_fkey FOREIGN KEY (plan_tariff_id, tenant_id) REFERENCES payment_plan_tariffs(id, tenant_id)',
        'payment_plan_terms payment_plan_terms_rules_check CHECK (((num_nonnulls(plan_rule_id, plan_tariff_id) = 0) OR (num_nonnulls(state_code, service_type, system_kind, customer_class) = 4)))',
        'utility_calendar_days utility_calendar_days_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'utility_calendar_days utility_calendar_days_date_check CHECK (isfinite(calendar_date))',
        'utility_calendar_days utility_calendar_days_id_tenant_key UNIQUE (id, tenant_id)',
        'utility_calendar_days utility_calendar_days_pkey PRIMARY KEY (id)',
        'utility_calendar_days utility_calendar_days_reason_check CHECK ((reason ~ ''[[:alnum:]]''::text))',
        'utility_calendar_days utility_calendar_days_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id) REFERENCES utility_calendar_days(id, tenant_id)',
        'utility_calendar_days utility_calendar_days_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'utility_calendar_weeks utility_calendar_weeks_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'utility_calendar_weeks utility_calendar_weeks_date_check CHECK (isfinite(effective_from))',
        'utility_calendar_weeks utility_calendar_weeks_days_check CHECK (((cardinality(business_days) >= 1) AND (array_position(business_days, NULL::integer) IS NULL) AND (array_position(staffed_days, NULL::integer) IS NULL) AND (cardinality(business_days) = ((((((((1 = ANY (business_days)))::integer + ((2 = ANY (business_days)))::integer) + ((3 = ANY (business_days)))::integer) + ((4 = ANY (business_days)))::integer) + ((5 = ANY (business_days)))::integer) + ((6 = ANY (business_days)))::integer) + ((7 = ANY (business_days)))::integer)) AND (cardinality(staffed_days) = ((((((((1 = ANY (staffed_days)))::integer + ((2 = ANY (staffed_days)))::integer) + ((3 = ANY (staffed_days)))::integer) + ((4 = ANY (staffed_days)))::integer) + ((5 = ANY (staffed_days)))::integer) + ((6 = ANY (staffed_days)))::integer) + ((7 = ANY (staffed_days)))::integer))))',
        'utility_calendar_weeks utility_calendar_weeks_id_tenant_key UNIQUE (id, tenant_id)',
        'utility_calendar_weeks utility_calendar_weeks_pkey PRIMARY KEY (id)',
        'utility_calendar_weeks utility_calendar_weeks_reason_check CHECK ((reason ~ ''[[:alnum:]]''::text))',
        'utility_calendar_weeks utility_calendar_weeks_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id) REFERENCES utility_calendar_weeks(id, tenant_id)',
        'utility_calendar_weeks utility_calendar_weeks_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'collections_customer_classes | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'collections_decision_rules | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'due_date_delay_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'due_date_delay_requests | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'late_fee_rules | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'late_fee_tariffs | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_due_rules | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'payment_due_tariffs | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_plan_rules | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'payment_plan_tariffs | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'utility_calendar_days | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'utility_calendar_weeks | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'assert_rule_read_committed(text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | bbe697c1556aa47d7af712bb3f7a1d0c',
        'due_date_delay_bill_day(uuid,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 9fbe02fbe10a30064e44519155aa8822',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_collections_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | efbcf1af725d232c5880344d5e529360',
        'enforce_collections_decision_rule() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 635e20ce43284ce10c54e065298903c6',
        'enforce_due_date_delay_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 7ae2de1630c95bffbc68e379d88802b2',
        'enforce_due_date_delay_request() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | ef94fe1a57296bdf369f3d7bd2899e18',
        'enforce_late_fee_rules_cited() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | d0981768384f65042ac3008edede6e9e',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_payment_plan_row() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 94f57db4dc0452146fdbe8e41e1816b7',
        'enforce_payment_plan_rules() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 6528b4f0983e322db6b331bad72c9a24',
        'enforce_utility_calendar_entry() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 94bb450ab7acd2170dd03a52db46ea10',
        'invoice_due_date_as_of(uuid,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 4ba857ff1ff473a2ebc4cf828f3a66d2',
        'invoice_lineage_first_issued(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 59cda77524cabb19eb3fdf72c0d1e0cc',
        'invoice_lineage_root(uuid) | false | s | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | b5aa3f3d537335c0f7180c81488cdf7e',
        'is_invoice_issued(text) | false | i | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ae7902d156c2325132cef9149cae622f',
        'late_fee_rule_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 63b6940ce87a22ad240f307d740b7d71',
        'late_fee_tariff_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 7e9a02dcbb8102ef86c0911dce1f7cdc',
        'late_fee_tariff_compare(jsonb,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 4683950a9d76cc53688099195b14e9f9',
        'lateness_rule_insert_check(jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 4e61762f729a85439f444e0c241aefdd',
        'lateness_rules_cite(text,text,regclass,uuid,regclass,uuid,uuid,text,text,text,text,date) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | f48eee37fd3cfce8a8cb9d8f7b359cfb',
        'lateness_tariff_insert_check(jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 78656ca79a67f32f5fcb1c92274f7882',
        'lateness_tariff_on_record(uuid,timestamp with time zone,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 1646cfda8c05c25e11cd0edf9e82dab8',
        'lateness_tenant_check(text,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | a6930e96ce5020a20b048358ec2a1502',
        'lateness_terms_check(text,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 75824f04919cfe25f82a9e1a6a254539',
        'payment_due_rule_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | b905186052b321278891c78baa8c0715',
        'payment_due_tariff_compare(jsonb,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | e034d29b6872ab688f3372a57f48566e',
        'payment_plan_rule_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 919f09d68070d336cccf5db155f181d2',
        'payment_plan_tariff_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | fb6df92969890b8a7b69b5299a5d4cb4',
        'payment_plan_tariff_compare(jsonb,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 942d479f0420ee85d3ffb4fee4469d4f',
        'require_payment_plan_rules() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 06dedab2eaf7d74aa6273bc1eae4860f',
        'rule_law_row_as_of(regclass,uuid,text,text,text,jsonb,date) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ad13b28249e9193bcada04283b362943',
        'rule_row_cite(regclass,uuid,date) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 2275e986ae8318c8c0ada095dd6c23db',
        'stamp_lateness_recorder() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 30a9f6a87fd828ec91683e7c3d01b529',
        'stamp_log_created_at() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 557d1880e43c1e30af14dbb05b16ece3',
        'tenant_load_window_open(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 28e38bf6fa829bdabe26d1d1ffdb6ada',
        'utility_day_open(uuid,date,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | b7be46029da9443de4ebb429a3322772',
        'utility_next_business_day(uuid,date,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 185d40d4b9b46e4c0e06f2255b19d7c2'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'collections_decision_rules | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'due_date_delay_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'due_date_delay_requests | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'utility_calendar_days | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'utility_calendar_weeks | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_columns CONSTANT text[] := ARRAY[
        -- @@COLUMNS@@
        'collections_customer_classes.class_code | text | true | -',
        'collections_customer_classes.description | text | true | -',
        'collections_customer_classes.service_type | text | true | -',
        'collections_customer_classes.source_note | text | true | -',
        'collections_customer_classes.state_code | text | true | -',
        'collections_decision_rules.created_at | timestamp with time zone | true | -',
        'collections_decision_rules.customer_class | text | true | -',
        'collections_decision_rules.decision_id | uuid | true | -',
        'collections_decision_rules.disconnect_rule_id | uuid | false | -',
        'collections_decision_rules.disconnect_tariff_id | uuid | false | -',
        'collections_decision_rules.governing_date | date | true | -',
        'collections_decision_rules.ground | text | false | -',
        'collections_decision_rules.id | uuid | true | -',
        'collections_decision_rules.late_fee_rule_id | uuid | false | -',
        'collections_decision_rules.late_fee_tariff_id | uuid | false | -',
        'collections_decision_rules.service_type | text | true | -',
        'collections_decision_rules.state_code | text | true | -',
        'collections_decision_rules.system_kind | text | true | -',
        'collections_decision_rules.tenant_id | uuid | true | -',
        'due_date_delay_events.created_at | timestamp with time zone | true | -',
        'due_date_delay_events.created_by | uuid | false | -',
        'due_date_delay_events.event_type | text | true | -',
        'due_date_delay_events.evidence_ref | text | false | -',
        'due_date_delay_events.id | uuid | true | -',
        'due_date_delay_events.occurred_on | date | true | -',
        'due_date_delay_events.reason | text | false | -',
        'due_date_delay_events.request_id | uuid | true | -',
        'due_date_delay_events.tenant_id | uuid | true | -',
        'due_date_delay_requests.attests_entire_premises | boolean | true | -',
        'due_date_delay_requests.attests_residential | boolean | true | -',
        'due_date_delay_requests.created_at | timestamp with time zone | true | -',
        'due_date_delay_requests.created_by | uuid | false | -',
        'due_date_delay_requests.customer_id | uuid | true | -',
        'due_date_delay_requests.id | uuid | true | -',
        'due_date_delay_requests.invoice_id | uuid | true | -',
        'due_date_delay_requests.location_id | uuid | true | -',
        'due_date_delay_requests.requested_on | date | true | -',
        'due_date_delay_requests.scope | text | true | -',
        'due_date_delay_requests.service_type | text | true | -',
        'due_date_delay_requests.state_code | text | true | -',
        'due_date_delay_requests.system_kind | text | true | -',
        'due_date_delay_requests.tenant_id | uuid | true | -',
        'late_fee_rules.closed_at | timestamp with time zone | false | -',
        'late_fee_rules.closed_by | text | false | -',
        'late_fee_rules.commission_jurisdiction | boolean | false | -',
        'late_fee_rules.created_at | timestamp with time zone | true | -',
        'late_fee_rules.customer_class | text | true | -',
        'late_fee_rules.effective_from | date | true | -',
        'late_fee_rules.effective_to | date | false | -',
        'late_fee_rules.exempt_program_codes | text[] | true | -',
        'late_fee_rules.id | uuid | true | -',
        'late_fee_rules.jurisdiction_span | int4range | true | -',
        'late_fee_rules.owner_span | int4multirange | true | -',
        'late_fee_rules.owner_types | text[] | false | -',
        'late_fee_rules.recorded_txid | bigint | false | -',
        'late_fee_rules.service_type | text | true | -',
        'late_fee_rules.source_note | text | true | -',
        'late_fee_rules.state_code | text | true | -',
        'late_fee_rules.system_kinds | text[] | false | -',
        'late_fee_rules.system_span | int4multirange | true | -',
        'late_fee_rules.terms | jsonb | true | -',
        'late_fee_rules.terms_kind | text | true | -',
        'late_fee_rules.terms_source | text | true | -',
        'late_fee_rules.terms_version | integer | true | -',
        'late_fee_tariffs.closed_at | timestamp with time zone | false | -',
        'late_fee_tariffs.closed_by | uuid | false | -',
        'late_fee_tariffs.created_at | timestamp with time zone | true | -',
        'late_fee_tariffs.created_by | uuid | false | -',
        'late_fee_tariffs.customer_class | text | true | -',
        'late_fee_tariffs.effective_from | date | true | -',
        'late_fee_tariffs.effective_to | date | false | -',
        'late_fee_tariffs.exempt_program_codes | text[] | true | -',
        'late_fee_tariffs.id | uuid | true | -',
        'late_fee_tariffs.recorded_txid | bigint | false | -',
        'late_fee_tariffs.service_type | text | true | -',
        'late_fee_tariffs.state_code | text | true | -',
        'late_fee_tariffs.system_kind | text | true | -',
        'late_fee_tariffs.tariff_reference | text | true | -',
        'late_fee_tariffs.tenant_id | uuid | true | -',
        'late_fee_tariffs.terms | jsonb | true | -',
        'late_fee_tariffs.terms_kind | text | true | -',
        'late_fee_tariffs.terms_source | text | true | -',
        'late_fee_tariffs.terms_version | integer | true | -',
        'payment_due_rules.closed_at | timestamp with time zone | false | -',
        'payment_due_rules.closed_by | text | false | -',
        'payment_due_rules.commission_jurisdiction | boolean | false | -',
        'payment_due_rules.created_at | timestamp with time zone | true | -',
        'payment_due_rules.customer_class | text | true | -',
        'payment_due_rules.effective_from | date | true | -',
        'payment_due_rules.effective_to | date | false | -',
        'payment_due_rules.id | uuid | true | -',
        'payment_due_rules.jurisdiction_span | int4range | true | -',
        'payment_due_rules.owner_span | int4multirange | true | -',
        'payment_due_rules.owner_types | text[] | false | -',
        'payment_due_rules.recorded_txid | bigint | false | -',
        'payment_due_rules.service_type | text | true | -',
        'payment_due_rules.source_note | text | true | -',
        'payment_due_rules.state_code | text | true | -',
        'payment_due_rules.system_kinds | text[] | false | -',
        'payment_due_rules.system_span | int4multirange | true | -',
        'payment_due_rules.terms | jsonb | true | -',
        'payment_due_rules.terms_kind | text | true | -',
        'payment_due_rules.terms_source | text | true | -',
        'payment_due_rules.terms_version | integer | true | -',
        'payment_due_tariffs.closed_at | timestamp with time zone | false | -',
        'payment_due_tariffs.closed_by | uuid | false | -',
        'payment_due_tariffs.created_at | timestamp with time zone | true | -',
        'payment_due_tariffs.created_by | uuid | false | -',
        'payment_due_tariffs.customer_class | text | true | -',
        'payment_due_tariffs.effective_from | date | true | -',
        'payment_due_tariffs.effective_to | date | false | -',
        'payment_due_tariffs.id | uuid | true | -',
        'payment_due_tariffs.recorded_txid | bigint | false | -',
        'payment_due_tariffs.service_type | text | true | -',
        'payment_due_tariffs.state_code | text | true | -',
        'payment_due_tariffs.system_kind | text | true | -',
        'payment_due_tariffs.tariff_reference | text | true | -',
        'payment_due_tariffs.tenant_id | uuid | true | -',
        'payment_due_tariffs.terms | jsonb | true | -',
        'payment_due_tariffs.terms_kind | text | true | -',
        'payment_due_tariffs.terms_source | text | true | -',
        'payment_due_tariffs.terms_version | integer | true | -',
        'payment_plan_rules.closed_at | timestamp with time zone | false | -',
        'payment_plan_rules.closed_by | text | false | -',
        'payment_plan_rules.commission_jurisdiction | boolean | false | -',
        'payment_plan_rules.created_at | timestamp with time zone | true | -',
        'payment_plan_rules.customer_class | text | true | -',
        'payment_plan_rules.effective_from | date | true | -',
        'payment_plan_rules.effective_to | date | false | -',
        'payment_plan_rules.id | uuid | true | -',
        'payment_plan_rules.jurisdiction_span | int4range | true | -',
        'payment_plan_rules.owner_span | int4multirange | true | -',
        'payment_plan_rules.owner_types | text[] | false | -',
        'payment_plan_rules.recorded_txid | bigint | false | -',
        'payment_plan_rules.service_type | text | true | -',
        'payment_plan_rules.source_note | text | true | -',
        'payment_plan_rules.state_code | text | true | -',
        'payment_plan_rules.system_kinds | text[] | false | -',
        'payment_plan_rules.system_span | int4multirange | true | -',
        'payment_plan_rules.terms | jsonb | true | -',
        'payment_plan_rules.terms_kind | text | true | -',
        'payment_plan_rules.terms_source | text | true | -',
        'payment_plan_rules.terms_version | integer | true | -',
        'payment_plan_tariffs.closed_at | timestamp with time zone | false | -',
        'payment_plan_tariffs.closed_by | uuid | false | -',
        'payment_plan_tariffs.created_at | timestamp with time zone | true | -',
        'payment_plan_tariffs.created_by | uuid | false | -',
        'payment_plan_tariffs.customer_class | text | true | -',
        'payment_plan_tariffs.effective_from | date | true | -',
        'payment_plan_tariffs.effective_to | date | false | -',
        'payment_plan_tariffs.id | uuid | true | -',
        'payment_plan_tariffs.recorded_txid | bigint | false | -',
        'payment_plan_tariffs.service_type | text | true | -',
        'payment_plan_tariffs.state_code | text | true | -',
        'payment_plan_tariffs.system_kind | text | true | -',
        'payment_plan_tariffs.tariff_reference | text | true | -',
        'payment_plan_tariffs.tenant_id | uuid | true | -',
        'payment_plan_tariffs.terms | jsonb | true | -',
        'payment_plan_tariffs.terms_kind | text | true | -',
        'payment_plan_tariffs.terms_source | text | true | -',
        'payment_plan_tariffs.terms_version | integer | true | -',
        'payment_plan_terms.customer_class | text | false | -',
        'payment_plan_terms.plan_rule_id | uuid | false | -',
        'payment_plan_terms.plan_tariff_id | uuid | false | -',
        'payment_plan_terms.rules_cited_on | date | false | -',
        'payment_plan_terms.service_type | text | false | -',
        'payment_plan_terms.state_code | text | false | -',
        'payment_plan_terms.system_kind | text | false | -',
        'utility_calendar_days.calendar_date | date | true | -',
        'utility_calendar_days.created_at | timestamp with time zone | true | -',
        'utility_calendar_days.created_by | uuid | false | -',
        'utility_calendar_days.id | uuid | true | -',
        'utility_calendar_days.is_business_day | boolean | true | -',
        'utility_calendar_days.is_staffed_day | boolean | true | -',
        'utility_calendar_days.reason | text | true | -',
        'utility_calendar_days.supersedes_id | uuid | false | -',
        'utility_calendar_days.tenant_id | uuid | true | -',
        'utility_calendar_weeks.business_days | integer[] | true | -',
        'utility_calendar_weeks.created_at | timestamp with time zone | true | -',
        'utility_calendar_weeks.created_by | uuid | false | -',
        'utility_calendar_weeks.effective_from | date | true | -',
        'utility_calendar_weeks.id | uuid | true | -',
        'utility_calendar_weeks.reason | text | true | -',
        'utility_calendar_weeks.staffed_days | integer[] | true | -',
        'utility_calendar_weeks.supersedes_id | uuid | false | -',
        'utility_calendar_weeks.tenant_id | uuid | true | -'
    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['collections_customer_classes', 'utility_calendar_weeks', 'utility_calendar_days', 'due_date_delay_requests', 'due_date_delay_events', 'collections_decision_rules'];
    c_newtabs CONSTANT text[] := c_tabset;
    c_oldcols CONSTANT text[] := ARRAY['payment_plan_terms.state_code', 'payment_plan_terms.service_type', 'payment_plan_terms.system_kind', 'payment_plan_terms.customer_class', 'payment_plan_terms.plan_rule_id', 'payment_plan_terms.plan_tariff_id', 'payment_plan_terms.rules_cited_on'];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX collections_decision_rules_disconnect_rule_idx ON public.collections_decision_rules USING btree (disconnect_rule_id) WHERE (disconnect_rule_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_disconnect_tariff_idx ON public.collections_decision_rules USING btree (disconnect_tariff_id) WHERE (disconnect_tariff_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_rule_idx ON public.collections_decision_rules USING btree (late_fee_rule_id) WHERE (late_fee_rule_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_tariff_idx ON public.collections_decision_rules USING btree (late_fee_tariff_id) WHERE (late_fee_tariff_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_tenant_idx ON public.collections_decision_rules USING btree (tenant_id)',
        'CREATE INDEX due_date_delay_requests_invoice_idx ON public.due_date_delay_requests USING btree (invoice_id)',
        'CREATE INDEX due_date_delay_requests_premise_idx ON public.due_date_delay_requests USING btree (tenant_id, customer_id, location_id)',
        'CREATE INDEX payment_plan_terms_plan_rule_idx ON public.payment_plan_terms USING btree (plan_rule_id) WHERE (plan_rule_id IS NOT NULL)',
        'CREATE INDEX payment_plan_terms_plan_tariff_idx ON public.payment_plan_terms USING btree (plan_tariff_id) WHERE (plan_tariff_id IS NOT NULL)',
        'CREATE UNIQUE INDEX collections_customer_classes_pkey ON public.collections_customer_classes USING btree (state_code, service_type, class_code)',
        'CREATE UNIQUE INDEX collections_decision_rules_disconnect_law_once ON public.collections_decision_rules USING btree (decision_id, service_type) WHERE (disconnect_rule_id IS NOT NULL)',
        'CREATE UNIQUE INDEX collections_decision_rules_disconnect_tariff_once ON public.collections_decision_rules USING btree (decision_id, service_type) WHERE (disconnect_tariff_id IS NOT NULL)',
        'CREATE UNIQUE INDEX collections_decision_rules_law_once ON public.collections_decision_rules USING btree (decision_id, service_type) WHERE (late_fee_rule_id IS NOT NULL)',
        'CREATE UNIQUE INDEX collections_decision_rules_pkey ON public.collections_decision_rules USING btree (id)',
        'CREATE UNIQUE INDEX collections_decision_rules_tariff_once ON public.collections_decision_rules USING btree (decision_id, service_type) WHERE (late_fee_tariff_id IS NOT NULL)',
        'CREATE UNIQUE INDEX due_date_delay_events_each_once ON public.due_date_delay_events USING btree (request_id, event_type)',
        'CREATE UNIQUE INDEX due_date_delay_events_pkey ON public.due_date_delay_events USING btree (id)',
        'CREATE UNIQUE INDEX due_date_delay_requests_id_tenant_key ON public.due_date_delay_requests USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX due_date_delay_requests_pkey ON public.due_date_delay_requests USING btree (id)',
        'CREATE UNIQUE INDEX utility_calendar_days_first_once ON public.utility_calendar_days USING btree (tenant_id, calendar_date) WHERE (supersedes_id IS NULL)',
        'CREATE UNIQUE INDEX utility_calendar_days_id_tenant_key ON public.utility_calendar_days USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX utility_calendar_days_pkey ON public.utility_calendar_days USING btree (id)',
        'CREATE UNIQUE INDEX utility_calendar_days_superseded_once ON public.utility_calendar_days USING btree (supersedes_id) WHERE (supersedes_id IS NOT NULL)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_first_once ON public.utility_calendar_weeks USING btree (tenant_id, effective_from) WHERE (supersedes_id IS NULL)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_id_tenant_key ON public.utility_calendar_weeks USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_pkey ON public.utility_calendar_weeks USING btree (id)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_superseded_once ON public.utility_calendar_weeks USING btree (supersedes_id) WHERE (supersedes_id IS NOT NULL)'
    ]::text[];
BEGIN
    -- Every trigger on the six new tables, exactly, and every -35 trigger on an older table, with its enabled mode.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
           FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
          WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
         EXCEPT SELECT unnest(c_triggers))
        UNION ALL
        (SELECT unnest(c_triggers)
         EXCEPT SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text
                  FROM pg_catalog.pg_trigger t WHERE NOT t.tgisinternal)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 trigger is missing, changed, unlisted or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every column of the six new tables and the six rule tables, and -35's
    -- columns on an older table, with its type, NOT NULL and column grants.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || pg_catalog.format_type(a.atttypid, a.atttypmod) || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-') AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
            AND (c.relname = ANY (c_newtabs) OR c.relname || '.' || a.attname = ANY (c_oldcols)
                 OR c.relname IN ('payment_due_rules', 'payment_due_tariffs', 'late_fee_rules', 'late_fee_tariffs', 'payment_plan_rules', 'payment_plan_tariffs'))
         EXCEPT SELECT unnest(c_columns))
        UNION ALL
        (SELECT unnest(c_columns)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || pg_catalog.format_type(a.atttypid, a.atttypmod) || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 column is missing or unlisted, lost NOT NULL, or changed its type, nullability or column grants:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every index of the six new tables, exactly, and -35's on an older one.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT i.indexdef AS x FROM pg_catalog.pg_indexes i
          WHERE i.schemaname = 'public' AND i.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_indexes))
        UNION ALL
        (SELECT unnest(c_indexes)
         EXCEPT SELECT i.indexdef FROM pg_catalog.pg_indexes i WHERE i.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 index is missing, changed or unlisted:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-') AS x
           FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_policies))
        UNION ALL
        (SELECT unnest(c_policies)
         EXCEPT SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                       || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                  FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 table''s row-security policy is missing, changed or unlisted:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_lateness_guard_invariants() IS
    'v5.4.2-35. Raises invalid_grant_operation (0LP01) unless, as built: every trigger on -35''s six record tables (exactly) and -35''s triggers on collections_decisions, payment_plan_terms and customer_program_enrollment_events, with their modes; the constraints of those tables, the three law tables'' class keys and the two tariff keys the citations rest on; the six tables'' grants, row security, policies, columns (NOT NULL, column grants) and indexes, and -35''s columns and indexes on payment_plan_terms; -35''s functions and the helpers its guards rest on, by body, settings and grants. The six rule tables'' shared parts are assert_rule_table_invariants''s.';
REVOKE ALL ON FUNCTION public.assert_lateness_guard_invariants() FROM PUBLIC;
-- @@END CARRIED@@

-- @@CARRIED assert_communication_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_communication_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE CONSTRAINT TRIGGER zz_require_disconnect_notice_fact AFTER INSERT ON public.communications DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.kind = ''disconnection_notice''::text) AND (new.copies_communication_id IS NULL) AND (NOT new.is_load))) EXECUTE FUNCTION require_disconnect_notice_fact() | A',
        'CREATE TRIGGER a0_fill_enrollment_event_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION fill_enrollment_event_notice() | A',
        'CREATE TRIGGER a_enforce_bill_message_frozen BEFORE INSERT OR UPDATE ON public.bill_messages FOR EACH ROW EXECUTE FUNCTION enforce_bill_message_frozen() | A',
        'CREATE TRIGGER a_enforce_communication BEFORE INSERT ON public.communications FOR EACH ROW EXECUTE FUNCTION enforce_communication() | A',
        'CREATE TRIGGER a_enforce_communication_event BEFORE INSERT ON public.communication_events FOR EACH ROW EXECUTE FUNCTION enforce_communication_event() | A',
        'CREATE TRIGGER a_enforce_customer_format_need BEFORE INSERT ON public.customer_format_needs FOR EACH ROW EXECUTE FUNCTION enforce_customer_format_need() | A',
        'CREATE TRIGGER a_enforce_delivery_consent BEFORE INSERT ON public.customer_delivery_consents FOR EACH ROW EXECUTE FUNCTION enforce_delivery_consent() | A',
        'CREATE TRIGGER a_enforce_delivery_election BEFORE INSERT OR UPDATE OF billing_delivery_method ON public.customers FOR EACH ROW EXECUTE FUNCTION enforce_delivery_election() | A',
        'CREATE TRIGGER a_enforce_invoice_sending_record BEFORE INSERT OR UPDATE ON public.invoices FOR EACH ROW EXECUTE FUNCTION enforce_invoice_sending_record() | A',
        'CREATE TRIGGER a_enforce_notice_left_setting_forward BEFORE INSERT ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION enforce_notice_left_setting_forward() | A',
        'CREATE TRIGGER a_enforce_notice_template BEFORE INSERT OR UPDATE ON public.notice_templates FOR EACH ROW EXECUTE FUNCTION enforce_notice_template() | A',
        'CREATE TRIGGER a_enforce_notice_template_variant BEFORE INSERT OR UPDATE ON public.notice_template_variants FOR EACH ROW EXECUTE FUNCTION enforce_notice_template_variant() | A',
        'CREATE TRIGGER a_enforce_notice_template_version BEFORE INSERT OR UPDATE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION enforce_notice_template_version() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.communication_events FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.communications FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.customer_delivery_consents FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.customer_format_needs FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER b_enforce_dunning_communication BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_dunning_communication() | A',
        'CREATE TRIGGER b_enforce_notice_contents BEFORE INSERT OR UPDATE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION enforce_notice_contents() | A',
        'CREATE TRIGGER b_enforce_visit_notice_and_read BEFORE INSERT OR UPDATE ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_visit_notice_and_read() | A',
        'CREATE TRIGGER c_enforce_decision_after_notices BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_decision_after_notices() | A',
        'CREATE TRIGGER c_require_enrollment_lapse_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_enrollment_lapse_notice() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_templates FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_template_variants FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.communication_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.communications FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_delivery_consents FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_format_needs FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_templates FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_template_variants FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_template_versions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER z_consent_withdrawal_forces_mail AFTER INSERT ON public.customer_delivery_consents FOR EACH ROW EXECUTE FUNCTION consent_withdrawal_forces_mail() | A',
        'CREATE TRIGGER z_log_customer_attribute_changes AFTER INSERT OR UPDATE ON public.customers FOR EACH ROW EXECUTE FUNCTION log_customer_attribute_changes() | A',
        'CREATE TRIGGER z_project_bill_sending AFTER INSERT ON public.communication_events FOR EACH ROW EXECUTE FUNCTION communication_project_bill() | A',
        'CREATE TRIGGER z_project_bill_sending AFTER INSERT ON public.communications FOR EACH ROW EXECUTE FUNCTION communication_project_bill() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'communication_events communication_events_communication_fkey FOREIGN KEY (communication_id, tenant_id) REFERENCES communications(id, tenant_id)',
        'communication_events communication_events_outcome_check CHECK ((outcome = ANY (ARRAY[''vendor_accepted''::text, ''delivered''::text, ''bounced''::text, ''returned''::text])))',
        'communication_events communication_events_pkey PRIMARY KEY (id)',
        'communication_events communication_events_reason_check CHECK ((((outcome <> ''returned''::text) OR ((reason IS NOT NULL) AND (reason = ANY (ARRAY[''undeliverable''::text, ''refused''::text, ''deceased''::text, ''moved''::text, ''other''::text])))) AND ((reason IS NULL) OR (reason ~ ''[[:alnum:]]''::text))))',
        'communication_events communication_events_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'communication_events communication_events_source_check CHECK (((source IS NOT NULL) AND (source ~ ''[[:alnum:]]''::text)))',
        'communication_events communication_events_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'communications communications_address_check CHECK (((address_used IS NOT NULL) AND (address_used ~ ''[[:alnum:]]''::text)))',
        'communications communications_channel_check CHECK ((channel = ANY (ARRAY[''mail''::text, ''certified_mail''::text, ''hand_delivery''::text, ''door_hanger''::text, ''email''::text, ''text_message''::text, ''portal''::text])))',
        'communications communications_content_check CHECK ((((content_ref IS NOT NULL) AND (content_ref ~ ''[[:alnum:]]''::text) AND (content_sha256 IS NOT NULL) AND (content_sha256 ~ ''^[0-9a-f]{64}$''::text)) OR (is_load AND (content_ref IS NULL) AND (content_sha256 IS NULL))))',
        'communications communications_copies_communication_id_fkey FOREIGN KEY (copies_communication_id) REFERENCES communications(id)',
        'communications communications_copy_check CHECK (((copies_communication_id IS NULL) OR (recipient_contact_id IS NOT NULL)))',
        'communications communications_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'communications communications_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'communications communications_dispute_id_fkey FOREIGN KEY (dispute_id) REFERENCES disputes(id)',
        'communications communications_format_check CHECK ((format = ANY (ARRAY[''standard''::text, ''large_print''::text, ''braille''::text, ''screen_reader''::text])))',
        'communications communications_id_tenant_key UNIQUE (id, tenant_id)',
        'communications communications_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'communications communications_kind_check CHECK ((kind = ANY (ARRAY[''bill''::text, ''reminder''::text, ''disconnection_notice''::text, ''door_hanger''::text, ''lapse_notice''::text, ''plan_breach_notice''::text, ''dispute_result''::text, ''deposit_notice''::text, ''escheat_notice''::text, ''exemption_renewal_notice''::text, ''rate_change_notice''::text, ''annual_notice''::text, ''general''::text])))',
        'communications communications_language_check CHECK ((language = ANY (ARRAY[''en''::text, ''es''::text, ''vi''::text, ''zh''::text, ''ko''::text, ''other''::text])))',
        'communications communications_location_id_fkey FOREIGN KEY (location_id) REFERENCES service_locations(id)',
        'communications communications_pkey PRIMARY KEY (id)',
        'communications communications_recipient_contact_id_fkey FOREIGN KEY (recipient_contact_id) REFERENCES customer_contacts(id)',
        'communications communications_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'communications communications_recorder_check CHECK (((recorded_by IS NOT NULL) OR is_load))',
        'communications communications_template_variant_id_fkey FOREIGN KEY (template_variant_id) REFERENCES notice_template_variants(id)',
        'communications communications_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'communications zz_require_disconnect_notice_fact TRIGGER DEFERRABLE INITIALLY DEFERRED',
        'customer_attribute_history customer_attribute_history_attribute_check CHECK ((attribute = ANY (ARRAY[''billing_delivery_method''::text, ''billing_hold''::text, ''consolidate_invoices''::text, ''do_not_disconnect''::text, ''landlord_responsible''::text, ''customer_type''::text, ''autopay_enabled''::text, ''deposit_status''::text, ''is_state_agency''::text, ''state_agency_basis''::text, ''preferred_language''::text])))',
        'customer_delivery_consents customer_delivery_consents_action_check CHECK ((action = ANY (ARRAY[''grant''::text, ''withdraw''::text])))',
        'customer_delivery_consents customer_delivery_consents_channel_check CHECK ((channel = ANY (ARRAY[''email''::text, ''text_message''::text, ''portal''::text])))',
        'customer_delivery_consents customer_delivery_consents_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'customer_delivery_consents customer_delivery_consents_pkey PRIMARY KEY (id)',
        'customer_delivery_consents customer_delivery_consents_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'customer_delivery_consents customer_delivery_consents_scope_check CHECK ((scope = ANY (ARRAY[''bills''::text, ''notices''::text, ''all''::text])))',
        'customer_delivery_consents customer_delivery_consents_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'customer_delivery_consents customer_delivery_consents_via_check CHECK ((((action = ''grant''::text) AND (granted_via IS NOT NULL) AND (granted_via = ANY (ARRAY[''portal''::text, ''email_confirmed''::text])) AND (withdraws_id IS NULL)) OR ((action = ''withdraw''::text) AND (granted_via IS NULL) AND (withdraws_id IS NOT NULL))))',
        'customer_delivery_consents customer_delivery_consents_withdraws_id_fkey FOREIGN KEY (withdraws_id) REFERENCES customer_delivery_consents(id)',
        'customer_format_needs customer_format_needs_action_check CHECK ((action = ANY (ARRAY[''start''::text, ''end''::text])))',
        'customer_format_needs customer_format_needs_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'customer_format_needs customer_format_needs_need_check CHECK ((need = ANY (ARRAY[''large_print''::text, ''braille''::text, ''screen_reader''::text, ''paper_required''::text])))',
        'customer_format_needs customer_format_needs_pkey PRIMARY KEY (id)',
        'customer_format_needs customer_format_needs_reason_check CHECK (((reason IS NOT NULL) AND (reason ~ ''[[:alnum:]]''::text)))',
        'customer_format_needs customer_format_needs_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'customer_format_needs customer_format_needs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_notice_communication_fkey FOREIGN KEY (notice_communication_id) REFERENCES communications(id)',
        'dunning_events dunning_events_communication_fkey FOREIGN KEY (communication_id) REFERENCES communications(id)',
        'notice_template_variants notice_template_variants_content_check CHECK ((((content_ref IS NOT NULL) AND (content_ref ~ ''[[:alnum:]]''::text) AND (content_sha256 IS NOT NULL) AND (content_sha256 ~ ''^[0-9a-f]{64}$''::text)) OR ((content_ref IS NULL) AND (content_sha256 IS NULL) AND (body_text IS NOT NULL) AND (body_text ~ ''[[:alnum:]]''::text))))',
        'notice_template_variants notice_template_variants_format_check CHECK ((format = ANY (ARRAY[''standard''::text, ''large_print''::text, ''braille''::text, ''screen_reader''::text])))',
        'notice_template_variants notice_template_variants_language_check CHECK ((language = ANY (ARRAY[''en''::text, ''es''::text, ''vi''::text, ''zh''::text, ''ko''::text, ''other''::text])))',
        'notice_template_variants notice_template_variants_pkey PRIMARY KEY (id)',
        'notice_template_variants notice_template_variants_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'notice_template_variants notice_template_variants_version_fkey FOREIGN KEY (version_id, tenant_id) REFERENCES notice_template_versions(id, tenant_id)',
        'notice_template_variants notice_template_variants_version_language_format_key UNIQUE (version_id, language, format)',
        'notice_template_versions notice_template_versions_approval_check CHECK (((status = ''draft''::text) = ((approved_by IS NULL) AND (approved_at IS NULL))))',
        'notice_template_versions notice_template_versions_approved_by_fkey FOREIGN KEY (approved_by) REFERENCES users(id)',
        'notice_template_versions notice_template_versions_bracket_check CHECK (((effective_end IS NULL) OR (effective_end >= effective_start) OR ((status = ''retired''::text) AND (effective_end = (effective_start - 1)))))',
        'notice_template_versions notice_template_versions_id_tenant_key UNIQUE (id, tenant_id)',
        'notice_template_versions notice_template_versions_no_overlap EXCLUDE USING gist (template_id WITH =, daterange(effective_start, effective_end, ''[]''::text) WITH &&) WHERE (((status = ''approved''::text) OR ((status = ''retired''::text) AND ((effective_end IS NULL) OR (effective_end >= effective_start)))))',
        'notice_template_versions notice_template_versions_number_check CHECK ((version_number >= 1))',
        'notice_template_versions notice_template_versions_pkey PRIMARY KEY (id)',
        'notice_template_versions notice_template_versions_status_check CHECK ((status = ANY (ARRAY[''draft''::text, ''approved''::text, ''retired''::text])))',
        'notice_template_versions notice_template_versions_template_fkey FOREIGN KEY (template_id, tenant_id) REFERENCES notice_templates(id, tenant_id)',
        'notice_template_versions notice_template_versions_template_number_key UNIQUE (template_id, version_number)',
        'notice_template_versions notice_template_versions_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'notice_templates notice_templates_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'notice_templates notice_templates_id_tenant_key UNIQUE (id, tenant_id)',
        'notice_templates notice_templates_key_check CHECK (((template_key IS NOT NULL) AND (template_key ~ ''[[:alnum:]]''::text)))',
        'notice_templates notice_templates_kind_check CHECK ((kind = ANY (ARRAY[''reminder''::text, ''disconnection_notice''::text, ''door_hanger''::text, ''lapse_notice''::text, ''plan_breach_notice''::text, ''dispute_result''::text, ''deposit_notice''::text, ''escheat_notice''::text, ''exemption_renewal_notice''::text, ''rate_change_notice''::text, ''annual_notice''::text, ''general''::text])))',
        'notice_templates notice_templates_pkey PRIMARY KEY (id)',
        'notice_templates notice_templates_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'notice_templates notice_templates_tenant_id_template_key_key UNIQUE (tenant_id, template_key)',
        'notice_templates notice_templates_title_check CHECK (((title IS NOT NULL) AND (title ~ ''[[:alnum:]]''::text)))',
        'service_order_field_visits service_order_field_visits_final_reading_fkey FOREIGN KEY (final_reading_id) REFERENCES meter_readings(id)',
        'service_order_field_visits service_order_field_visits_notice_left_fkey FOREIGN KEY (notice_left_communication_id) REFERENCES communications(id)',
        'tenant_configuration_history tenant_configuration_history_disconnect_notice_left_check CHECK (((config_key <> ''settings.disconnect_notice_left_required''::text) OR (new_value IS NULL) OR (jsonb_typeof(new_value) = ANY (ARRAY[''boolean''::text, ''null''::text]))))',
        'tenants tenants_disconnect_notice_left_check CHECK (((NOT (settings ? ''disconnect_notice_left_required''::text)) OR (jsonb_typeof((settings -> ''disconnect_notice_left_required''::text)) = ''boolean''::text)))'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'communication_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'communications | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'customer_delivery_consents | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'customer_format_needs | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'notice_template_variants | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'notice_template_versions | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'notice_templates | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'backfill_bill_sendings() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 47abf07f6690f60a24be599c05b0eae1',
        'collections_act_check(uuid,text,uuid,uuid,uuid,date,boolean,text,timestamp with time zone) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | d5419967809482361f181503a96af31b',
        'communication_project_bill() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | d0982d8bc7d0a3cef5018c1ae5003296',
        'communication_recorder(uuid,text) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 07654e9900a3061e666485543a5451e7',
        'consent_withdrawal_forces_mail() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 0eb24637fc7f3c03b392f7d4670168ee',
        'customer_consent_live(uuid,text,text,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fde1247108303219a7d4652c7cce760b',
        'customer_consent_live_now(uuid,text,text) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 05b8ec7d088c5157c8cee11803debcb2',
        'customer_format_needs_on(uuid,date) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 038342b303977b6958fc9ba9e4ac9239',
        'customers_electronic_without_consent(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | c9fdb0e9ad9f71a81b1085d79b76b120',
        'delivery_method_channel(text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | ecc4b29b3de3d0fef12da8e4a384351b',
        'disconnect_notice_left_required_as_of(uuid,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | f13cc5e074b59ee2ca75e7783a26fdd7',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_bill_message_frozen() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 18891e35db36f015516a0af23e7567c0',
        'enforce_communication() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 3736f2909db2cbea4e95be49cb569b5a',
        'enforce_communication_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 08857616914d91086aa3d364bf842c4d',
        'enforce_customer_format_need() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | f9aead9906c514b730b8adc479d72ff6',
        'enforce_decision_after_notices() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 48945f307be4732996734dc2adc30a12',
        'enforce_delivery_consent() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 93a3a727632e2945665ac6210d63901b',
        'enforce_delivery_election() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 4338f1acd49ada42f09c8cadc7f0deac',
        'enforce_dunning_communication() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 9a5495eb52d034ca87f9e251ed1d093b',
        'enforce_dunning_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 599f71ad2eb0f3dc1a2b957cb309e752',
        'enforce_event_written_by_db() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 1d2baccfe45ae3c6addde8336c0c6802',
        'enforce_invoice_sending_record() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 431e8ded79b044118629818bc51ed914',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_notice_left_setting_forward() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 673f860fbe306a37cf1f7e183aec4f24',
        'enforce_notice_template() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | ff36b043f0b4be9dd96e50480da6743f',
        'enforce_notice_template_variant() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 7a1cc4843918711f0b8e742af6e60a5a',
        'enforce_notice_template_version() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 784e0ebce6e7b8265ba9e20fe65bc637',
        'enforce_visit_notice_and_read() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 5a60e0cb1f4256aafbe35d9e72498d52',
        'fill_enrollment_event_notice() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 3351d694e6ef857784422464d7298335',
        'log_customer_attribute_changes() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 233120056ca80b2effb06254fc25c936',
        'project_bill_sending(uuid) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 2e0bcc5aa1f2643b70bce1b1bad72fa6',
        'record_tenant_configuration_change() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | f0b833c5be9a5e73c4717bd8d766b937',
        'require_enrollment_lapse_notice() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 4710c7197c657eb38ec15f5cd4d3c4f2',
        'tenant_load_window_open(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 28e38bf6fa829bdabe26d1d1ffdb6ada'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'communication_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'communications | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'customer_delivery_consents | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'customer_format_needs | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'notice_template_variants | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'notice_template_versions | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'notice_templates | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_columns CONSTANT text[] := ARRAY[
        -- @@COLUMNS@@
        'communication_events.communication_id | true | -',
        'communication_events.id | true | -',
        'communication_events.occurred_at | true | -',
        'communication_events.outcome | true | -',
        'communication_events.reason | false | -',
        'communication_events.recorded_at | true | -',
        'communication_events.recorded_by | true | -',
        'communication_events.source | true | -',
        'communication_events.tenant_id | true | -',
        'communications.address_used | false | -',
        'communications.campaign_id | false | -',
        'communications.channel | true | -',
        'communications.collections_decision_id | false | -',
        'communications.content_ref | false | -',
        'communications.content_sha256 | false | -',
        'communications.copies_communication_id | false | -',
        'communications.customer_id | true | -',
        'communications.dispute_id | false | -',
        'communications.format | true | -',
        'communications.id | true | -',
        'communications.invoice_id | false | -',
        'communications.is_load | true | -',
        'communications.kind | true | -',
        'communications.language | true | -',
        'communications.location_id | false | -',
        'communications.recipient_contact_id | false | -',
        'communications.recorded_at | true | -',
        'communications.recorded_by | false | -',
        'communications.sent_at | true | -',
        'communications.template_variant_id | false | -',
        'communications.tenant_id | true | -',
        'customer_delivery_consents.action | true | -',
        'customer_delivery_consents.channel | true | -',
        'customer_delivery_consents.customer_id | true | -',
        'customer_delivery_consents.granted_via | false | -',
        'customer_delivery_consents.id | true | -',
        'customer_delivery_consents.recorded_at | true | -',
        'customer_delivery_consents.recorded_by | true | -',
        'customer_delivery_consents.scope | true | -',
        'customer_delivery_consents.tenant_id | true | -',
        'customer_delivery_consents.withdraws_id | false | -',
        'customer_format_needs.action | true | -',
        'customer_format_needs.customer_id | true | -',
        'customer_format_needs.effective_date | true | -',
        'customer_format_needs.id | true | -',
        'customer_format_needs.need | true | -',
        'customer_format_needs.reason | true | -',
        'customer_format_needs.recorded_at | true | -',
        'customer_format_needs.recorded_by | true | -',
        'customer_format_needs.tenant_id | true | -',
        'customer_program_enrollment_events.notice_communication_id | false | -',
        'customers.billing_delivery_method | true | -',
        'customers.preferred_language | false | -',
        'dunning_events.communication_id | false | -',
        'notice_template_variants.body_text | false | -',
        'notice_template_variants.content_ref | false | -',
        'notice_template_variants.content_sha256 | false | -',
        'notice_template_variants.created_at | true | -',
        'notice_template_variants.format | true | -',
        'notice_template_variants.id | true | -',
        'notice_template_variants.language | true | -',
        'notice_template_variants.tenant_id | true | -',
        'notice_template_variants.version_id | true | -',
        'notice_template_versions.approved_at | false | -',
        'notice_template_versions.approved_by | false | -',
        'notice_template_versions.contents | true | -',
        'notice_template_versions.created_at | true | -',
        'notice_template_versions.effective_end | false | -',
        'notice_template_versions.effective_start | true | -',
        'notice_template_versions.id | true | -',
        'notice_template_versions.status | true | -',
        'notice_template_versions.template_id | true | -',
        'notice_template_versions.tenant_id | true | -',
        'notice_template_versions.version_number | true | -',
        'notice_templates.answers_rule_ref | false | -',
        'notice_templates.created_at | true | -',
        'notice_templates.created_by | false | -',
        'notice_templates.id | true | -',
        'notice_templates.kind | true | -',
        'notice_templates.template_key | true | -',
        'notice_templates.tenant_id | true | -',
        'notice_templates.title | true | -',
        'service_order_field_visits.final_reading_id | false | -',
        'service_order_field_visits.notice_left_communication_id | false | -'
    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['notice_templates', 'notice_template_versions', 'notice_template_variants', 'communications', 'communication_events', 'customer_format_needs', 'customer_delivery_consents'];
    c_newtabs CONSTANT text[] := c_tabset;
    c_oldcols CONSTANT text[] := ARRAY['dunning_events.communication_id', 'service_order_field_visits.notice_left_communication_id', 'service_order_field_visits.final_reading_id', 'customer_program_enrollment_events.notice_communication_id', 'customers.billing_delivery_method', 'customers.preferred_language'];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX communications_customer_idx ON public.communications USING btree (customer_id, sent_at)',
        'CREATE INDEX communications_invoice_idx ON public.communications USING btree (invoice_id) WHERE (invoice_id IS NOT NULL)',
        'CREATE INDEX communications_tenant_kind_idx ON public.communications USING btree (tenant_id, kind, sent_at)',
        'CREATE INDEX customer_delivery_consents_customer_idx ON public.customer_delivery_consents USING btree (customer_id, channel)',
        'CREATE UNIQUE INDEX communications_id_tenant_key ON public.communications USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX communications_pkey ON public.communications USING btree (id)',
        'CREATE UNIQUE INDEX customer_delivery_consents_one_withdrawal ON public.customer_delivery_consents USING btree (withdraws_id) WHERE (withdraws_id IS NOT NULL)',
        'CREATE UNIQUE INDEX customer_delivery_consents_pkey ON public.customer_delivery_consents USING btree (id)',
        'CREATE UNIQUE INDEX customer_program_enrollment_events_one_per_notice ON public.customer_program_enrollment_events USING btree (notice_communication_id) WHERE (notice_communication_id IS NOT NULL)',
        'CREATE UNIQUE INDEX dunning_events_one_per_communication ON public.dunning_events USING btree (communication_id) WHERE (communication_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_per_notice_left ON public.service_order_field_visits USING btree (notice_left_communication_id) WHERE (notice_left_communication_id IS NOT NULL)'
    ]::text[];
BEGIN
    -- Every trigger on the seven new tables, exactly, and every -34 trigger on an older table, with its enabled mode.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
           FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
          WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
         EXCEPT SELECT unnest(c_triggers))
        UNION ALL
        (SELECT unnest(c_triggers)
         EXCEPT SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text
                  FROM pg_catalog.pg_trigger t WHERE NOT t.tgisinternal)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 trigger is missing, changed, added or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every column of the seven new tables, and -34's columns on older
    -- tables, with its NOT NULL and column grants.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-') AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
            AND (c.relname = ANY (c_newtabs) OR c.relname || '.' || a.attname = ANY (c_oldcols))
         EXCEPT SELECT unnest(c_columns))
        UNION ALL
        (SELECT unnest(c_columns)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 column''s nullability or column grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- The indexes of communications and consents, exactly, and -34's unique
    -- indexes on older tables (r2: one step, one visit, one lapse per
    -- communication): an added unique index would let ON CONFLICT drop a
    -- row whose trigger already projected it.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT i.indexdef AS x FROM pg_catalog.pg_indexes i
          WHERE i.schemaname = 'public' AND i.tablename IN ('communications', 'customer_delivery_consents')
         EXCEPT SELECT unnest(c_indexes))
        UNION ALL
        (SELECT unnest(c_indexes)
         EXCEPT SELECT i.indexdef FROM pg_catalog.pg_indexes i WHERE i.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 index is missing, changed or added:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-') AS x
           FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_policies))
        UNION ALL
        (SELECT unnest(c_policies)
         EXCEPT SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                       || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                  FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 table''s row-security policies have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r2 (Fable N10): delivery is elected, never defaulted (Kyle R-3/R-6).
    IF (SELECT pg_catalog.pg_get_expr(d.adbin, d.adrelid) FROM pg_catalog.pg_attrdef d JOIN pg_catalog.pg_attribute a ON a.attrelid = d.adrelid AND a.attnum = d.adnum
         WHERE d.adrelid = 'public.customers'::regclass AND a.attname = 'billing_delivery_method') IS DISTINCT FROM '''mail''::text' THEN
        RAISE EXCEPTION USING MESSAGE = 'customers.billing_delivery_method''s default is not ''mail'' (v5.4.2-34, Kyle R-3/R-6)', ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_communication_guard_invariants() IS
    'v5.4.2-34. Raises invalid_grant_operation (0LP01) unless, as built: every trigger on -34''s seven tables (exactly) and -34''s triggers on older tables (invoices, dunning_events, service_order_field_visits, customer_program_enrollment_events, customers, bill_messages), with their enabled mode; -34''s constraints on its tables and on older ones; the grants and row security of the seven tables; every column of the seven tables and -34''s columns on older ones (NOT NULL, column grants); the indexes of communications exactly; -34''s functions and the helpers they rest on; the seven tables'' policies.';
REVOKE ALL ON FUNCTION public.assert_communication_guard_invariants() FROM PUBLIC;
-- @@END CARRIED@@

-- @@CARRIED assert_enrollment_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_enrollment_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE TRIGGER a0_fill_enrollment_event_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION fill_enrollment_event_notice() | A',
        'CREATE TRIGGER a_enforce_enrollment_attestation BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_attestation() | A',
        'CREATE TRIGGER a_enforce_enrollment_event BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_event() | A',
        'CREATE TRIGGER a_enforce_enrollment_lifecycle BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_lifecycle() | A',
        'CREATE TRIGGER a_enforce_enrollment_not_pending_dispute BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_not_pending_dispute() | A',
        'CREATE TRIGGER a_enforce_load_window_closure_written_once BEFORE INSERT OR DELETE OR UPDATE ON public.tenant_load_window_closures FOR EACH ROW EXECUTE FUNCTION enforce_load_window_closure_written_once() | A',
        'CREATE TRIGGER a_enforce_notice_left_setting_forward BEFORE INSERT ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION enforce_notice_left_setting_forward() | A',
        'CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR DELETE OR UPDATE ON public.payment_plan_installments FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_row() | A',
        'CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR DELETE OR UPDATE ON public.payment_plan_terms FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_row() | A',
        'CREATE TRIGGER a_enforce_tenant_cutover_date BEFORE INSERT OR UPDATE OF cutover_date ON public.tenants FOR EACH ROW EXECUTE FUNCTION enforce_tenant_cutover_date() | A',
        'CREATE TRIGGER b_close_tenant_load_window BEFORE UPDATE OF cutover_date ON public.tenants FOR EACH ROW EXECUTE FUNCTION close_tenant_load_window() | A',
        'CREATE TRIGGER b_enforce_enrollment_event_append_only BEFORE DELETE OR UPDATE ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_event_append_only() | A',
        'CREATE TRIGGER b_enforce_medical_hold_type BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW WHEN ((new.program_type IS DISTINCT FROM old.program_type)) EXECUTE FUNCTION enforce_medical_hold_type() | A',
        'CREATE TRIGGER b_enforce_payment_plan_rules BEFORE INSERT OR UPDATE ON public.payment_plan_terms FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_rules() | A',
        'CREATE TRIGGER c_require_enrollment_lapse_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_enrollment_lapse_notice() | A',
        'CREATE TRIGGER d_require_payment_plan_rules BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_payment_plan_rules() | A',
        'CREATE TRIGGER enforce_enrollment_not_agency_pledge BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_not_agency_pledge() | A',
        'CREATE TRIGGER enforce_tenant_configuration_history_immutable BEFORE DELETE OR UPDATE ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION enforce_tenant_configuration_history_immutable() | A',
        'CREATE TRIGGER enforce_tenant_configuration_history_no_truncate BEFORE TRUNCATE ON public.tenant_configuration_history FOR EACH STATEMENT EXECUTE FUNCTION enforce_tenant_configuration_history_immutable() | A',
        'CREATE TRIGGER enrollment_customer_immutable BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_customer_immutable() | O',
        'CREATE TRIGGER enrollment_recompute_dnd AFTER INSERT OR DELETE OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION recompute_do_not_disconnect() | A',
        'CREATE TRIGGER enrollment_supersedes_chain BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION validate_enrollment_supersedes_chain() | O',
        'CREATE TRIGGER e_require_medical_hold_terms BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_medical_hold_terms() | A',
        'CREATE TRIGGER guard_tenant_configuration_history_source BEFORE INSERT ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION guard_tenant_configuration_history_source() | O',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_program_enrollment_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_program_enrollments FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.payment_plan_installments FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.payment_plan_terms FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.tenant_load_window_closures FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER set_updated_at BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION update_updated_at() | O',
        'CREATE TRIGGER trg_record_tenant_configuration_change AFTER INSERT OR UPDATE ON public.tenants FOR EACH ROW EXECUTE FUNCTION record_tenant_configuration_change() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'customer_program_enrollment_events customer_program_enrollment_events_breach_cause_check CHECK ((breach_cause = ANY (ARRAY[''missed_installment''::text, ''new_arrears''::text, ''late_payments''::text])))',
        'customer_program_enrollment_events customer_program_enrollment_events_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES customer_program_enrollments(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES payment_plan_installments(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_notice_communication_fkey FOREIGN KEY (notice_communication_id) REFERENCES communications(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_pkey PRIMARY KEY (id)',
        'customer_program_enrollment_events customer_program_enrollment_events_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_recorder_check CHECK (((recorded_by IS NOT NULL) OR (from_status IS NULL)))',
        'customer_program_enrollment_events customer_program_enrollment_events_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_to_status_check CHECK ((to_status = ANY (ARRAY[''pending_application''::text, ''active''::text, ''expired''::text, ''breached''::text, ''completed''::text, ''canceled''::text, ''superseded''::text])))',
        'customer_program_enrollments customer_program_enrollments_expiry_type_check CHECK ((expiry_type = ANY (ARRAY[''calendar''::text, ''event''::text])))',
        'customer_program_enrollments customer_program_enrollments_installment_agreement_fkey FOREIGN KEY (installment_agreement_id) REFERENCES customer_program_enrollments(id)',
        'customer_program_enrollments customer_program_enrollments_status_check CHECK ((status = ANY (ARRAY[''pending_application''::text, ''active''::text, ''expired''::text, ''breached''::text, ''completed''::text, ''canceled''::text, ''superseded''::text])))',
        'customer_program_enrollments customer_program_enrollments_supersedes_enrollment_id_fkey FOREIGN KEY (supersedes_enrollment_id) REFERENCES customer_program_enrollments(id)',
        'customer_program_enrollments idx_cpe_one_active_per_type EXCLUDE USING btree (tenant_id WITH =, customer_id WITH =, program_type WITH =) WHERE ((status = ''active''::text)) DEFERRABLE',
        'payment_plan_installments payment_plan_installments_amount_check CHECK (((amount > (0)::numeric) AND (amount <> ''NaN''::numeric)))',
        'payment_plan_installments payment_plan_installments_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES customer_program_enrollments(id)',
        'payment_plan_installments payment_plan_installments_number_check CHECK ((installment_number > 0))',
        'payment_plan_installments payment_plan_installments_one_number UNIQUE (enrollment_id, installment_number)',
        'payment_plan_installments payment_plan_installments_pkey PRIMARY KEY (id)',
        'payment_plan_installments payment_plan_installments_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'payment_plan_terms payment_plan_terms_covered_amount_check CHECK (((covered_amount > (0)::numeric) AND (covered_amount <> ''NaN''::numeric)))',
        'payment_plan_terms payment_plan_terms_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES customer_program_enrollments(id)',
        'payment_plan_terms payment_plan_terms_pkey PRIMARY KEY (enrollment_id)',
        'payment_plan_terms payment_plan_terms_plan_rule_fkey FOREIGN KEY (plan_rule_id) REFERENCES payment_plan_rules(id)',
        'payment_plan_terms payment_plan_terms_plan_tariff_fkey FOREIGN KEY (plan_tariff_id, tenant_id) REFERENCES payment_plan_tariffs(id, tenant_id)',
        'payment_plan_terms payment_plan_terms_rules_check CHECK (((num_nonnulls(plan_rule_id, plan_tariff_id) = 0) OR (num_nonnulls(state_code, service_type, system_kind, customer_class) = 4)))',
        'payment_plan_terms payment_plan_terms_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'tenant_load_window_closures tenant_load_window_closures_pkey PRIMARY KEY (tenant_id)',
        'tenant_load_window_closures tenant_load_window_closures_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'customer_program_enrollment_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'customer_program_enrollments | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_plan_installments | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_plan_terms | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'program_types | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'tenant_load_window_closures | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'close_tenant_load_window() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 1fe992786321ce3b9541c7ddd2dad56b',
        'enforce_enrollment_attestation() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | b24cc97c5b1cda1f0e043fe817a8f0cf',
        'enforce_enrollment_customer_immutable() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | abf7a92651dbc77991084cdeb68c4890',
        'enforce_enrollment_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | bbbb09a36efd6b0b294819a1bf2f8fee',
        'enforce_enrollment_event_append_only() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 5453116c119c1ad8720dce4e039514b0',
        'enforce_enrollment_lifecycle() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 1abfe87e3f383ea7f99e6d591c8833a3',
        'enforce_enrollment_not_agency_pledge() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | e67a818838dcf71b63104d9b3fbc3536',
        'enforce_enrollment_not_pending_dispute() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 7fe658b78d6e6c4684198f163f6c1a5a',
        'enforce_load_window_closure_written_once() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | c106533797a92cdc0574f015bba4248c',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_payment_plan_row() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 94f57db4dc0452146fdbe8e41e1816b7',
        'enforce_tenant_configuration_history_immutable() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | d34ab1fdb3ad108bd5bc970299aaa524',
        'enforce_tenant_cutover_date() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 21353602aaffe3806affd4c7303b6560',
        'enrollments_past_end(uuid,date) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 0f33ddcd1af044a5ddfca04803cecebe',
        'guard_tenant_configuration_history_source() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 443bbc86163c3e8d09b8e709c059fa35',
        'recompute_do_not_disconnect() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ca1d56c5057c24aca744cb8229d03777',
        'record_tenant_configuration_change() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | f0b833c5be9a5e73c4717bd8d766b937',
        'update_updated_at() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 5b733ab523bad442e4b10f836de9e4ba',
        'validate_enrollment_supersedes_chain() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | b5ad559c24d75ffd96ef1842da5c0d57'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'customer_program_enrollment_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'customer_program_enrollments | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'payment_plan_installments | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'payment_plan_terms | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'tenant_load_window_closures | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_columns CONSTANT text[] := ARRAY[
        -- @@COLUMNS@@
        'customer_program_enrollment_events.breach_cause | false | -',
        'customer_program_enrollment_events.effective_date | true | -',
        'customer_program_enrollment_events.enrollment_id | true | -',
        'customer_program_enrollment_events.evidence_ref | false | -',
        'customer_program_enrollment_events.from_status | false | -',
        'customer_program_enrollment_events.id | true | -',
        'customer_program_enrollment_events.installment_id | false | -',
        'customer_program_enrollment_events.is_load | true | -',
        'customer_program_enrollment_events.notice_communication_id | false | -',
        'customer_program_enrollment_events.notice_ref | false | -',
        'customer_program_enrollment_events.notice_sent_on | false | -',
        'customer_program_enrollment_events.reason | true | -',
        'customer_program_enrollment_events.recorded_at | true | -',
        'customer_program_enrollment_events.recorded_by | false | -',
        'customer_program_enrollment_events.tenant_id | true | -',
        'customer_program_enrollment_events.to_status | true | -',
        'customer_program_enrollments.customer_id | true | -',
        'customer_program_enrollments.effective_start_date | true | -',
        'customer_program_enrollments.expiry_type | true | -',
        'customer_program_enrollments.program_type | true | -',
        'customer_program_enrollments.status | true | -',
        'customer_program_enrollments.tenant_id | true | -',
        'payment_plan_installments.amount | true | -',
        'payment_plan_installments.created_at | true | -',
        'payment_plan_installments.due_date | true | -',
        'payment_plan_installments.enrollment_id | true | -',
        'payment_plan_installments.id | true | -',
        'payment_plan_installments.installment_number | true | -',
        'payment_plan_installments.tenant_id | true | -',
        'payment_plan_terms.covered_amount | true | -',
        'payment_plan_terms.created_at | true | -',
        'payment_plan_terms.current_bills_required | true | -',
        'payment_plan_terms.customer_class | false | -',
        'payment_plan_terms.enrollment_id | true | -',
        'payment_plan_terms.plan_rule_id | false | -',
        'payment_plan_terms.plan_tariff_id | false | -',
        'payment_plan_terms.rules_cited_on | false | -',
        'payment_plan_terms.service_type | false | -',
        'payment_plan_terms.state_code | false | -',
        'payment_plan_terms.system_kind | false | -',
        'payment_plan_terms.tenant_id | true | -',
        'tenant_load_window_closures.closed_at | true | -',
        'tenant_load_window_closures.go_live | true | -',
        'tenant_load_window_closures.tenant_id | true | -'
    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['customer_program_enrollments', 'customer_program_enrollment_events', 'payment_plan_terms', 'payment_plan_installments', 'tenant_load_window_closures'];
    c_newtabs CONSTANT text[] := ARRAY['customer_program_enrollment_events', 'payment_plan_terms', 'payment_plan_installments', 'tenant_load_window_closures'];
    c_gatecols CONSTANT text[] := ARRAY['tenant_id', 'customer_id', 'program_type', 'status', 'effective_start_date', 'expiry_type'];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX customer_program_enrollment_events_enrollment_idx ON public.customer_program_enrollment_events USING btree (enrollment_id, recorded_at)',
        'CREATE UNIQUE INDEX customer_program_enrollment_events_one_per_notice ON public.customer_program_enrollment_events USING btree (notice_communication_id) WHERE (notice_communication_id IS NOT NULL)',
        'CREATE UNIQUE INDEX customer_program_enrollment_events_pkey ON public.customer_program_enrollment_events USING btree (id)'
    ]::text[];
BEGIN
    -- Every trigger on the four tables, exactly, with its enabled mode.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
           FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
          WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
         EXCEPT SELECT unnest(c_triggers))
        UNION ALL
        (SELECT unnest(c_triggers)
         EXCEPT SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text
                  FROM pg_catalog.pg_trigger t WHERE NOT t.tgisinternal)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 trigger is missing, changed, added or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r2 (Codex S3, Opus S3): every column of the three new tables with its
    -- NOT NULL and column grants; any column grant on the enrollments or
    -- program_types.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-') AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
            AND (c.relname = ANY (c_newtabs)
                 OR (c.relname = 'customer_program_enrollments' AND a.attname = ANY (c_gatecols))
                 OR (c.relname IN ('customer_program_enrollments', 'program_types') AND a.attacl IS NOT NULL))
         EXCEPT SELECT unnest(c_columns))
        UNION ALL
        (SELECT unnest(c_columns)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 column''s nullability or column grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r3 (Fable N2): the events' indexes, exactly: an added unique index
    -- would let ON CONFLICT drop an event whose trigger already moved a status.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT i.indexdef AS x FROM pg_catalog.pg_indexes i
          WHERE i.schemaname = 'public' AND i.tablename = 'customer_program_enrollment_events'
         EXCEPT SELECT unnest(c_indexes))
        UNION ALL
        (SELECT unnest(c_indexes)
         EXCEPT SELECT i.indexdef FROM pg_catalog.pg_indexes i WHERE i.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 index on customer_program_enrollment_events is missing, changed or added:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-') AS x
           FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_policies))
        UNION ALL
        (SELECT unnest(c_policies)
         EXCEPT SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                       || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                  FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 table''s row-security policies have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_enrollment_guard_invariants() IS
    'v5.4.2-33. Raises invalid_grant_operation (0LP01) unless, as built: every trigger on customer_program_enrollments and -33''s three tables (exactly, ENABLE ALWAYS where so built), -33''s constraints and the two older ones its gates rely on (expiry type, renewal link), the grants and row security of the four tables and program_types, every column of the three new tables with its NOT NULL and column grants, the NOT NULL of the enrollment columns the gates read, and any column grant on the enrollments or program_types, the events'' indexes exactly, -33''s functions and the enrollment helpers they rest on, the go-live closures table, its closing trigger on tenants, the go-live history recorder and the history table''s triggers (r4: M2), and -12''s go-live rule on tenants (r5), and the four tables'' policies.';
REVOKE ALL ON FUNCTION public.assert_enrollment_guard_invariants() FROM PUBLIC;
-- @@END CARRIED@@

-- @@CARRIED assert_collections_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_collections_guard_invariants() RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE CONSTRAINT TRIGGER z_enforce_disconnect_rules_cited AFTER INSERT ON public.collections_decisions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.act = ANY (ARRAY[''notice''::text, ''disconnect_order''::text, ''disconnect_execute''::text])) AND (new.outcome = ''eligible''::text))) EXECUTE FUNCTION enforce_disconnect_rules_cited() | A',
        'CREATE CONSTRAINT TRIGGER z_enforce_late_fee_rules_cited AFTER INSERT ON public.collections_decisions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.act = ''late_fee''::text) AND (new.outcome = ''eligible''::text))) EXECUTE FUNCTION enforce_late_fee_rules_cited() | A',
        'CREATE TRIGGER a_enforce_adhoc_charge_decision BEFORE INSERT OR UPDATE OF collections_decision_id, triggered_by_invoice_id, charge_type ON public.adhoc_charges FOR EACH ROW EXECUTE FUNCTION enforce_adhoc_charge_decision() | A',
        'CREATE TRIGGER a_enforce_disconnect_order BEFORE INSERT OR UPDATE ON public.service_orders FOR EACH ROW EXECUTE FUNCTION enforce_disconnect_order() | A',
        'CREATE TRIGGER a_enforce_do_not_disconnect_projection BEFORE INSERT OR UPDATE OF do_not_disconnect ON public.customers FOR EACH ROW EXECUTE FUNCTION enforce_do_not_disconnect_projection() | A',
        'CREATE TRIGGER a_enforce_dunning_stage_projection BEFORE INSERT OR UPDATE OF dunning_stage ON public.invoices FOR EACH ROW EXECUTE FUNCTION enforce_dunning_stage_projection() | A',
        'CREATE TRIGGER a_enforce_late_fee_ledger BEFORE INSERT ON public.account_ledger FOR EACH ROW EXECUTE FUNCTION enforce_late_fee_ledger() | A',
        'CREATE TRIGGER a_enforce_late_fee_line BEFORE INSERT OR UPDATE OF charge_type, adhoc_charge_id, invoice_id, amount ON public.invoice_line_items FOR EACH ROW EXECUTE FUNCTION enforce_late_fee_line() | A',
        'CREATE TRIGGER a_enforce_meter_deployment_history BEFORE INSERT OR UPDATE ON public.meter_deployments FOR EACH ROW EXECUTE FUNCTION enforce_meter_deployment_history() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_conditions FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER b_enforce_collections_decision BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_collections_decision() | A',
        'CREATE TRIGGER b_enforce_dunning_communication BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_dunning_communication() | A',
        'CREATE TRIGGER b_enforce_dunning_event BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_dunning_event() | A',
        'CREATE TRIGGER b_enforce_field_approval BEFORE INSERT ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION enforce_field_approval() | A',
        'CREATE TRIGGER b_enforce_field_visit BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_field_visit() | A',
        'CREATE TRIGGER b_enforce_visit_notice_and_read BEFORE INSERT OR UPDATE ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_visit_notice_and_read() | A',
        'CREATE TRIGGER c_enforce_decision_after_notices BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_decision_after_notices() | A',
        'CREATE TRIGGER c_enforce_visit_notice_unused BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW WHEN ((new.outcome = ''executed''::text)) EXECUTE FUNCTION enforce_visit_notice_unused() | A',
        'CREATE TRIGGER enrollment_recompute_dnd AFTER INSERT OR DELETE OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION recompute_do_not_disconnect() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_conditions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decisions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.dunning_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.service_order_field_approvals FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.service_order_field_visits FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER z_dunning_move_stage AFTER INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION dunning_move_stage() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'adhoc_charges adhoc_charges_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'collections_conditions collections_conditions_code_check CHECK ((condition_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'collections_conditions collections_conditions_description_check CHECK ((description ~ ''[[:alnum:]]''::text))',
        'collections_conditions collections_conditions_kind_check CHECK ((kind = ANY (ARRAY[''protection''::text, ''bar''::text, ''rule''::text])))',
        'collections_conditions collections_conditions_pkey PRIMARY KEY (condition_code)',
        'collections_decisions collections_decisions_act_check CHECK ((act = ANY (ARRAY[''notice''::text, ''late_fee''::text, ''disconnect_order''::text, ''disconnect_execute''::text, ''collections_referral''::text])))',
        'collections_decisions collections_decisions_calculated_by_check CHECK ((calculated_by ~ ''[[:alnum:]]''::text))',
        'collections_decisions collections_decisions_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES users(id, tenant_id)',
        'collections_decisions collections_decisions_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'collections_decisions collections_decisions_id_tenant_customer_key UNIQUE (id, tenant_id, customer_id)',
        'collections_decisions collections_decisions_id_tenant_id_key UNIQUE (id, tenant_id)',
        'collections_decisions collections_decisions_inputs_check CHECK (((jsonb_typeof(inputs) = ''object''::text) AND (inputs_fingerprint ~ ''[[:alnum:]]''::text)))',
        'collections_decisions collections_decisions_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'collections_decisions collections_decisions_location_fkey FOREIGN KEY (location_id, tenant_id) REFERENCES service_locations(id, tenant_id)',
        'collections_decisions collections_decisions_meter_fkey FOREIGN KEY (meter_id, tenant_id) REFERENCES meters(id, tenant_id)',
        'collections_decisions collections_decisions_outcome_check CHECK ((outcome = ANY (ARRAY[''eligible''::text, ''blocked''::text, ''unevaluable''::text])))',
        'collections_decisions collections_decisions_pkey PRIMARY KEY (id)',
        'collections_decisions collections_decisions_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'collections_decisions z_enforce_disconnect_rules_cited TRIGGER DEFERRABLE INITIALLY DEFERRED',
        'collections_decisions z_enforce_late_fee_rules_cited TRIGGER DEFERRABLE INITIALLY DEFERRED',
        'dunning_events dunning_events_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'dunning_events dunning_events_invoice_id_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'service_order_field_approvals service_order_field_approvals_approved_by_fkey FOREIGN KEY (approved_by, tenant_id) REFERENCES users(id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_id_tenant_id_key UNIQUE (id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_kind_check CHECK ((kind = ANY (ARRAY[''meter_mismatch''::text, ''no_evidence''::text])))',
        'service_order_field_approvals service_order_field_approvals_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES service_orders(id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_pkey PRIMARY KEY (id)',
        'service_order_field_approvals service_order_field_approvals_reason_code_check CHECK ((reason_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'service_order_field_approvals service_order_field_approvals_visit_fkey FOREIGN KEY (visit_id, tenant_id) REFERENCES service_order_field_visits(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES users(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id) REFERENCES collections_decisions(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_final_reading_fkey FOREIGN KEY (final_reading_id) REFERENCES meter_readings(id)',
        'service_order_field_visits service_order_field_visits_id_tenant_id_key UNIQUE (id, tenant_id)',
        'service_order_field_visits service_order_field_visits_mismatch_approval_fkey FOREIGN KEY (mismatch_approval_id, tenant_id) REFERENCES service_order_field_approvals(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_no_evidence_approval_fkey FOREIGN KEY (no_evidence_approval_id, tenant_id) REFERENCES service_order_field_approvals(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_notice_left_fkey FOREIGN KEY (notice_left_communication_id) REFERENCES communications(id)',
        'service_order_field_visits service_order_field_visits_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES service_orders(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_outcome_check CHECK (((outcome = ANY (ARRAY[''executed''::text, ''aborted''::text])) AND ((outcome = ''aborted''::text) = (abort_reason IS NOT NULL)) AND ((abort_reason IS NULL) OR (abort_reason = ANY (ARRAY[''meter_mismatch''::text, ''payment_shown''::text, ''medical_evidence''::text, ''dispute_pending''::text, ''no_access''::text, ''safety''::text, ''other''::text]))) AND ((outcome = ''executed''::text) OR ((collections_decision_id IS NULL) AND (mismatch_approval_id IS NULL) AND (no_evidence_approval_id IS NULL)))))',
        'service_order_field_visits service_order_field_visits_pkey PRIMARY KEY (id)',
        'service_orders service_orders_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)'
    ]::text[];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX invoice_line_items_adhoc_charge_idx ON public.invoice_line_items USING btree (adhoc_charge_id) WHERE (adhoc_charge_id IS NOT NULL)',
        'CREATE UNIQUE INDEX adhoc_charges_one_per_decision ON public.adhoc_charges USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX dunning_events_one_per_decision ON public.dunning_events USING btree (collections_decision_id, invoice_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_executed ON public.service_order_field_visits USING btree (service_order_id) WHERE (outcome = ''executed''::text)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_per_decision ON public.service_order_field_visits USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_orders_one_per_decision ON public.service_orders USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'collections_conditions | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'collections_decisions | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'collections_record_seq | {tally=rwU/tally,tally_app=U/tally} | false | false',
        'dunning_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'service_order_field_approvals | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'service_order_field_visits | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'collections_act_check(uuid,text,uuid,uuid,uuid,date,boolean,text,timestamp with time zone) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | d5419967809482361f181503a96af31b',
        'collections_cover_blocks(uuid,text,uuid,uuid,uuid,uuid,date,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | a9e558630568708d0ad2c39d7cdc1e57',
        'collections_dunning_act(text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | d0b1c60d4468467c60f3e1267a768cb5',
        'collections_dunning_stage(text,text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | c81411c23e59e0300dc393ab1421fb3b',
        'collections_is_late_fee_charge(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 83e4d2eed15378e7c151787b95ac3d42',
        'collections_late_fee_lock(uuid,text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | c26f3b5f2061796fb3832144b299b1b1',
        'collections_late_fee_net(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 22a86bbb89007ab19a4234072a8eb0f3',
        'collections_late_fee_written_off(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 1008feb38ceec1e54001cb2fee8a9058',
        'collections_ledger_beneath_write_off(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 0d2ffafdec333b5f4afe5c88a5f3ffb5',
        'collections_live_decision(uuid,text,uuid,uuid,uuid,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 5664aca156e9333ca55bc3f1b7687092',
        'collections_subject_lock(uuid,text,uuid,uuid,uuid,uuid,text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 989726561d9a07397fcd5366645c3762',
        'collections_tenant_check(text,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 34b48e32230558f03f17bc0e9c0dd94b',
        'dunning_move_stage() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 10f3561dd34ee3cbce9cd28ea3a5372c',
        'enforce_adhoc_charge_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 0a3389337298bece0d426d406e25bff4',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_collections_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | efbcf1af725d232c5880344d5e529360',
        'enforce_disconnect_order() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 989a3f28e2be4d6b1faec6fa1751f60f',
        'enforce_do_not_disconnect_projection() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | a24841f9cbd29ed54831ad5d322a73b8',
        'enforce_dunning_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 599f71ad2eb0f3dc1a2b957cb309e752',
        'enforce_dunning_stage_projection() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | aa535ee6ca418d9d92d23e83ea207a13',
        'enforce_field_approval() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 84da1f4fb9c30a4c995bd941b7641d58',
        'enforce_field_visit() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 03006f8bda3335ed3d492ef9839195c7',
        'enforce_late_fee_ledger() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | e53776f7d63feb6b9256592933abb117',
        'enforce_late_fee_line() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 792786c9b663d7a8375c22ef519e5101',
        'enforce_meter_deployment_history() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 34a44840ded78b0d8414d725d4194a64',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'is_invoice_issued(text) | false | i | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ae7902d156c2325132cef9149cae622f',
        'ledger_entry_remaining(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | 4bd52ff6c58d57ed77ffab4dd4e3c982',
        'ledger_tree_ids(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | 4134bdab5a0142f442fa6e358d5d0e94',
        'ledger_tree_root(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | acbde38a331aa6e2311194dd657707c3',
        'recompute_do_not_disconnect() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ca1d56c5057c24aca744cb8229d03777',
        'stamp_log_created_at() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 557d1880e43c1e30af14dbb05b16ece3'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'collections_decisions | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'dunning_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'service_order_field_approvals | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'service_order_field_visits | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_notnull CONSTANT text[] := ARRAY[
        -- @@NOTNULL@@
        'collections_conditions.condition_code',
        'collections_conditions.created_at',
        'collections_conditions.description',
        'collections_conditions.kind',
        'collections_decisions.act',
        'collections_decisions.active_conditions',
        'collections_decisions.calculated_by',
        'collections_decisions.created_at',
        'collections_decisions.customer_id',
        'collections_decisions.evaluation_date',
        'collections_decisions.id',
        'collections_decisions.inputs',
        'collections_decisions.inputs_fingerprint',
        'collections_decisions.outcome',
        'collections_decisions.tenant_id',
        'collections_decisions.unevaluable_conditions',
        'dunning_events.created_at',
        'dunning_events.customer_id',
        'dunning_events.event_date',
        'dunning_events.event_type',
        'dunning_events.id',
        'dunning_events.invoice_id',
        'dunning_events.metadata',
        'dunning_events.tenant_id',
        'dunning_events.triggered_automatically',
        'service_order_field_approvals.approved_by',
        'service_order_field_approvals.created_at',
        'service_order_field_approvals.id',
        'service_order_field_approvals.kind',
        'service_order_field_approvals.reason_code',
        'service_order_field_approvals.service_order_id',
        'service_order_field_approvals.tenant_id',
        'service_order_field_visits.arrived_at',
        'service_order_field_visits.created_at',
        'service_order_field_visits.evidence_refs',
        'service_order_field_visits.id',
        'service_order_field_visits.matched',
        'service_order_field_visits.outcome',
        'service_order_field_visits.service_order_id',
        'service_order_field_visits.tenant_id',
        'service_orders.created_at'
    ]::text[];
    c_col_acls CONSTANT text[] := ARRAY[
        -- @@COLACLS@@

    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['collections_conditions', 'collections_decisions', 'service_order_field_visits', 'service_order_field_approvals', 'dunning_events'];
BEGIN
    -- Triggers: each as built, with its enabled mode (A for -26's own).
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_triggers) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                        WHERE NOT t.tgisinternal AND pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 trigger is missing, changed, or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r4 (Opus S3): on the new tables and dunning_events, no other trigger.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
          FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
         WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
        EXCEPT SELECT unnest(c_triggers)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a trigger was added to a v5.4.2-26 table:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_indexes) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_indexes x
                         JOIN pg_catalog.pg_class i ON i.relname = x.indexname AND i.relnamespace = 'public'::regnamespace
                         JOIN pg_catalog.pg_index n ON n.indexrelid = i.oid
                        WHERE x.schemaname = 'public' AND n.indisvalid AND x.indexdef = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 index is missing, changed or not valid:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r3 (Codex S3): the new tables' policies, exactly, and no other.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-') AS x
           FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_policies))
        UNION ALL
        (SELECT unnest(c_policies)
         EXCEPT SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                       || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                  FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s row-security policies have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every NOT NULL column of the new tables and dunning_events, and
    -- service_orders.created_at (r4), still NOT NULL (one way: a column made
    -- NOT NULL later is not refused).
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_notnull) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                        WHERE a.attrelid = pg_catalog.to_regclass('public.' || split_part(d, '.', 1)) AND a.attname = split_part(d, '.', 2)
                          AND a.attnotnull AND NOT a.attisdropped);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 column has lost NOT NULL:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Column grants on the new tables and dunning_events, exactly, and no other.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || a.attacl::text AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
            AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL
         EXCEPT SELECT unnest(c_col_acls))
        UNION ALL
        (SELECT unnest(c_col_acls)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || a.attacl::text
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s column grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_collections_guard_invariants() IS
    'v5.4.2-26 (r2-r4). Raises invalid_grant_operation (0LP01) unless, as built: every -26 trigger, dunning_events'' (on which the stage rests) and meter_deployments'' history guard (on which a removed meter''s rule rests), with its enabled mode — and on the new tables and dunning_events no other trigger; every -26 constraint and unique index, valid; the grants and row security of the four new tables, the record sequence and dunning_events; the body, security, volatility, strictness, settings and grants of every -26 function and of the earlier helpers its guards rest on (stamp_log_created_at, enforce_append_only, enforce_no_hard_delete, is_invoice_issued, recompute_do_not_disconnect, enforce_meter_deployment_history, ledger_entry_remaining, ledger_tree_ids, ledger_tree_root; r4: no other patch''s invariant pins them); exactly, the policies and column grants of the new tables and dunning_events; and their NOT NULL columns and service_orders.created_at still NOT NULL (one way). It reads catalogue state only. The lists are the catalogue''s own text (tests/v5.4.2-26/fill-manifest.py).';
REVOKE ALL ON FUNCTION public.assert_collections_guard_invariants() FROM PUBLIC;
-- @@END CARRIED@@


DO $$ BEGIN
    PERFORM public.assert_disconnect_guard_invariants();
    PERFORM public.assert_lateness_guard_invariants();
    PERFORM public.assert_communication_guard_invariants();
    PERFORM public.assert_enrollment_guard_invariants();
    PERFORM public.assert_collections_guard_invariants();
    PERFORM public.assert_suspense_pledge_guard_invariants();
    PERFORM public.assert_dispute_guard_invariants();
    PERFORM public.assert_shortfall_guard_invariants();
    PERFORM public.assert_cash_guard_invariants();
    PERFORM public.assert_periods_guard_invariants();
    PERFORM public.assert_seal_role_invariants();
    PERFORM public.assert_core_role_invariants();
    PERFORM public.assert_tenant_isolation_invariants();
    PERFORM public.assert_rule_table_invariants();
    PERFORM public.assert_no_hard_delete_invariants();
    PERFORM public.assert_wave1_guard_invariants();
END $$;

-- ============================================================================
-- END PATCH v5.4.2-37
-- ============================================================================

COMMIT;
\endif
