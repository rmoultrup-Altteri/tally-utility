-- ============================================================================
-- PATCH v5.4.2-35 — what lateness costs (collections rules, wave 7, first of two)
-- Draft r6, 2026-12-24. Money stream.
--
-- Authority: Ryan 2026-12-23 ("go with requiring the notice, start designing
-- the first patch"; "go with the issue day"; "refuse it, with the setup
-- exception"; "go with no late fee"), 2026-12-24 ("fix it first": a bill first sent after a
-- senior asked is a later bill), 2026-11-22 (a full-amount fee
-- says once or monthly), 2026-11-25 (stated before go-live). Kyle R-11, K-07,
-- 2026-11-03 answer 3, 2026-11-05 answers 1-5, 18, 19; D8-1.
-- Spec: application/collections-rules-build-2026-12-23/source-inventory.md;
-- design: application/collections-rules-build-2026-12-23/v5.4.2-35-design.md.
--
-- What it does
--   F  Three rule families on the rule-terms convention (-17), each a law table
--      and a tariff table keyed by one customer-class vocabulary
--      (collections_customer_classes): when a bill is due (payment_due_*),
--      what a late payment costs (late_fee_*), what breaks a payment plan and
--      what it may cost (payment_plan_*). A tariff looser than the law is
--      refused. Seventeen Texas gas law rows, from law/<area>/<area>_rules.yaml.
--   R1 The utility's calendar: utility_calendar_weeks (a dated weekly pattern)
--      and utility_calendar_days (single days that differ), business days and
--      staffed days apart; add-only, a correction names the entry it corrects;
--      read as known at an instant by utility_day_open() and
--      utility_next_business_day(). No week entered: the reader raises.
--   R2 The delay a customer of 60 or more may ask for (Util. Code ch. 182):
--      due_date_delay_requests and due_date_delay_events (proof accepted, ended).
--   R3 invoice_due_date_as_of(bill, recorded_at): the date that counts. The
--      printed due date is never rewritten.
--   R4 collections_decision_rules: the rules a decision read. At commit, an
--      eligible late-fee decision cites, for each service on its bill, one law
--      row and one tariff row, in force on the day the bill was first issued
--      (the original's invoice_date, through every correction). At least one
--      service can carry the fee: its tariff charges one, was on record before
--      that bill went out (or was recorded while the utility was being set up),
--      and is no looser than the law cited.
--   R5 payment_plan_terms gains its plan law and plan tariff row. A plan is
--      activated only with both (a history load, with both or neither); what it
--      cites is in force on its first day or the day it was cited, whichever is
--      later, no looser than its law, and never held for a day to come.
--   R6 -34's version-guard comment, reissued (DECISION-LOG 2026-12-22).
--
-- Refusals this patch raises name their requirement in brackets: R1a no week
--   covers the day as known then (P0002); R1c an entry for a day already
--   entered names the live one; R1d no business day in a year (P0002); R2a the
--   two attested conditions; R2b the bill, issued, at that premise, of that
--   service and state; R2c no delay in the law on the day asked; R2d the order
--   of events; R2e what was seen, or why it ended; R2f the request is this
--   utility's; R2g no future date, no
--   request before its bill went out; R3a no such bill (P0002); R4a-R4k the
--   citations; R5a-R5e the plan's rows; F2a, F2b the late-fee document.
--
-- Not done here (the core's): any amount or date worked out from a rule;
--   whether a program exempts this customer; the class named being the
--   customer's (as -25); refusing go-live without a calendar and rule rows.
--
-- Limits
--   L1. Days are UTC dates in the database (-26 R1); the core applies local days.
--   L2. A fee's sum is never checked, only which rule it cites.
--   L3. Every service with its own lines on a bill needs its law and tariff
--       row before the bill can carry a late fee. Only Texas gas has law rows
--       today: a gas-and-water bill waits for the water rows. So does a payment
--       plan for any other service: one brought over cites no rule, and a new
--       one is not activated.
--   L4. On a bill of several services, a fee needs one service that can carry
--       it. A service whose tariff charges nothing, breaks its law or was
--       recorded too late is set aside, not refused, and the database does not
--       say which: the core works it out and takes no fee on that service
--       (AC-70); nor does it ask whether the service that can carry the fee
--       owes anything. Where a law lowers the fee and the utility records its own
--       late, the bills sent in between take none (Ryan 2026-12-23, r3).
--   L5. A bill issued while the due-date law row is being closed is not seen by
--       the close (no lock on issue): with no row in its place the reader finds
--       no law for that bill and raises; with a successor row it answers by the
--       successor, a delay or none. A voided bill holds no row open, so a read
--       of one after a close may raise.
--   L6. A delay asked for too late for one bill still reaches that bill's
--       later correction, whose own 25 days have not run. A standing request
--       that names a correction counts from the original's day, so it reaches
--       bills issued between the two. A second correction issued after the end
--       of a delay, of an original older than the bill named, has none. A bill
--       already sent when the one named went out is not a later bill, though it
--       be dated later (where the one named was entered late, its own date
--       stands for the day it went out). A bill
--       dated before the one named is a later bill only if it first went out
--       after the customer asked: one they already had is not, and they can ask
--       on it too. "First went out" is first_issued_at, so a bill loaded as
--       history without its true sending time counts from its loading (L10).
--       A day asked is the clerk's and a sending day is UTC: a bill sent the UTC
--       day after the day written counts as sent after, though the customer
--       asked later that evening. A correction whose original first went out
--       after the delay ended has none, whatever date it bears.
--   L7. How parent and child bills are built is not yet defined. A delay moves
--       the date of the bill it was asked on, never a consolidated parent's. A
--       parent's fee is judged on the child bills issued when it is decided:
--       one issued later is not looked at again. A cited service and state are
--       each found among the parent and its children, not on one bill together.
--   L8. An entry is stamped when its transaction begins and seen when it
--       commits, so a read "as known at" an instant a few seconds old can change
--       once a writer then in flight commits; and the owner may load history.
--       The date worked out is the record: store it, never re-derive it (AC-70).
--       The same few seconds bound "on record before the bill went out" (R4j).
--   L9. An investor-owned or cooperative system can set no late fee for
--       residential or small commercial customers until 16 TAC 7.45(4)(B) (a
--       5% prompt-payment discount) is read: a ceiling or not (with Kyle). Nor
--       can it record that it charges none; it simply has no tariff row. The
--       class a decision names is the core's word (as -25), here too.
--   L10. A bill's first_issued_at is written once, except by a superuser, who
--       may correct it when loading history (-10). R4j and the delay rest on
--       it, so such a correction after go-live can bring a bill under a later
--       fee. No application role can make it.
--   L11. A utility with no go-live day is being set up, for good: R4j then lets
--       every fee through. The core refuses to bill for one without a go-live
--       day (AC-70). A go-live that has passed closes the setup though it is
--       moved later: move it before it passes.
--
-- Tests. battery-35 (tests/v5.4.2-35), terms-35.py, races/lateness-35.sh,
--   mutations-35.py. Invariant lists: tests/v5.4.2-35/fill-manifest.py.
--
-- PRECONDITION. v5.4.2-34 applied. Applied by a superuser, under READ
--   COMMITTED. A second run finds late_fee_rules and skips the whole patch.
-- ============================================================================

SELECT to_regclass('public.late_fee_rules') IS NOT NULL AS already \gset
\if :already
DO $$ BEGIN RAISE NOTICE 'v5.4.2-35: already applied (late_fee_rules exists); nothing to do'; END $$;
\else
BEGIN;

DO $$
BEGIN
    IF pg_catalog.to_regclass('public.communications') IS NULL THEN
        RAISE EXCEPTION USING MESSAGE = 'v5.4.2-35 needs v5.4.2-34 (communications does not exist)', ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
END $$;


-- ----------------------------------------------------------------------------
-- 1. The customer classes, one vocabulary for the three families
-- ----------------------------------------------------------------------------
CREATE TABLE public.collections_customer_classes (
    state_code   text NOT NULL,
    service_type text NOT NULL,
    class_code   text NOT NULL,
    description  text NOT NULL,
    source_note  text NOT NULL,
    CONSTRAINT collections_customer_classes_pkey PRIMARY KEY (state_code, service_type, class_code),
    CONSTRAINT collections_customer_classes_class_code_check CHECK (class_code ~ '^[a-z][a-z0-9_]*$'),
    CONSTRAINT collections_customer_classes_source_note_check CHECK (source_note ~ '[[:alnum:]]')
);
INSERT INTO public.collections_customer_classes (state_code, service_type, class_code, description, source_note) VALUES
    ('TX', 'gas', 'residential', 'A residential customer', '16 TAC 7.45, opening paragraph; Tex. Util. Code 182.002(b)(1): the senior delay reaches residential customers only'),
    ('TX', 'gas', 'small_commercial', 'A small commercial customer', '16 TAC 7.45, opening paragraph: the section protects residential and small commercial customers'),
    ('TX', 'gas', 'governmental', 'A governmental payer', 'Tex. Gov''t Code ch. 2251: interest on a late public payment. No law row in any family until its reach is read'),
    ('TX', 'gas', 'other', 'Every other customer: large commercial and industrial', '16 TAC 7.45, opening paragraph: outside the section''s protection');
COMMENT ON TABLE public.collections_customer_classes IS
    'v5.4.2-35. The customer classes the lateness law tells apart, per state and service: the key customer_class of the payment-due, late-fee and payment-plan rule tables. The core determines a customer''s class; a citation records it. Platform-held; never edited or deleted.';
CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_customer_classes FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only();
ALTER TABLE public.collections_customer_classes ENABLE ALWAYS TRIGGER append_only;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_customer_classes FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.collections_customer_classes ENABLE ALWAYS TRIGGER no_truncate;
REVOKE ALL ON public.collections_customer_classes FROM PUBLIC, tally_app, tally_core;
GRANT SELECT ON public.collections_customer_classes TO tally_app, tally_core;


-- ----------------------------------------------------------------------------
-- 2. The six kinds
-- ----------------------------------------------------------------------------
-- In one DO block: a kind's facets are declared in its own transaction's
-- block. The schema texts are the committed files, embedded verbatim; CI
-- compares them (lawfiles W4).
DO $kinds$
BEGIN
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('payment_due', 1, 'law', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/payment_due/payment_due.v1.schema.json",
  "title": "Payment due rule, version 1",
  "description": "What a state's law says about when a bill is due, for one customer class: the fewest days between a bill's issue and its due date, and the later due date a customer may ask for. A minimum nobody has read is written unverified, never none. The core works the dates out.",
  "oneOf": [
    {
      "$ref": "#/$defs/law"
    },
    {
      "$ref": "#/$defs/delegated"
    }
  ],
  "$defs": {
    "citation": {
      "type": "string",
      "pattern": "[A-Za-z0-9]"
    },
    "minimum_days": {
      "oneOf": [
        {
          "$ref": "#/$defs/minimum_count"
        },
        {
          "$ref": "#/$defs/minimum_none"
        },
        {
          "$ref": "#/$defs/minimum_unverified"
        }
      ]
    },
    "minimum_count": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "days",
        "citation"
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
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "minimum_none": {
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
    "minimum_unverified": {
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
          "type": "string",
          "pattern": "[A-Za-z0-9]"
        }
      }
    },
    "delay_on_request": {
      "oneOf": [
        {
          "$ref": "#/$defs/delay_until_day"
        },
        {
          "$ref": "#/$defs/delay_none"
        }
      ]
    },
    "delay_until_day": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "minimum_age",
        "until_day",
        "scopes",
        "conditions",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "until_day"
        },
        "minimum_age": {
          "type": "integer",
          "minimum": 18,
          "maximum": 120
        },
        "until_day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        },
        "scopes": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "one_bill",
              "this_and_later"
            ]
          },
          "minItems": 1,
          "maxItems": 2,
          "uniqueItems": true
        },
        "conditions": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": [
              "residential_customer",
              "occupies_entire_premises"
            ]
          },
          "maxItems": 2,
          "uniqueItems": true
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "delay_none": {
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
    "law": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "governs",
        "citation",
        "minimum_days",
        "delay_on_request"
      ],
      "properties": {
        "governs": {
          "type": "string",
          "const": "law"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "minimum_days": {
          "$ref": "#/$defs/minimum_days"
        },
        "delay_on_request": {
          "$ref": "#/$defs/delay_on_request"
        }
      }
    },
    "delegated": {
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
          "type": "string",
          "pattern": "[A-Za-z0-9]"
        }
      }
    }
  }
}$schema$::jsonb, DATE '2026-12-23',
            'When a bill is due: the fewest days from issue to due date, and the later due date a customer may ask for, for one customer class',
            'law/payment_due/payment_due.v1.schema.json');
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('payment_due_tariff', 1, 'tariff', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/payment_due/payment_due_tariff.v1.schema.json",
  "title": "Payment due tariff, version 1",
  "description": "When a utility's own tariff makes a bill due, for one customer class: a number of days after issue, or a day of the month at least that many days after issue; and whether a due date on a day the utility is closed moves to its next business day.",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "citation",
    "due",
    "roll"
  ],
  "properties": {
    "citation": {
      "$ref": "#/$defs/citation"
    },
    "due": {
      "$ref": "#/$defs/due"
    },
    "roll": {
      "type": "string",
      "enum": [
        "none",
        "next_business_day"
      ]
    }
  },
  "$defs": {
    "citation": {
      "type": "string",
      "pattern": "[A-Za-z0-9]"
    },
    "due": {
      "oneOf": [
        {
          "$ref": "#/$defs/due_days_after_issue"
        },
        {
          "$ref": "#/$defs/due_day_of_month"
        }
      ]
    },
    "due_days_after_issue": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "days"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "days_after_issue"
        },
        "days": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        }
      }
    },
    "due_day_of_month": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "day",
        "at_least_days"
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
        "at_least_days": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        }
      }
    }
  }
}$schema$::jsonb, DATE '2026-12-23',
            'Payment-due tariff: when the utility''s own tariff makes a bill due, and whether that date moves off a closed day — never sooner than the law allows',
            'law/payment_due/payment_due_tariff.v1.schema.json');
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('late_fee', 1, 'law', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/late_fee/late_fee.v1.schema.json",
  "title": "Late fee rule, version 1",
  "description": "What a state's law says about charging for late payment, for one customer class: the most that may be charged, whether a balance may be charged only once, and the assistance programs whose customers may not be charged.",
  "oneOf": [
    {
      "$ref": "#/$defs/law"
    },
    {
      "$ref": "#/$defs/delegated"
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
    "cap": {
      "oneOf": [
        {
          "$ref": "#/$defs/cap_monthly"
        },
        {
          "$ref": "#/$defs/cap_one_time"
        },
        {
          "$ref": "#/$defs/cap_not_allowed"
        },
        {
          "$ref": "#/$defs/cap_none"
        }
      ]
    },
    "cap_monthly": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "percent_per_month",
        "percent_per_year",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "monthly"
        },
        "percent_per_month": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 100
        },
        "percent_per_year": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 1200
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "cap_one_time": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "percent",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "one_time"
        },
        "percent": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 100
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "cap_not_allowed": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "not_allowed"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "cap_none": {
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
    "once_per_balance": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "required",
        "citation"
      ],
      "properties": {
        "required": {
          "type": "boolean"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "exempt_programs": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "codes",
        "citation"
      ],
      "properties": {
        "codes": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/code"
          },
          "maxItems": 64
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "law": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "governs",
        "citation",
        "cap",
        "once_per_balance",
        "exempt_programs"
      ],
      "properties": {
        "governs": {
          "type": "string",
          "const": "law"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "cap": {
          "$ref": "#/$defs/cap"
        },
        "once_per_balance": {
          "$ref": "#/$defs/once_per_balance"
        },
        "exempt_programs": {
          "$ref": "#/$defs/exempt_programs"
        }
      }
    },
    "delegated": {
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
          "type": "string",
          "pattern": "[A-Za-z0-9]"
        }
      }
    }
  }
}$schema$::jsonb, DATE '2026-12-23',
            'What a state''s law lets a utility charge for late payment: the cap, whether a balance is charged once, the exempt programs',
            'law/late_fee/late_fee.v1.schema.json');
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('late_fee_tariff', 1, 'tariff', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/late_fee/late_fee_tariff.v1.schema.json",
  "title": "Late fee tariff, version 1",
  "description": "What a utility's own tariff charges for late payment, for one customer class, or that it charges nothing: how much, on what, when it attaches, and the programs it exempts. Earlier penalties are never part of what the fee is taken on.",
  "oneOf": [
    {
      "$ref": "#/$defs/fee_charged"
    },
    {
      "$ref": "#/$defs/fee_none"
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
    "fee_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "citation",
        "charged"
      ],
      "properties": {
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "charged": {
          "type": "string",
          "const": "none"
        }
      }
    },
    "fee_charged": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "citation",
        "charged",
        "type",
        "amount",
        "base",
        "attaches",
        "exempt_programs"
      ],
      "properties": {
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "charged": {
          "type": "string",
          "const": "yes"
        },
        "type": {
          "type": "string",
          "enum": [
            "forfeited_discount",
            "penalty"
          ]
        },
        "amount": {
          "$ref": "#/$defs/amount"
        },
        "base": {
          "$ref": "#/$defs/base"
        },
        "attaches": {
          "$ref": "#/$defs/attaches"
        },
        "exempt_programs": {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "codes"
          ],
          "properties": {
            "codes": {
              "type": "array",
              "items": {
                "$ref": "#/$defs/code"
              },
              "maxItems": 64
            }
          }
        }
      }
    },
    "amount": {
      "oneOf": [
        {
          "$ref": "#/$defs/amount_percent"
        },
        {
          "$ref": "#/$defs/amount_flat"
        },
        {
          "$ref": "#/$defs/amount_percent_per_month"
        }
      ]
    },
    "amount_percent": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "percent"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "percent"
        },
        "percent": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 100
        }
      }
    },
    "amount_flat": {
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
    "amount_percent_per_month": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "percent"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "percent_per_month"
        },
        "percent": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 100
        }
      }
    },
    "base": {
      "oneOf": [
        {
          "$ref": "#/$defs/base_current_bill"
        },
        {
          "$ref": "#/$defs/base_full_amount_owed"
        }
      ]
    },
    "base_current_bill": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "current_bill"
        }
      }
    },
    "base_full_amount_owed": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "repeat"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "full_amount_owed"
        },
        "repeat": {
          "type": "string",
          "enum": [
            "once",
            "each_month"
          ]
        }
      }
    },
    "attaches": {
      "oneOf": [
        {
          "$ref": "#/$defs/attaches_days_after_due"
        },
        {
          "$ref": "#/$defs/attaches_day_of_month"
        }
      ]
    },
    "attaches_days_after_due": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "days"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "days_after_due"
        },
        "days": {
          "type": "integer",
          "minimum": 1,
          "maximum": 365
        }
      }
    },
    "attaches_day_of_month": {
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
    }
  }
}$schema$::jsonb, DATE '2026-12-23',
            'Late-fee tariff: how much, on what, when and once or monthly, or that no late fee is charged — never looser than the law in force',
            'law/late_fee/late_fee_tariff.v1.schema.json');
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('payment_plan', 1, 'law', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/payment_plan/payment_plan.v1.schema.json",
  "title": "Payment plan rule, version 1",
  "description": "What a state's law says about the cost of a payment plan, for one customer class: the most a one-time penalty on it may be, whether that penalty is barred when the bill was the utility's error, and whether a finance charge is allowed.",
  "oneOf": [
    {
      "$ref": "#/$defs/law"
    },
    {
      "$ref": "#/$defs/delegated"
    }
  ],
  "$defs": {
    "citation": {
      "type": "string",
      "pattern": "[A-Za-z0-9]"
    },
    "one_time_penalty": {
      "oneOf": [
        {
          "$ref": "#/$defs/penalty_percent"
        },
        {
          "$ref": "#/$defs/penalty_not_allowed"
        },
        {
          "$ref": "#/$defs/penalty_no_limit"
        }
      ]
    },
    "penalty_percent": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "percent",
        "barred_on_utility_error",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "percent"
        },
        "percent": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 100
        },
        "barred_on_utility_error": {
          "type": "boolean"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "penalty_not_allowed": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "not_allowed"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "penalty_no_limit": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "no_limit"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "finance_charge": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "citation"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "enum": [
            "not_allowed",
            "allowed"
          ]
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "law": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "governs",
        "citation",
        "one_time_penalty",
        "finance_charge"
      ],
      "properties": {
        "governs": {
          "type": "string",
          "const": "law"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "one_time_penalty": {
          "$ref": "#/$defs/one_time_penalty"
        },
        "finance_charge": {
          "$ref": "#/$defs/finance_charge"
        }
      }
    },
    "delegated": {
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
          "type": "string",
          "pattern": "[A-Za-z0-9]"
        }
      }
    }
  }
}$schema$::jsonb, DATE '2026-12-23',
            'What a state''s law lets a payment plan cost: its one-time penalty and any finance charge',
            'law/payment_plan/payment_plan.v1.schema.json');
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('payment_plan_tariff', 1, 'tariff', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/payment_plan/payment_plan_tariff.v1.schema.json",
  "title": "Payment plan tariff, version 1",
  "description": "A utility's own payment-plan policy, for one customer class: what breaks a plan, the days of grace before a break is recorded, whether the whole balance then falls due, and a one-time penalty.",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "citation",
    "breach",
    "grace_days",
    "on_breach",
    "one_time_penalty"
  ],
  "properties": {
    "citation": {
      "$ref": "#/$defs/citation"
    },
    "breach": {
      "$ref": "#/$defs/breach"
    },
    "grace_days": {
      "type": "integer",
      "minimum": 0,
      "maximum": 365
    },
    "on_breach": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "full_balance_due"
      ],
      "properties": {
        "full_balance_due": {
          "type": "boolean"
        }
      }
    },
    "one_time_penalty": {
      "$ref": "#/$defs/one_time_penalty"
    }
  },
  "$defs": {
    "citation": {
      "type": "string",
      "pattern": "[A-Za-z0-9]"
    },
    "breach": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "missed_installments",
        "new_arrears",
        "late_current_bills"
      ],
      "properties": {
        "missed_installments": {
          "type": "integer",
          "minimum": 1,
          "maximum": 120
        },
        "new_arrears": {
          "$ref": "#/$defs/new_arrears"
        },
        "late_current_bills": {
          "$ref": "#/$defs/late_current_bills"
        }
      }
    },
    "new_arrears": {
      "oneOf": [
        {
          "$ref": "#/$defs/arrears_any"
        },
        {
          "$ref": "#/$defs/arrears_over_amount"
        },
        {
          "$ref": "#/$defs/arrears_not_a_trigger"
        }
      ]
    },
    "arrears_any": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "any"
        }
      }
    },
    "arrears_over_amount": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "amount"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "over_amount"
        },
        "amount": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 1000000
        }
      }
    },
    "arrears_not_a_trigger": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "not_a_trigger"
        }
      }
    },
    "late_current_bills": {
      "oneOf": [
        {
          "$ref": "#/$defs/late_bills_count"
        },
        {
          "$ref": "#/$defs/late_bills_not_a_trigger"
        }
      ]
    },
    "late_bills_count": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "count",
        "months"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "count"
        },
        "count": {
          "type": "integer",
          "minimum": 1,
          "maximum": 120
        },
        "months": {
          "type": "integer",
          "minimum": 1,
          "maximum": 120
        }
      }
    },
    "late_bills_not_a_trigger": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "not_a_trigger"
        }
      }
    },
    "one_time_penalty": {
      "oneOf": [
        {
          "$ref": "#/$defs/penalty_percent"
        },
        {
          "$ref": "#/$defs/penalty_none"
        }
      ]
    },
    "penalty_percent": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "kind",
        "percent"
      ],
      "properties": {
        "kind": {
          "type": "string",
          "const": "percent"
        },
        "percent": {
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 100
        }
      }
    },
    "penalty_none": {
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
    }
  }
}$schema$::jsonb, DATE '2026-12-23',
            'Payment-plan tariff: what breaks a plan, its grace, what a break does, and a one-time penalty — never over the law''s',
            'law/payment_plan/payment_plan_tariff.v1.schema.json');
    INSERT INTO public.rule_term_facets (terms_kind, terms_version, facet_name, facet_type, json_path, vocabulary_table, vocabulary_column, vocabulary_scope, description) VALUES
        ('late_fee', 1, 'exempt_program_codes', 'text[]', '$.exempt_programs.codes[*]', 'public.program_types', 'code', NULL,
         'The assistance programs whose customers the law does not let be charged: each a program_types row. Empty when it names none.'),
        ('late_fee_tariff', 1, 'exempt_program_codes', 'text[]', '$.exempt_programs.codes[*]', 'public.program_types', 'code', NULL,
         'The assistance programs whose customers the utility does not charge: each a program_types row. Empty when it names none.');
END
$kinds$;


-- ----------------------------------------------------------------------------
-- 3. The law and tariff tables
-- ----------------------------------------------------------------------------
CREATE TABLE public.payment_due_rules (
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
    CONSTRAINT payment_due_rules_pkey PRIMARY KEY (id),
    CONSTRAINT payment_due_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class)
        REFERENCES public.collections_customer_classes (state_code, service_type, class_code)
);
COMMENT ON TABLE public.payment_due_rules IS
    'v5.4.2-35 (F1), on the rule-terms convention. What a state''s law says about when a bill is due, per (state, service, owner types, system kinds, jurisdiction, customer class, dates): one law row of the kind payment_due, platform-held, never edited; the one change is a stamped close above the close floor. minimum_days is a count, none, or unverified (nobody has read whether a minimum binds: no tariff can be written under it). delay_on_request is the later due date a customer of 60 or more may ask for (Util. Code ch. 182), read by invoice_due_date_as_of. No row is unknown law, never permission. Seeded from law/payment_due/payment_due_rules.yaml.';

CREATE TABLE public.payment_due_tariffs (
    id                      uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id               uuid NOT NULL,
    state_code              text NOT NULL,
    service_type            text NOT NULL,
    system_kind             text NOT NULL,
    customer_class          text NOT NULL,
    effective_from          date NOT NULL,
    effective_to            date,
    tariff_reference        text NOT NULL,
    terms_kind              text NOT NULL,
    terms_version           integer NOT NULL,
    terms_source            text NOT NULL,
    terms                   jsonb NOT NULL,
    created_at              timestamp with time zone DEFAULT now() NOT NULL,
    recorded_txid           bigint,
    created_by              uuid,
    closed_at               timestamp with time zone,
    closed_by               uuid,
    CONSTRAINT payment_due_tariffs_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE public.payment_due_tariffs IS
    'v5.4.2-35 (F1; K-07), on the rule-terms convention. When the utility''s own tariff makes a bill due, per (tenant, state, service, system, customer class, dates). Refused where a bill would fall due sooner than the law allows. The core works out the date when it prints the bill, rolling it with utility_next_business_day where the row says so. No row: the utility has not said, and no default is assumed.';

CREATE TABLE public.late_fee_rules (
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
    effective_from          date NOT NULL,
    effective_to            date,
    source_note             text NOT NULL,
    terms_kind              text NOT NULL,
    terms_version           integer NOT NULL,
    terms_source            text NOT NULL,
    terms                   jsonb NOT NULL,
    exempt_program_codes    text[] NOT NULL,
    created_at              timestamp with time zone DEFAULT now() NOT NULL,
    recorded_txid           bigint,
    closed_at               timestamp with time zone,
    closed_by               text,
    CONSTRAINT late_fee_rules_pkey PRIMARY KEY (id),
    CONSTRAINT late_fee_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class)
        REFERENCES public.collections_customer_classes (state_code, service_type, class_code)
);
COMMENT ON TABLE public.late_fee_rules IS
    'v5.4.2-35 (F2), on the rule-terms convention. What a state''s law lets a utility charge for late payment, per (state, service, owner types, system kinds, jurisdiction, customer class, dates): one law row of the kind late_fee, platform-held, never edited; the one change is a stamped close above the close floor (the latest governing date of a decision citing it). In Texas gas every row leaves the charge to the utility. No row is unknown law, never permission. Seeded from law/late_fee/late_fee_rules.yaml.';

CREATE TABLE public.late_fee_tariffs (
    id                      uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id               uuid NOT NULL,
    state_code              text NOT NULL,
    service_type            text NOT NULL,
    system_kind             text NOT NULL,
    customer_class          text NOT NULL,
    effective_from          date NOT NULL,
    effective_to            date,
    tariff_reference        text NOT NULL,
    terms_kind              text NOT NULL,
    terms_version           integer NOT NULL,
    terms_source            text NOT NULL,
    terms                   jsonb NOT NULL,
    exempt_program_codes    text[] NOT NULL,
    created_at              timestamp with time zone DEFAULT now() NOT NULL,
    recorded_txid           bigint,
    created_by              uuid,
    closed_at               timestamp with time zone,
    closed_by               uuid,
    CONSTRAINT late_fee_tariffs_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE public.late_fee_tariffs IS
    'v5.4.2-35 (F2; K-07; Kyle 2026-11-03 answer 3, 2026-11-05), on the rule-terms convention. What the utility charges for late payment, per (tenant, state, service, system, customer class, dates), or that it charges none (charged: none is a statement; no row is silence, and no fee). Measured against late_fee_rules when written: never looser. The core works out the fee: which charges count is each charge''s in_late_penalty_base (-30), earlier penalties never do, and the total is rounded once. An eligible late-fee decision cites the row in force when its bill was first issued (collections_decision_rules).';

CREATE TABLE public.payment_plan_rules (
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
    CONSTRAINT payment_plan_rules_pkey PRIMARY KEY (id),
    CONSTRAINT payment_plan_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class)
        REFERENCES public.collections_customer_classes (state_code, service_type, class_code)
);
COMMENT ON TABLE public.payment_plan_rules IS
    'v5.4.2-35 (F3), on the rule-terms convention. What a state''s law lets a payment plan cost, per (state, service, owner types, system kinds, jurisdiction, customer class, dates): the one-time penalty, whether it is barred on a bill the utility got wrong, and whether a finance charge is allowed. Platform-held, never edited; the one change is a stamped close above the close floor (the latest first day of a plan citing it). Seeded from law/payment_plan/payment_plan_rules.yaml.';

CREATE TABLE public.payment_plan_tariffs (
    id                      uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id               uuid NOT NULL,
    state_code              text NOT NULL,
    service_type            text NOT NULL,
    system_kind             text NOT NULL,
    customer_class          text NOT NULL,
    effective_from          date NOT NULL,
    effective_to            date,
    tariff_reference        text NOT NULL,
    terms_kind              text NOT NULL,
    terms_version           integer NOT NULL,
    terms_source            text NOT NULL,
    terms                   jsonb NOT NULL,
    created_at              timestamp with time zone DEFAULT now() NOT NULL,
    recorded_txid           bigint,
    created_by              uuid,
    closed_at               timestamp with time zone,
    closed_by               uuid,
    CONSTRAINT payment_plan_tariffs_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE public.payment_plan_tariffs IS
    'v5.4.2-35 (F3; D8-1), on the rule-terms convention. The utility''s payment-plan policy, per (tenant, state, service, system, customer class, dates): what breaks a plan, the days of grace, whether the whole balance then falls due, and a one-time penalty. The core records a break only once the grace has run, so a payment inside it leaves none to undo. A plan keeps the row it was made under (payment_plan_terms.plan_tariff_id).';

-- The document and class checks shared by the three law tables, and by the
-- three tariff tables. The table is named from the document's kind.
CREATE OR REPLACE FUNCTION public.lateness_terms_check(p_what text, p_doc jsonb) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
BEGIN
    SELECT string_agg(c, ', ' ORDER BY c) INTO v_bad
      FROM (SELECT c FROM jsonb_array_elements_text(coalesce(p_doc #> '{exempt_programs,codes}', '[]'::jsonb)) c GROUP BY c HAVING count(*) > 1) x;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: exempt_programs lists %s more than once [F2b] (v5.4.2-35)', p_what, v_bad),
            ERRCODE = 'check_violation';
    END IF;
    IF p_doc #>> '{amount,kind}' = 'percent_per_month' AND p_doc #>> '{base,repeat}' = 'once' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: a rate per month on everything owed is charged each month, yet the document says once [F2a] (v5.4.2-35)', p_what),
            ERRCODE = 'check_violation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.lateness_terms_check(text, jsonb) IS
    'v5.4.2-35 (F2). What a payment-due, late-fee or payment-plan document must satisfy beyond its schema: no exempt program named twice [F2b] (the facet would silently drop the repeat); no monthly rate on the full amount owed that is charged once [F2a]. Raises.';
REVOKE ALL ON FUNCTION public.lateness_terms_check(text, jsonb) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.lateness_terms_check(text, jsonb) TO tally_app;

CREATE OR REPLACE FUNCTION public.lateness_rule_insert_check(p_row jsonb) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.collections_customer_classes c
                    WHERE c.state_code = p_row ->> 'state_code' AND c.service_type = p_row ->> 'service_type'
                      AND c.class_code = p_row ->> 'customer_class') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s rule: customer class %s is not one of collections_customer_classes for %s %s (v5.4.2-35)',
                             p_row ->> 'terms_kind', p_row ->> 'customer_class', p_row ->> 'state_code', p_row ->> 'service_type'),
            ERRCODE = 'foreign_key_violation';
    END IF;
    PERFORM public.lateness_terms_check(format('%s rule (%s %s, %s)', p_row ->> 'terms_kind', p_row ->> 'state_code', p_row ->> 'service_type', p_row ->> 'customer_class'),
                                        p_row -> 'terms');
END;
$fn$;
COMMENT ON FUNCTION public.lateness_rule_insert_check(jsonb) IS
    'v5.4.2-35. The area predicate of payment_due_rules, late_fee_rules and payment_plan_rules (rule_tables.insert_check): the customer class is one of its state''s and service''s; the document passes lateness_terms_check. Raises.';
REVOKE ALL ON FUNCTION public.lateness_rule_insert_check(jsonb) FROM PUBLIC, tally_app, tally_core;

-- The policy's own check comes after BEFORE triggers; a guard that reads other
-- rows first would answer for a row the policy refuses. Every guard of this
-- patch asks this first, so another utility's write is refused as row security.
CREATE OR REPLACE FUNCTION public.lateness_tenant_check(p_table text, p_tenant_id uuid) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF p_tenant_id IS NOT NULL AND NOT public.is_platform_admin() AND p_tenant_id IS DISTINCT FROM public.get_user_tenant_id()
       AND NOT coalesce((SELECT r.rolsuper OR r.rolbypassrls FROM pg_catalog.pg_roles r WHERE r.rolname = current_user), false) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('new row violates row-level security policy for table "%s": a utility writes its own rows only (v5.4.2-35)', p_table),
            ERRCODE = 'insufficient_privilege';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.lateness_tenant_check(text, uuid) IS
    'v5.4.2-35. Refuses (42501, as row security would) a row of another tenant than the session''s, before a guard reads anything for it. A platform admin, a superuser and a BYPASSRLS role pass.';
REVOKE ALL ON FUNCTION public.lateness_tenant_check(text, uuid) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.lateness_tenant_check(text, uuid) TO tally_app;

CREATE OR REPLACE FUNCTION public.lateness_tariff_insert_check(p_row jsonb) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    PERFORM public.lateness_tenant_check((p_row ->> 'terms_kind') || 's', (p_row ->> 'tenant_id')::uuid);
    PERFORM public.lateness_terms_check(format('%s (%s %s, %s)', p_row ->> 'terms_kind', p_row ->> 'state_code', p_row ->> 'service_type', p_row ->> 'customer_class'),
                                        p_row -> 'terms');
END;
$fn$;
COMMENT ON FUNCTION public.lateness_tariff_insert_check(jsonb) IS
    'v5.4.2-35. The area predicate of payment_due_tariffs, late_fee_tariffs and payment_plan_tariffs (rule_tables.insert_check): the writer is the row''s own utility; the document passes lateness_terms_check. Raises.';
REVOKE ALL ON FUNCTION public.lateness_tariff_insert_check(jsonb) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.lateness_tariff_insert_check(jsonb) TO tally_app;

-- The comparators: each returns what makes the tariff looser than the law rows
-- that share its class, in order; an empty array admits it.
CREATE OR REPLACE FUNCTION public.payment_due_tariff_compare(p_tariff jsonb, p_law jsonb) RETURNS text[]
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_row  jsonb;
    v_l    jsonb;
    v_law  text;
    -- a form this comparison does not know has no number, and is refused
    v_days numeric := CASE p_tariff #>> '{terms,due,kind}' WHEN 'days_after_issue' THEN p_tariff #>> '{terms,due,days}'
                                                         WHEN 'day_of_month' THEN p_tariff #>> '{terms,due,at_least_days}' END::numeric;
    v_bad  text[] := '{}';
BEGIN
    FOR v_row IN SELECT x FROM jsonb_array_elements(p_law) x LOOP
        v_l := v_row -> 'terms';
        CONTINUE WHEN v_l ->> 'governs' IS DISTINCT FROM 'law';    -- a delegation compares nothing
        v_law := format('law row %s (%s, %s)', v_row ->> 'id', v_row ->> 'customer_class', v_l ->> 'citation');
        CASE v_l #>> '{minimum_days,kind}'
        WHEN 'none' THEN
            NULL;
        WHEN 'days' THEN
            IF v_days IS NULL OR v_days < (v_l #>> '{minimum_days,days}')::numeric THEN
                v_bad := v_bad || format('minimum_days: %s makes a bill due no sooner than %s days after issue; the tariff allows %s', v_law, v_l #>> '{minimum_days,days}', v_days);
            END IF;
        ELSE
            v_bad := v_bad || format('minimum_days: unverified in %s, so no due date can be measured against it: %s', v_law, v_l #>> '{minimum_days,note}');
        END CASE;
    END LOOP;
    RETURN v_bad;
END;
$fn$;
COMMENT ON FUNCTION public.payment_due_tariff_compare(jsonb, jsonb) IS
    'v5.4.2-35 (F1). rule_tables.compare_function of payment_due_tariffs: a due date fewer days after issue than the law''s minimum is refused (days, or at_least_days for a fixed day of the month); a minimum written unverified refuses every tariff. The delay a customer may ask for is the law''s alone and no tariff term can narrow it.';

CREATE OR REPLACE FUNCTION public.late_fee_tariff_compare(p_tariff jsonb, p_law jsonb) RETURNS text[]
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_row     jsonb;
    v_l       jsonb;
    v_t       jsonb := p_tariff -> 'terms';
    v_law     text;
    v_kind    text := p_tariff #>> '{terms,amount,kind}';
    -- a form this comparison does not know has no number, and is refused
    v_pct     numeric := CASE WHEN p_tariff #>> '{terms,amount,kind}' IN ('percent', 'percent_per_month') THEN p_tariff #>> '{terms,amount,percent}' END::numeric;
    -- charged again each month: a monthly rate, or a fee on everything owed that repeats
    v_monthly boolean := coalesce(p_tariff #>> '{terms,amount,kind}' = 'percent_per_month', false)
                      OR coalesce(p_tariff #>> '{terms,base,repeat}' = 'each_month', false);
    v_year    numeric;
    v_missing text;
    v_bad     text[] := '{}';
BEGIN
    IF v_t ->> 'charged' = 'none' THEN
        RETURN v_bad;
    END IF;
    v_year := v_pct * (CASE WHEN v_monthly THEN 12 ELSE 1 END);
    FOR v_row IN SELECT x FROM jsonb_array_elements(p_law) x LOOP
        v_l := v_row -> 'terms';
        CONTINUE WHEN v_l ->> 'governs' IS DISTINCT FROM 'law';    -- a delegation compares nothing
        v_law := format('law row %s (%s, %s)', v_row ->> 'id', v_row ->> 'customer_class', v_l ->> 'citation');
        CASE v_l #>> '{cap,kind}'
        WHEN 'none' THEN
            NULL;
        WHEN 'not_allowed' THEN
            v_bad := v_bad || format('cap: not_allowed: %s allows no late fee; the tariff charges one', v_law);
        WHEN 'one_time' THEN
            IF v_kind = 'flat' THEN
                v_bad := v_bad || format('cap: %s caps the fee at %s percent, and a flat amount cannot be ranked against a percent', v_law, v_l #>> '{cap,percent}');
            ELSIF v_monthly THEN
                v_bad := v_bad || format('cap: %s caps the fee at %s percent in all; the tariff charges again each month', v_law, v_l #>> '{cap,percent}');
            ELSIF v_pct IS NULL OR v_pct > (v_l #>> '{cap,percent}')::numeric THEN
                v_bad := v_bad || format('cap: %s caps the fee at %s percent; the tariff charges %s', v_law, v_l #>> '{cap,percent}', v_pct);
            END IF;
        WHEN 'monthly' THEN
            IF v_kind = 'flat' THEN
                v_bad := v_bad || format('cap: %s caps the fee at %s percent a month, and a flat amount cannot be ranked against a percent', v_law, v_l #>> '{cap,percent_per_month}');
            ELSE
                IF v_pct IS NULL OR v_pct > (v_l #>> '{cap,percent_per_month}')::numeric THEN
                    v_bad := v_bad || format('cap: %s caps the fee at %s percent a month; the tariff charges %s', v_law, v_l #>> '{cap,percent_per_month}', v_pct);
                END IF;
                IF v_year > (v_l #>> '{cap,percent_per_year}')::numeric THEN
                    v_bad := v_bad || format('cap: percent_per_year: %s caps a year at %s percent; the tariff comes to %s', v_law, v_l #>> '{cap,percent_per_year}', v_year);
                END IF;
            END IF;
        ELSE
            v_bad := v_bad || format('cap: %s states a cap this comparison does not know (%s)', v_law, v_l #>> '{cap,kind}');
        END CASE;
        IF v_monthly AND (v_l #> '{once_per_balance,required}') = 'true'::jsonb THEN
            v_bad := v_bad || format('once_per_balance: %s allows one fee on a balance; the tariff charges again each month', v_law);
        END IF;
        SELECT string_agg(c, ', ' ORDER BY c) INTO v_missing
          FROM jsonb_array_elements_text(v_l #> '{exempt_programs,codes}') c
         WHERE NOT coalesce((v_t #> '{exempt_programs,codes}') ? c, false);
        IF v_missing IS NOT NULL THEN
            v_bad := v_bad || format('exempt_programs: %s exempts %s; the tariff does not', v_law, v_missing);
        END IF;
    END LOOP;
    RETURN v_bad;
END;
$fn$;
COMMENT ON FUNCTION public.late_fee_tariff_compare(jsonb, jsonb) IS
    'v5.4.2-35 (F2). rule_tables.compare_function of late_fee_tariffs. A tariff that charges none is never looser. Otherwise refused: any fee where the law allows none; a percent over a one-time cap, or anything charged again each month under one; a percent over the monthly cap, or whose year (twelve months where it is charged again each month) is over the yearly one; a flat amount under any cap (it cannot be ranked against a percent); a fee charged again each month where the law allows one on a balance; a program the law exempts and the tariff does not.';

CREATE OR REPLACE FUNCTION public.payment_plan_tariff_compare(p_tariff jsonb, p_law jsonb) RETURNS text[]
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_row jsonb;
    v_l   jsonb;
    v_law text;
    -- a form this comparison does not know has no number, and is refused
    v_pct numeric := CASE WHEN p_tariff #>> '{terms,one_time_penalty,kind}' = 'percent' THEN p_tariff #>> '{terms,one_time_penalty,percent}' END::numeric;
    v_bad text[] := '{}';
BEGIN
    IF p_tariff #>> '{terms,one_time_penalty,kind}' = 'none' THEN
        RETURN v_bad;
    END IF;
    FOR v_row IN SELECT x FROM jsonb_array_elements(p_law) x LOOP
        v_l := v_row -> 'terms';
        CONTINUE WHEN v_l ->> 'governs' IS DISTINCT FROM 'law';    -- a delegation compares nothing
        v_law := format('law row %s (%s, %s)', v_row ->> 'id', v_row ->> 'customer_class', v_l ->> 'citation');
        CASE v_l #>> '{one_time_penalty,kind}'
        WHEN 'no_limit' THEN
            NULL;
        WHEN 'percent' THEN
            IF v_pct IS NULL OR v_pct > (v_l #>> '{one_time_penalty,percent}')::numeric THEN
                v_bad := v_bad || format('one_time_penalty: %s caps it at %s percent; the tariff charges %s', v_law, v_l #>> '{one_time_penalty,percent}', v_pct);
            END IF;
        ELSE
            v_bad := v_bad || format('one_time_penalty: %s allows none; the tariff charges %s percent', v_law, v_pct);
        END CASE;
    END LOOP;
    RETURN v_bad;
END;
$fn$;
COMMENT ON FUNCTION public.payment_plan_tariff_compare(jsonb, jsonb) IS
    'v5.4.2-35 (F3). rule_tables.compare_function of payment_plan_tariffs: a one-time penalty over the law''s, or any where the law allows none, is refused. What breaks a plan is the utility''s own policy; a finance charge is not a term, so no tariff can charge one; the law''s bar on a penalty for a bill the utility got wrong is applied by the core.';
REVOKE ALL ON FUNCTION public.payment_due_tariff_compare(jsonb, jsonb), public.late_fee_tariff_compare(jsonb, jsonb), public.payment_plan_tariff_compare(jsonb, jsonb)
    FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.payment_due_tariff_compare(jsonb, jsonb), public.late_fee_tariff_compare(jsonb, jsonb), public.payment_plan_tariff_compare(jsonb, jsonb) TO tally_app;


-- ----------------------------------------------------------------------------
-- 4. The utility's calendar (R1)
-- ----------------------------------------------------------------------------
CREATE TABLE public.utility_calendar_weeks (
    id             uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id      uuid NOT NULL,
    effective_from date NOT NULL,
    business_days  integer[] NOT NULL,
    staffed_days   integer[] NOT NULL,
    reason         text NOT NULL,
    supersedes_id  uuid,
    created_at     timestamp with time zone DEFAULT now() NOT NULL,
    created_by     uuid,
    CONSTRAINT utility_calendar_weeks_pkey PRIMARY KEY (id),
    CONSTRAINT utility_calendar_weeks_id_tenant_key UNIQUE (id, tenant_id),
    CONSTRAINT utility_calendar_weeks_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT utility_calendar_weeks_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users (id),
    CONSTRAINT utility_calendar_weeks_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id) REFERENCES public.utility_calendar_weeks (id, tenant_id),
    CONSTRAINT utility_calendar_weeks_date_check CHECK (isfinite(effective_from)),
    CONSTRAINT utility_calendar_weeks_reason_check CHECK (reason ~ '[[:alnum:]]'),
    -- Each list: ISO days 1 (Monday) to 7, no NULL, none twice (its length is
    -- the number of the seven it holds). A week with no business day would
    -- never let a due date roll; a week with no staffed day is a fact.
    CONSTRAINT utility_calendar_weeks_days_check CHECK (
        cardinality(business_days) >= 1
        AND array_position(business_days, NULL) IS NULL AND array_position(staffed_days, NULL) IS NULL
        AND cardinality(business_days) = (1 = ANY (business_days))::integer + (2 = ANY (business_days))::integer + (3 = ANY (business_days))::integer
            + (4 = ANY (business_days))::integer + (5 = ANY (business_days))::integer + (6 = ANY (business_days))::integer + (7 = ANY (business_days))::integer
        AND cardinality(staffed_days) = (1 = ANY (staffed_days))::integer + (2 = ANY (staffed_days))::integer + (3 = ANY (staffed_days))::integer
            + (4 = ANY (staffed_days))::integer + (5 = ANY (staffed_days))::integer + (6 = ANY (staffed_days))::integer + (7 = ANY (staffed_days))::integer)
);
CREATE UNIQUE INDEX utility_calendar_weeks_first_once ON public.utility_calendar_weeks (tenant_id, effective_from) WHERE supersedes_id IS NULL;
CREATE UNIQUE INDEX utility_calendar_weeks_superseded_once ON public.utility_calendar_weeks (supersedes_id) WHERE supersedes_id IS NOT NULL;
COMMENT ON TABLE public.utility_calendar_weeks IS
    'v5.4.2-35 (R1; CI-079). The utility''s week from a date on: business_days (a due date rolls to one) and staffed_days (someone can take a payment and reconnect), ISO days 1 Monday to 7 Sunday. Two lists: a Saturday crew is staffed on a day the office is not open for business. Add-only: a correction names the entry it corrects, of the same first day. Read through utility_day_open(), as known at an instant.';

CREATE TABLE public.utility_calendar_days (
    id              uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id       uuid NOT NULL,
    calendar_date   date NOT NULL,
    is_business_day boolean NOT NULL,
    is_staffed_day  boolean NOT NULL,
    reason          text NOT NULL,
    supersedes_id   uuid,
    created_at      timestamp with time zone DEFAULT now() NOT NULL,
    created_by      uuid,
    CONSTRAINT utility_calendar_days_pkey PRIMARY KEY (id),
    CONSTRAINT utility_calendar_days_id_tenant_key UNIQUE (id, tenant_id),
    CONSTRAINT utility_calendar_days_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT utility_calendar_days_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users (id),
    CONSTRAINT utility_calendar_days_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id) REFERENCES public.utility_calendar_days (id, tenant_id),
    CONSTRAINT utility_calendar_days_date_check CHECK (isfinite(calendar_date)),
    CONSTRAINT utility_calendar_days_reason_check CHECK (reason ~ '[[:alnum:]]')
);
CREATE UNIQUE INDEX utility_calendar_days_first_once ON public.utility_calendar_days (tenant_id, calendar_date) WHERE supersedes_id IS NULL;
CREATE UNIQUE INDEX utility_calendar_days_superseded_once ON public.utility_calendar_days (supersedes_id) WHERE supersedes_id IS NOT NULL;
COMMENT ON TABLE public.utility_calendar_days IS
    'v5.4.2-35 (R1; CI-079). One day that differs from its week (a holiday, a storm closure, a Saturday opening), with its reason; it overrides both of the week''s flags. Add-only: a correction names the entry it corrects, of the same day. Read through utility_day_open(), as known at an instant. A date already worked out is stored, never re-derived (L8).';

-- Who recorded a row: the session's user, where it is one of the utility's (or
-- a platform administrator). Only the owner's own value is kept.
CREATE OR REPLACE FUNCTION public.stamp_lateness_recorder() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_user uuid;
BEGIN
    IF NEW.created_by IS NOT NULL AND (SELECT r.rolsuper FROM pg_catalog.pg_roles r WHERE r.rolname = current_user) THEN
        RETURN NEW;
    END IF;
    BEGIN
        v_user := NULLIF(pg_catalog.current_setting('app.user_id', true), '')::uuid;
    EXCEPTION WHEN OTHERS THEN
        v_user := NULL;
    END;
    NEW.created_by := (SELECT u.id FROM public.users u WHERE u.id = v_user AND (u.tenant_id = NEW.tenant_id OR u.role = 'platform_admin'));
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.stamp_lateness_recorder() IS
    'v5.4.2-35. BEFORE INSERT on the calendar, the delay requests and their events: created_by is the session''s user (app.user_id) where that user is of the row''s utility or a platform administrator, never the caller''s own value; the owner (a superuser) may supply it.';

CREATE OR REPLACE FUNCTION public.enforce_utility_calendar_entry() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_col   text := CASE TG_TABLE_NAME WHEN 'utility_calendar_weeks' THEN 'effective_from' ELSE 'calendar_date' END;
    v_date  date := (to_jsonb(NEW) ->> CASE TG_TABLE_NAME WHEN 'utility_calendar_weeks' THEN 'effective_from' ELSE 'calendar_date' END)::date;
    v_live  uuid;
    v_at    timestamptz;
BEGIN
    PERFORM public.lateness_tenant_check(TG_TABLE_NAME, NEW.tenant_id);
    PERFORM public.assert_rule_read_committed(format('an entry of %s', TG_TABLE_NAME));
    PERFORM pg_advisory_xact_lock(hashtextextended(concat_ws('/', TG_TABLE_NAME, NEW.tenant_id, v_date), 0));
    EXECUTE format('SELECT t.id, t.created_at FROM public.%I t WHERE t.tenant_id = $1 AND t.%I = $2
                      AND NOT EXISTS (SELECT 1 FROM public.%I s WHERE s.supersedes_id = t.id)', TG_TABLE_NAME, v_col, TG_TABLE_NAME)
       INTO v_live, v_at USING NEW.tenant_id, v_date;
    IF NEW.supersedes_id IS DISTINCT FROM v_live THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: the entry in force for %s is %s; a new entry for it is a correction and names that one (this one names %s) [R1c] (v5.4.2-35)',
                             TG_TABLE_NAME, v_date, coalesce(v_live::text, 'none'), coalesce(NEW.supersedes_id::text, 'none')),
            ERRCODE = 'check_violation';
    END IF;
    -- A correction stamped before the entry it corrects would answer for
    -- instants at which that entry was not yet made (lesson
    -- history-stamped-at-xact-start): the transaction that began first retries.
    IF v_at > NEW.created_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: entry %s was recorded after this transaction began; retry the correction (v5.4.2-35)', TG_TABLE_NAME, v_live),
            ERRCODE = 'serialization_failure';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_utility_calendar_entry() IS
    'v5.4.2-35 (R1). BEFORE INSERT on both calendar tables, under READ COMMITTED and one advisory lock per utility and day: the first entry for a day names nothing; every later one names the entry in force for that same day [R1c]. An entry recorded after the correcting transaction began is a retry (40001).';


-- ----------------------------------------------------------------------------
-- 5. The delay a customer of 60 or more may ask for (R2)
-- ----------------------------------------------------------------------------
CREATE TABLE public.due_date_delay_requests (
    id                      uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id               uuid NOT NULL,
    customer_id             uuid NOT NULL,
    location_id             uuid NOT NULL,
    invoice_id              uuid NOT NULL,
    scope                   text NOT NULL,
    requested_on            date NOT NULL,
    state_code              text NOT NULL,
    service_type            text NOT NULL,
    system_kind             text NOT NULL,
    attests_residential     boolean NOT NULL,
    attests_entire_premises boolean NOT NULL,
    created_at              timestamp with time zone DEFAULT now() NOT NULL,
    created_by              uuid,
    CONSTRAINT due_date_delay_requests_pkey PRIMARY KEY (id),
    CONSTRAINT due_date_delay_requests_id_tenant_key UNIQUE (id, tenant_id),
    CONSTRAINT due_date_delay_requests_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT due_date_delay_requests_location_fkey FOREIGN KEY (location_id, tenant_id) REFERENCES public.service_locations (id, tenant_id),
    CONSTRAINT due_date_delay_requests_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES public.invoices (id, tenant_id, customer_id),
    CONSTRAINT due_date_delay_requests_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users (id),
    CONSTRAINT due_date_delay_requests_scope_check CHECK (scope = ANY (ARRAY['one_bill', 'this_and_later']))
);
CREATE INDEX due_date_delay_requests_premise_idx ON public.due_date_delay_requests (tenant_id, customer_id, location_id);
CREATE INDEX due_date_delay_requests_invoice_idx ON public.due_date_delay_requests (invoice_id);
COMMENT ON TABLE public.due_date_delay_requests IS
    'v5.4.2-35 (R2; Tex. Util. Code 182.002-182.003; Kyle 2026-11-05, answer 18). A customer''s request that a bill''s payment date be delayed: for the bill named, or for it and every later one at the same premise. The two conditions (residential; occupies the entire premises) are attested. A request alone changes nothing: it is in force from accepted proof of age (due_date_delay_events). Add-only. Read through invoice_due_date_as_of().';

CREATE TABLE public.due_date_delay_events (
    id           uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id    uuid NOT NULL,
    request_id   uuid NOT NULL,
    event_type   text NOT NULL,
    occurred_on  date NOT NULL,
    evidence_ref text,
    reason       text,
    created_at   timestamp with time zone DEFAULT now() NOT NULL,
    created_by   uuid,
    CONSTRAINT due_date_delay_events_pkey PRIMARY KEY (id),
    CONSTRAINT due_date_delay_events_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT due_date_delay_events_request_fkey FOREIGN KEY (request_id, tenant_id) REFERENCES public.due_date_delay_requests (id, tenant_id),
    CONSTRAINT due_date_delay_events_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users (id),
    CONSTRAINT due_date_delay_events_type_check CHECK (event_type = ANY (ARRAY['proof_accepted', 'ended']))
);
CREATE UNIQUE INDEX due_date_delay_events_each_once ON public.due_date_delay_events (request_id, event_type);
COMMENT ON TABLE public.due_date_delay_events IS
    'v5.4.2-35 (R2). What happened to a delay request: proof_accepted (evidence_ref says what was seen; the delay is in force from its recording) and ended (with its reason; every bill whose date, or whose first sending, is on or before the day the end was recorded keeps the delay, whatever day occurred_on names). Each at most once, nothing after the end. Add-only.';

CREATE OR REPLACE FUNCTION public.enforce_due_date_delay_request() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bill  public.invoices%ROWTYPE;
    v_rule  uuid;
    v_delay jsonb;
BEGIN
    PERFORM public.lateness_tenant_check('due_date_delay_requests', NEW.tenant_id);
    IF NEW.requested_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay request: dated %s, which has not come [R2g] (v5.4.2-35)', NEW.requested_on),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.attests_residential IS DISTINCT FROM true OR NEW.attests_entire_premises IS DISTINCT FROM true THEN
        RAISE EXCEPTION USING
            MESSAGE = 'due-date delay request: the customer attests to being residential and to occupying the entire premises (Tex. Util. Code 182.002(b)) [R2a] (v5.4.2-35)',
            ERRCODE = 'check_violation';
    END IF;
    SELECT * INTO v_bill FROM public.invoices i WHERE i.id = NEW.invoice_id;
    IF NOT FOUND OR v_bill.tenant_id IS DISTINCT FROM NEW.tenant_id OR v_bill.customer_id IS DISTINCT FROM NEW.customer_id
       OR v_bill.location_id IS DISTINCT FROM NEW.location_id OR v_bill.first_issued_at IS NULL OR v_bill.invoice_date IS NULL
       OR NOT EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = NEW.invoice_id AND l.service_type = NEW.service_type)
       OR NOT EXISTS (SELECT 1 FROM public.service_locations s WHERE s.id = NEW.location_id AND s.state = NEW.state_code) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay request: %s is not an issued %s bill of this customer at this premise in %s [R2b] (v5.4.2-35)', NEW.invoice_id, NEW.service_type, NEW.state_code),
            ERRCODE = 'check_violation';
    END IF;
    -- Asked about from its date or the day it went out, whichever is earlier;
    -- one day of grace on the second, since the database's day begins in the American evening (L1).
    IF NEW.requested_on < least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date - 1) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay request: dated %s, before the bill it names was issued (%s) [R2g] (v5.4.2-35)', NEW.requested_on, least(v_bill.invoice_date, (v_bill.first_issued_at AT TIME ZONE 'UTC')::date)),
            ERRCODE = 'check_violation';
    END IF;
    -- The reader reads the law of the bill's own day: where none is known, say
    -- so now, not at every read of the bill.
    BEGIN
        PERFORM public.rule_law_row_as_of('public.payment_due_rules', NEW.tenant_id, NEW.service_type, NEW.system_kind, NEW.state_code,
                                          '{"customer_class": "residential"}'::jsonb, v_bill.invoice_date);
    EXCEPTION WHEN no_data_found THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay request: no law is known for the day the bill it names was issued, %s (%s) [R2c] (v5.4.2-35)', v_bill.invoice_date, SQLERRM),
            ERRCODE = 'check_violation';
    END;
    BEGIN
        v_rule := public.rule_law_row_as_of('public.payment_due_rules', NEW.tenant_id, NEW.service_type, NEW.system_kind, NEW.state_code,
                                            '{"customer_class": "residential"}'::jsonb, NEW.requested_on);
    EXCEPTION WHEN no_data_found THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay request: no law gives a delay on %s (%s) [R2c] (v5.4.2-35)', NEW.requested_on, SQLERRM),
            ERRCODE = 'check_violation';
    END;
    -- The row's lock is held to commit: a close waits, and its floor counts
    -- this request.
    PERFORM public.rule_row_cite('public.payment_due_rules', v_rule, NEW.requested_on);
    SELECT r.terms -> 'delay_on_request' INTO v_delay FROM public.payment_due_rules r WHERE r.id = v_rule;
    IF v_delay ->> 'kind' IS DISTINCT FROM 'until_day' OR NOT coalesce((v_delay -> 'scopes') ? NEW.scope, false) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay request: the law in force on %s (row %s) gives no delay of the scope %s [R2c] (v5.4.2-35)', NEW.requested_on, v_rule, NEW.scope),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_due_date_delay_request() IS
    'v5.4.2-35 (R2). BEFORE INSERT on due_date_delay_requests, under READ COMMITTED (rule_row_cite asserts it): not dated in the future, nor before its bill''s date or the day before it went out, whichever is earlier (a day of grace, L1) [R2g]; both conditions attested [R2a]; the bill named is an issued bill of this customer, premise, service and state [R2b], of a day whose law is known [R2c]; the utility''s residential due-date law in force on the day asked gives a delay of that scope [R2c], its row locked against a close until commit.';

-- Which bills a request reaches, said once: the reader, the close floor and the
-- proof's locks all ask it here.
CREATE OR REPLACE FUNCTION public.due_date_delay_bill_day(p_request_id uuid, p_invoice_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT CASE
               WHEN ir.id = qr.id THEN d.root
               WHEN q.scope = 'this_and_later' AND i.location_id = q.location_id
                    AND EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = i.id AND l.service_type = q.service_type)
               THEN CASE WHEN d.root >= d.named THEN d.root
                         WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent
                         WHEN d.own >= d.named THEN d.own
                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END
           END
      FROM public.due_date_delay_requests q
      JOIN public.invoices i ON i.id = p_invoice_id AND i.tenant_id = q.tenant_id AND i.customer_id = q.customer_id
      JOIN public.invoices ir ON ir.id = public.invoice_lineage_root(i.id)
      JOIN public.invoices qr ON qr.id = public.invoice_lineage_root(q.invoice_id)
     -- One meaning of issued on both sides (r4); and a bill first sent after the
     -- customer asked is a later bill whatever date it bears, from the day it
     -- went out (r5). The original's days come before the correction's own.
     -- A bill not yet sent is read as if sent now, in every comparison (r6); an
     -- original behind a later bill that never went out never will, and has no such day.
     CROSS JOIN LATERAL (SELECT CASE WHEN ir.id = i.id THEN coalesce(ir.first_issued_at, now()) ELSE ir.first_issued_at END AS root_at,
                                coalesce(i.first_issued_at, now()) AS own_at) s
     CROSS JOIN LATERAL (SELECT least(ir.invoice_date, (s.root_at AT TIME ZONE 'UTC')::date) AS root,
                                least(i.invoice_date, (s.own_at AT TIME ZONE 'UTC')::date) AS own,
                                least(qr.invoice_date, (qr.first_issued_at AT TIME ZONE 'UTC')::date) AS named,
                                (s.root_at AT TIME ZONE 'UTC')::date AS root_sent,
                                (s.own_at AT TIME ZONE 'UTC')::date AS own_sent) d
     WHERE q.id = p_request_id
$fn$;
COMMENT ON FUNCTION public.due_date_delay_bill_day(uuid, uuid) IS
    'v5.4.2-35 (R3). The day by which a bill falls under a delay request, or NULL where the request does not reach it. The bill named and every correction of it, at whatever premise: the original''s issue day. For a standing request, a bill of that customer for that service at that premise: its original''s issue day where that is on or after the named bill''s, or else the day its original first went out, where that was after the customer asked (after the day asked, or after the request was recorded); failing both, a correction''s own, by the same two tests. A bill not yet sent is read as if it went out now, so it is printed with the date that will count; an original that never went out has only its date. Every issue day here, the named bill''s too, is the bill''s date, or the UTC day it first went out where it was dated ahead: a bill in the customer''s hands is issued. Says nothing of proof or of an end.';
REVOKE ALL ON FUNCTION public.due_date_delay_bill_day(uuid, uuid) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.due_date_delay_bill_day(uuid, uuid) TO tally_app, tally_core;

CREATE OR REPLACE FUNCTION public.enforce_due_date_delay_event() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    q     public.due_date_delay_requests%ROWTYPE;
    v_day date;
BEGIN
    PERFORM public.lateness_tenant_check('due_date_delay_events', NEW.tenant_id);
    PERFORM public.assert_rule_read_committed('a due-date delay event');
    PERFORM pg_advisory_xact_lock(hashtextextended('due_date_delay/' || NEW.request_id, 0));
    SELECT * INTO q FROM public.due_date_delay_requests r WHERE r.id = NEW.request_id AND r.tenant_id = NEW.tenant_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay event: %s is not a delay request of this utility [R2f] (v5.4.2-35)', NEW.request_id),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.occurred_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay event: dated %s, which has not come [R2g] (v5.4.2-35)', NEW.occurred_on),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.event_type = 'proof_accepted' AND coalesce(NEW.evidence_ref, '') !~ '[[:alnum:]]' THEN
        RAISE EXCEPTION USING
            MESSAGE = 'due-date delay event: accepted proof says what was seen (at least one letter or digit) [R2e] (v5.4.2-35)',
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.event_type = 'ended' AND coalesce(NEW.reason, '') !~ '[[:alnum:]]' THEN
        RAISE EXCEPTION USING
            MESSAGE = 'due-date delay event: an end says why (at least one letter or digit) [R2e] (v5.4.2-35)',
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.occurred_on < q.requested_on
       OR EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = NEW.request_id AND e.event_type IN ('ended', NEW.event_type)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('due-date delay event: %s on %s: a request (made %s) has its proof accepted once, ends once, and nothing follows the end or comes before the request [R2d] (v5.4.2-35)',
                             NEW.event_type, NEW.occurred_on, q.requested_on),
            ERRCODE = 'check_violation';
    END IF;
    -- Accepted proof puts to work the law row of every bill the request already
    -- reaches, each by its own issue day: hold them all, so a close in flight
    -- waits and counts those bills.
    IF NEW.event_type = 'proof_accepted' THEN
        FOR v_day IN
            SELECT DISTINCT i.invoice_date FROM public.invoices i
             WHERE i.tenant_id = q.tenant_id AND i.customer_id = q.customer_id AND i.first_issued_at IS NOT NULL AND i.status <> 'void'
               AND public.due_date_delay_bill_day(q.id, i.id) IS NOT NULL
             ORDER BY 1
        LOOP
            BEGIN
                PERFORM public.rule_row_cite('public.payment_due_rules',
                            public.rule_law_row_as_of('public.payment_due_rules', q.tenant_id, q.service_type, q.system_kind, q.state_code,
                                                      '{"customer_class": "residential"}'::jsonb, v_day), v_day);
            EXCEPTION WHEN no_data_found THEN
                NULL;    -- no row to hold: the reader raises for that bill, and the customer's proof still counts
            END;
        END LOOP;
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_due_date_delay_event() IS
    'v5.4.2-35 (R2). BEFORE INSERT on due_date_delay_events, under READ COMMITTED and the request''s advisory lock: the request is this utility''s [R2f]; not dated in the future [R2g]; accepted proof says what was seen and an end why [R2e]; proof once, one end, nothing after it, nothing before the request [R2d]. Accepted proof holds the law row of every issued bill the request reaches, by that bill''s day, until commit.';


-- ----------------------------------------------------------------------------
-- 6. The readers (R1, R3)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.utility_day_open(p_tenant uuid, p_day date, p_recorded_at timestamp with time zone)
    RETURNS TABLE (is_business_day boolean, is_staffed_day boolean)
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_w public.utility_calendar_weeks%ROWTYPE;
    v_d public.utility_calendar_days%ROWTYPE;
BEGIN
    IF p_tenant IS NULL OR p_day IS NULL OR p_recorded_at IS NULL OR NOT isfinite(p_day) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'utility_day_open: a utility, a finite day and the instant it is read as known at are all required (v5.4.2-35)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    -- The week is required even where the day has its own entry: a utility
    -- whose hours are not known has not entered its calendar.
    SELECT w.* INTO v_w FROM public.utility_calendar_weeks w
     WHERE w.tenant_id = p_tenant AND w.effective_from <= p_day AND w.created_at <= p_recorded_at
       AND NOT EXISTS (SELECT 1 FROM public.utility_calendar_weeks s WHERE s.supersedes_id = w.id AND s.created_at <= p_recorded_at)
     ORDER BY w.effective_from DESC LIMIT 1;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('utility %s has entered (or shows) no week covering %s, as known at %s: its open days are not known and none are assumed [R1a] (v5.4.2-35, K-07)', p_tenant, p_day, p_recorded_at),
            ERRCODE = 'no_data_found';
    END IF;
    SELECT d.* INTO v_d FROM public.utility_calendar_days d
     WHERE d.tenant_id = p_tenant AND d.calendar_date = p_day AND d.created_at <= p_recorded_at
       AND NOT EXISTS (SELECT 1 FROM public.utility_calendar_days s WHERE s.supersedes_id = d.id AND s.created_at <= p_recorded_at);
    IF FOUND THEN
        is_business_day := v_d.is_business_day;
        is_staffed_day := v_d.is_staffed_day;
    ELSE
        is_business_day := extract(isodow FROM p_day)::integer = ANY (v_w.business_days);
        is_staffed_day := extract(isodow FROM p_day)::integer = ANY (v_w.staffed_days);
    END IF;
    RETURN NEXT;
END;
$fn$;
COMMENT ON FUNCTION public.utility_day_open(uuid, date, timestamp with time zone) IS
    'v5.4.2-35 (R1). Whether the utility is open for business, and whether it is staffed, on a day, from what was recorded by the instant given (infinity: everything committed): the day''s own entry, else the latest week from on or before it. No week covering the day: P0002 [R1a], never Monday to Friday by assumption (K-07).';

CREATE OR REPLACE FUNCTION public.utility_next_business_day(p_tenant uuid, p_from date, p_recorded_at timestamp with time zone) RETURNS date
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_day date := p_from;
BEGIN
    LOOP
        IF (SELECT o.is_business_day FROM public.utility_day_open(p_tenant, v_day, p_recorded_at) o) THEN
            RETURN v_day;
        END IF;
        v_day := v_day + 1;
        IF v_day > p_from + 366 THEN
            RAISE EXCEPTION USING
                MESSAGE = format('utility %s has no business day within a year of %s [R1d] (v5.4.2-35)', p_tenant, p_from),
                ERRCODE = 'no_data_found';
        END IF;
    END LOOP;
END;
$fn$;
COMMENT ON FUNCTION public.utility_next_business_day(uuid, date, timestamp with time zone) IS
    'v5.4.2-35 (R1). The first business day on or after a day (the day itself if open), as known at the instant given. For a tariff that rolls a due date (roll: next_business_day). Raises as utility_day_open; P0002 [R1d] if none falls within a year.';

CREATE OR REPLACE FUNCTION public.invoice_due_date_as_of(p_invoice_id uuid, p_recorded_at timestamp with time zone) RETURNS date
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    i           public.invoices%ROWTYPE;
    q           public.due_date_delay_requests%ROWTYPE;
    v_day       date;
    v_due       date;
    v_delay     jsonb;
    v_last      date;
BEGIN
    IF p_invoice_id IS NULL OR p_recorded_at IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'invoice_due_date_as_of: a bill and the instant it is read as known at are both required (v5.4.2-35)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    SELECT * INTO i FROM public.invoices x WHERE x.id = p_invoice_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('invoice_due_date_as_of: no bill %s (or it is not visible) [R3a] (v5.4.2-35)', p_invoice_id),
            ERRCODE = 'no_data_found';
    END IF;
    v_due := i.due_date;
    IF v_due IS NULL OR i.invoice_date IS NULL THEN
        RETURN v_due;    -- a draft not yet dated
    END IF;
    FOR q IN
        SELECT r.* FROM public.due_date_delay_requests r
         WHERE r.tenant_id = i.tenant_id AND r.customer_id = i.customer_id AND r.created_at <= p_recorded_at
           AND EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = r.id AND e.event_type = 'proof_accepted' AND e.created_at <= p_recorded_at)
         ORDER BY r.created_at, r.id
    LOOP
        -- The bills the request reaches, less those issued after the day its
        -- end was recorded. A correction is delayed from its own issue day.
        v_day := public.due_date_delay_bill_day(q.id, i.id);
        CONTINUE WHEN v_day IS NULL
                  OR EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = q.id AND e.event_type = 'ended'
                                AND e.created_at <= p_recorded_at AND (e.created_at AT TIME ZONE 'UTC')::date < v_day);
        SELECT r.terms -> 'delay_on_request' INTO v_delay FROM public.payment_due_rules r
         WHERE r.id = public.rule_law_row_as_of('public.payment_due_rules', q.tenant_id, q.service_type, q.system_kind, q.state_code,
                                                '{"customer_class": "residential"}'::jsonb, i.invoice_date);
        CONTINUE WHEN v_delay ->> 'kind' IS DISTINCT FROM 'until_day';
        v_last := i.invoice_date + (v_delay ->> 'until_day')::integer;
        IF q.requested_on <= v_last THEN
            v_due := greatest(v_due, v_last);
        END IF;
    END LOOP;
    RETURN v_due;
END;
$fn$;
COMMENT ON FUNCTION public.invoice_due_date_as_of(uuid, timestamp with time zone) IS
    'v5.4.2-35 (R3; Tex. Util. Code 182.002-182.003). The due date that counts for a bill, from what was recorded by the instant given (infinity: everything committed): the printed invoices.due_date or, where a delay with accepted proof covers the bill, the law''s last day after its issue (the 25th in Texas), whichever is later. A delay covers the bill it names and every correction of it; a standing one, every later bill for that service at that premise (due_date_delay_bill_day), up to the day its end was recorded. A request made after that last day moves nothing. Every reader that asks whether a bill is late (fees, notices, cut-offs, aging, paid-on-time counts) uses this, never due_date itself (AC-70). A covered bill issued on a day no law row covers raises P0002: unknown law is never read as no delay.';
REVOKE ALL ON FUNCTION public.utility_day_open(uuid, date, timestamp with time zone), public.utility_next_business_day(uuid, date, timestamp with time zone),
    public.invoice_due_date_as_of(uuid, timestamp with time zone) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.utility_day_open(uuid, date, timestamp with time zone), public.utility_next_business_day(uuid, date, timestamp with time zone),
    public.invoice_due_date_as_of(uuid, timestamp with time zone) TO tally_app, tally_core;


-- ----------------------------------------------------------------------------
-- 7. A decision cites its rules (R4); a plan keeps its terms (R5): tables
-- ----------------------------------------------------------------------------
ALTER TABLE public.late_fee_tariffs ADD CONSTRAINT late_fee_tariffs_id_tenant_key UNIQUE (id, tenant_id);
ALTER TABLE public.payment_plan_tariffs ADD CONSTRAINT payment_plan_tariffs_id_tenant_key UNIQUE (id, tenant_id);

CREATE TABLE public.collections_decision_rules (
    id                 uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id          uuid NOT NULL,
    decision_id        uuid NOT NULL,
    state_code         text NOT NULL,
    service_type       text NOT NULL,
    system_kind        text NOT NULL,
    customer_class     text NOT NULL,
    late_fee_rule_id   uuid,
    late_fee_tariff_id uuid,
    governing_date     date NOT NULL,
    created_at         timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT collections_decision_rules_pkey PRIMARY KEY (id),
    CONSTRAINT collections_decision_rules_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenants (id),
    CONSTRAINT collections_decision_rules_decision_fkey FOREIGN KEY (decision_id, tenant_id) REFERENCES public.collections_decisions (id, tenant_id),
    CONSTRAINT collections_decision_rules_late_fee_rule_fkey FOREIGN KEY (late_fee_rule_id) REFERENCES public.late_fee_rules (id),
    CONSTRAINT collections_decision_rules_late_fee_tariff_fkey FOREIGN KEY (late_fee_tariff_id, tenant_id) REFERENCES public.late_fee_tariffs (id, tenant_id),
    CONSTRAINT collections_decision_rules_one_rule_check CHECK (num_nonnulls(late_fee_rule_id, late_fee_tariff_id) = 1)
);
CREATE UNIQUE INDEX collections_decision_rules_law_once ON public.collections_decision_rules (decision_id, service_type) WHERE late_fee_rule_id IS NOT NULL;
CREATE UNIQUE INDEX collections_decision_rules_tariff_once ON public.collections_decision_rules (decision_id, service_type) WHERE late_fee_tariff_id IS NOT NULL;
CREATE INDEX collections_decision_rules_rule_idx ON public.collections_decision_rules (late_fee_rule_id) WHERE late_fee_rule_id IS NOT NULL;
CREATE INDEX collections_decision_rules_tariff_idx ON public.collections_decision_rules (late_fee_tariff_id) WHERE late_fee_tariff_id IS NOT NULL;
CREATE INDEX collections_decision_rules_tenant_idx ON public.collections_decision_rules (tenant_id);
COMMENT ON TABLE public.collections_decision_rules IS
    'v5.4.2-35 (R4). One rule a collections decision read: exactly one law or tariff row, for one service on the bill and the class the core determined, written in the decision''s own transaction. governing_date is the database''s: the day the bill was first issued (the original''s invoice_date, through every correction; Ryan 2026-12-23), so a fee change never reaches a bill already sent. Add-only.';

ALTER TABLE public.payment_plan_terms
    ADD COLUMN state_code     text,
    ADD COLUMN service_type   text,
    ADD COLUMN system_kind    text,
    ADD COLUMN customer_class text,
    ADD COLUMN plan_rule_id   uuid,
    ADD COLUMN plan_tariff_id uuid,
    ADD COLUMN rules_cited_on date,
    ADD CONSTRAINT payment_plan_terms_plan_rule_fkey FOREIGN KEY (plan_rule_id) REFERENCES public.payment_plan_rules (id),
    ADD CONSTRAINT payment_plan_terms_plan_tariff_fkey FOREIGN KEY (plan_tariff_id, tenant_id) REFERENCES public.payment_plan_tariffs (id, tenant_id),
    ADD CONSTRAINT payment_plan_terms_rules_check CHECK (num_nonnulls(plan_rule_id, plan_tariff_id) = 0
        OR num_nonnulls(state_code, service_type, system_kind, customer_class) = 4);
CREATE INDEX payment_plan_terms_plan_rule_idx ON public.payment_plan_terms (plan_rule_id) WHERE plan_rule_id IS NOT NULL;
CREATE INDEX payment_plan_terms_plan_tariff_idx ON public.payment_plan_terms (plan_tariff_id) WHERE plan_tariff_id IS NOT NULL;
COMMENT ON COLUMN public.payment_plan_terms.plan_rule_id IS
    'v5.4.2-35 (R5). The plan law row in force on the plan''s first day, or on rules_cited_on if later, for this state, service, system and class. Written while the plan is pending, fixed from activation [P3c].';
COMMENT ON COLUMN public.payment_plan_terms.plan_tariff_id IS
    'v5.4.2-35 (R5). The utility''s plan tariff in force on the plan''s first day, or on rules_cited_on if later: what breaks this plan, its grace and its penalty. A later tariff does not change a signed plan.';
COMMENT ON COLUMN public.payment_plan_terms.rules_cited_on IS
    'v5.4.2-35 (R5; Ryan 2026-12-23, r2). The UTC day the plan''s rules were written, the database''s own: a plan dated back does not take terms the utility had already withdrawn. Empty where they were written while the utility was being set up: a plan brought over is judged on its first day alone. One still pending when setup ends is dated when its terms are next written, and is not activated before that.';


-- ----------------------------------------------------------------------------
-- 8. The close floors, and the registration of the six tables
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.payment_due_rule_close_floor(p_rule_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    WITH law AS (
        SELECT * FROM public.payment_due_rules r WHERE r.id = p_rule_id AND r.customer_class = 'residential'
    ), asked AS (
        SELECT q.*, p.created_at AS proof_at
          FROM law JOIN public.due_date_delay_requests q ON q.state_code = law.state_code AND q.service_type = law.service_type
          LEFT JOIN public.due_date_delay_events p ON p.request_id = q.id AND p.event_type = 'proof_accepted'
    ), needed AS (
        -- the day a delay was asked for
        SELECT a.tenant_id, a.system_kind, a.requested_on AS on_day FROM asked a
        UNION ALL
        -- the issue day of every bill a delay covered, as known at any instant
        SELECT a.tenant_id, a.system_kind, i.invoice_date
          FROM asked a
          JOIN public.invoices i ON i.tenant_id = a.tenant_id AND i.customer_id = a.customer_id AND i.first_issued_at IS NOT NULL AND i.status <> 'void'
         CROSS JOIN LATERAL (SELECT public.due_date_delay_bill_day(a.id, i.id) AS bill_day) d
         WHERE a.proof_at IS NOT NULL AND d.bill_day IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = a.id AND e.event_type = 'ended'
                              AND (e.created_at AT TIME ZONE 'UTC')::date < d.bill_day AND e.created_at <= greatest(a.proof_at, i.created_at))
    )
    SELECT max(n.on_day)
      FROM needed n CROSS JOIN law
      JOIN public.utility_service_profiles u ON u.tenant_id = n.tenant_id AND u.service_type = law.service_type AND u.system_kind = n.system_kind
           AND u.state_code = law.state_code AND u.voided_at IS NULL AND daterange(u.effective_from, u.effective_to, '[)') @> n.on_day
     WHERE daterange(law.effective_from, law.effective_to, '[)') @> n.on_day
       AND law.owner_span @> public.rule_applicability_ordinal('owner_type', u.owner_type)
       AND law.system_span @> public.rule_applicability_ordinal('system_kind', u.system_kind)
       AND law.jurisdiction_span @> CASE WHEN u.commission_jurisdiction THEN 1 ELSE 0 END
$fn$;
COMMENT ON FUNCTION public.payment_due_rule_close_floor(uuid) IS
    'v5.4.2-35 (R3). The close floor of a payment_due_rules row: the latest day, among the utilities it binds, on which a delay was asked for or a bill, not since voided, was issued that a delay with accepted proof covers or once covered (invoice_due_date_as_of reads the row for that day); or NULL.';

CREATE OR REPLACE FUNCTION public.late_fee_rule_close_floor(p_rule_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$ SELECT max(c.governing_date) FROM public.collections_decision_rules c WHERE c.late_fee_rule_id = p_rule_id $fn$;
COMMENT ON FUNCTION public.late_fee_rule_close_floor(uuid) IS
    'v5.4.2-35 (R4). The close floor of a late_fee_rules row: the latest governing date of a decision citing it, or NULL.';

CREATE OR REPLACE FUNCTION public.late_fee_tariff_close_floor(p_tariff_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$ SELECT max(c.governing_date) FROM public.collections_decision_rules c WHERE c.late_fee_tariff_id = p_tariff_id $fn$;
COMMENT ON FUNCTION public.late_fee_tariff_close_floor(uuid) IS
    'v5.4.2-35 (R4). The close floor of a late_fee_tariffs row: the latest governing date of a decision citing it, or NULL.';

CREATE OR REPLACE FUNCTION public.payment_plan_rule_close_floor(p_rule_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT max(greatest(e.effective_start_date, t.rules_cited_on))
      FROM public.payment_plan_terms t JOIN public.customer_program_enrollments e ON e.id = t.enrollment_id
     WHERE t.plan_rule_id = p_rule_id
       AND EXISTS (SELECT 1 FROM public.customer_program_enrollment_events v WHERE v.enrollment_id = t.enrollment_id AND v.to_status = 'active')
$fn$;
COMMENT ON FUNCTION public.payment_plan_rule_close_floor(uuid) IS
    'v5.4.2-35 (R5). The close floor of a payment_plan_rules row: the latest day an activated plan citing it was judged by (its first day, or the day its rules were cited if later), or NULL. A plan never activated holds nothing: its rows are judged again at activation.';

CREATE OR REPLACE FUNCTION public.payment_plan_tariff_close_floor(p_tariff_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT max(greatest(e.effective_start_date, t.rules_cited_on))
      FROM public.payment_plan_terms t JOIN public.customer_program_enrollments e ON e.id = t.enrollment_id
     WHERE t.plan_tariff_id = p_tariff_id
       AND EXISTS (SELECT 1 FROM public.customer_program_enrollment_events v WHERE v.enrollment_id = t.enrollment_id AND v.to_status = 'active')
$fn$;
COMMENT ON FUNCTION public.payment_plan_tariff_close_floor(uuid) IS
    'v5.4.2-35 (R5). The close floor of a payment_plan_tariffs row: the latest day an activated plan citing it was judged by (its first day, or the day its rules were cited if later), or NULL. A plan never activated holds nothing: its rows are judged again at activation.';
REVOKE ALL ON FUNCTION public.payment_due_rule_close_floor(uuid), public.late_fee_rule_close_floor(uuid), public.payment_plan_rule_close_floor(uuid),
    public.late_fee_tariff_close_floor(uuid), public.payment_plan_tariff_close_floor(uuid) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.late_fee_tariff_close_floor(uuid), public.payment_plan_tariff_close_floor(uuid) TO tally_app;

DO $register$
BEGIN
    PERFORM public.rule_table_register('public.payment_due_rules', 'law', 'payment_due', ARRAY['customer_class'], ARRAY[]::text[],
                                       'public.payment_due_rule_close_floor(uuid)', 'public.lateness_rule_insert_check(jsonb)');
    PERFORM public.rule_table_register('public.late_fee_rules', 'law', 'late_fee', ARRAY['customer_class'], ARRAY['exempt_program_codes'],
                                       'public.late_fee_rule_close_floor(uuid)', 'public.lateness_rule_insert_check(jsonb)');
    PERFORM public.rule_table_register('public.payment_plan_rules', 'law', 'payment_plan', ARRAY['customer_class'], ARRAY[]::text[],
                                       'public.payment_plan_rule_close_floor(uuid)', 'public.lateness_rule_insert_check(jsonb)');
    -- No close floor: no record cites a due-date tariff (a bill carries its date).
    PERFORM public.rule_table_register('public.payment_due_tariffs', 'tariff', 'payment_due_tariff', ARRAY['customer_class'], ARRAY[]::text[],
                                       NULL, 'public.lateness_tariff_insert_check(jsonb)',
                                       'public.payment_due_rules', 'public.payment_due_tariff_compare(jsonb,jsonb)');
    PERFORM public.rule_table_register('public.late_fee_tariffs', 'tariff', 'late_fee_tariff', ARRAY['customer_class'], ARRAY['exempt_program_codes'],
                                       'public.late_fee_tariff_close_floor(uuid)', 'public.lateness_tariff_insert_check(jsonb)',
                                       'public.late_fee_rules', 'public.late_fee_tariff_compare(jsonb,jsonb)');
    PERFORM public.rule_table_register('public.payment_plan_tariffs', 'tariff', 'payment_plan_tariff', ARRAY['customer_class'], ARRAY[]::text[],
                                       'public.payment_plan_tariff_close_floor(uuid)', 'public.lateness_tariff_insert_check(jsonb)',
                                       'public.payment_plan_rules', 'public.payment_plan_tariff_compare(jsonb,jsonb)');
END
$register$;

-- The Texas rows (law/<area>/<area>_rules.seed.sql, embedded verbatim).
-- Generated by tools/law/lawc.py emit — do not edit; edit the law file and re-emit.
-- Each call inserts its law row, or finds it unchanged, or raises (public.rule_row_seed, v5.4.2-17).
-- source: law/payment_due/payment_due_rules.yaml sha256 ef948fda1c91d5f38102ad80050a842d22966451efe25abc46dd79c3be45851f
SELECT public.rule_row_seed('public.payment_due_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"2004-07-12","effective_to":null,"owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45(4)(A): due not less than 15 days after issuance, or such other period as the regulatory authority orders; no such order has been read, and a shorter one would be its own row. Tex. Util. Code 182.002-182.003: the delay to the 25th day. 182.005's exclusion needs regulation under Title 2 (PURA), which a gas utility never has (Kyle 2026-11-05, answer 18). 16 TAC 7.45(2)(E) repeats the delay for gas and municipal utilities.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_due","terms_source":"{\"citation\":\"16 TAC 7.45(4)(A); Tex. Util. Code 182.002\",\"delay_on_request\":{\"citation\":\"Tex. Util. Code 182.001-182.003\",\"conditions\":[\"residential_customer\",\"occupies_entire_premises\"],\"kind\":\"until_day\",\"minimum_age\":60,\"scopes\":[\"one_bill\",\"this_and_later\"],\"until_day\":25},\"governs\":\"law\",\"minimum_days\":{\"citation\":\"16 TAC 7.45(4)(A)\",\"days\":15,\"kind\":\"days\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_residential
SELECT public.rule_row_seed('public.payment_due_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"2004-07-12","effective_to":null,"owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45(4)(A), for the small commercial customers 7.45 also protects (or such other period as the regulatory authority orders; none has been read). The ch. 182 delay is for residential customers only.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_due","terms_source":"{\"citation\":\"16 TAC 7.45(4)(A)\",\"delay_on_request\":{\"citation\":\"Tex. Util. Code 182.002(b)(1)\",\"kind\":\"none\"},\"governs\":\"law\",\"minimum_days\":{\"citation\":\"16 TAC 7.45(4)(A)\",\"days\":15,\"kind\":\"days\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_small_commercial
SELECT public.rule_row_seed('public.payment_due_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"2004-07-12","effective_to":null,"owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45, opening paragraph: the section reaches residential and small commercial customers; a larger customer's due date is the utility's filed tariff.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_due","terms_source":"{\"citation\":\"16 TAC 7.45 (opening paragraph)\",\"governs\":\"delegated_to_utility\",\"note\":\"16 TAC 7.45 protects residential and small commercial customers; the utility's own tariff sets when a larger customer's bill is due.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_other
SELECT public.rule_row_seed('public.payment_due_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility, so 16 TAC 7.45's 15 days do not bind it. Ch. 182 does: it covers a public or private entity (Kyle 2026-11-05, answer 18), and 182.005's exemption needs regulation under Title 2, which a city's system never has.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_due","terms_source":"{\"citation\":\"Tex. Util. Code 182.002\",\"delay_on_request\":{\"citation\":\"Tex. Util. Code 182.001-182.003\",\"conditions\":[\"residential_customer\",\"occupies_entire_premises\"],\"kind\":\"until_day\",\"minimum_age\":60,\"scopes\":[\"one_bill\",\"this_and_later\"],\"until_day\":25},\"governs\":\"law\",\"minimum_days\":{\"citation\":\"Tex. Util. Code 101.003(7)\",\"kind\":\"none\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_residential
SELECT public.rule_row_seed('public.payment_due_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; its own tariff sets the due date (K-07). The ch. 182 delay is for residential customers only.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_due","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own tariff sets when a bill is due.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_small_commercial
SELECT public.rule_row_seed('public.payment_due_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; its own tariff sets the due date (K-07). The ch. 182 delay is for residential customers only.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_due","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own tariff sets when a bill is due.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_other
SELECT public.rule_row_seed('public.payment_due_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"1997-09-01","effective_to":null,"owner_types":["political_subdivision","special_district"],"service_type":"gas","source_note":"Tex. Util. Code ch. 182 binds a public or private entity. Whether 16 TAC 7.45's 15 days reach a district's or county's gas system has not been read, so no due-date tariff can be written under this row until it is.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_due","terms_source":"{\"citation\":\"Tex. Util. Code 182.002\",\"delay_on_request\":{\"citation\":\"Tex. Util. Code 182.001-182.003\",\"conditions\":[\"residential_customer\",\"occupies_entire_premises\"],\"kind\":\"until_day\",\"minimum_age\":60,\"scopes\":[\"one_bill\",\"this_and_later\"],\"until_day\":25},\"governs\":\"law\",\"minimum_days\":{\"kind\":\"unverified\",\"note\":\"Whether 16 TAC 7.45 binds a district or county gas system has not been read.\"}}","terms_version":1}$law$::jsonb);  -- tx_gas_district_county_residential

-- Generated by tools/law/lawc.py emit — do not edit; edit the law file and re-emit.
-- Each call inserts its law row, or finds it unchanged, or raises (public.rule_row_seed, v5.4.2-17).
-- source: law/late_fee/late_fee_rules.yaml sha256 627477dc555c2ab622ff494db067dabba2e42685f50bb2765d664d984a9ea5da
SELECT public.rule_row_seed('public.late_fee_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"2004-07-12","effective_to":null,"owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.315(d)(1)(A): a filed rate schedule includes late payment charges and prompt payment provisions, so the charge is the utility's tariff item. Read 2026-12-23 through a summary with short quotations, not the full text; the date the section took effect was not read, and this row starts on the date used for 16 TAC 7.45.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"late_fee","terms_source":"{\"citation\":\"16 TAC 7.315(d)(1)(A)\",\"governs\":\"delegated_to_utility\",\"note\":\"Late payment charges are an item of the utility's filed rate schedule.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_other
SELECT public.rule_row_seed('public.late_fee_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; it sets its own late charge (K-07).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"late_fee","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own tariff sets its late charge.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_residential
SELECT public.rule_row_seed('public.late_fee_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; it sets its own late charge (K-07).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"late_fee","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own tariff sets its late charge.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_small_commercial
SELECT public.rule_row_seed('public.late_fee_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; it sets its own late charge (K-07).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"late_fee","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own tariff sets its late charge.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_other

-- Generated by tools/law/lawc.py emit — do not edit; edit the law file and re-emit.
-- Each call inserts its law row, or finds it unchanged, or raises (public.rule_row_seed, v5.4.2-17).
-- source: law/payment_plan/payment_plan_rules.yaml sha256 57c98a4843d37e6b91d6470d8e5e3e2881d5d92632fc33478d5f3d250bbb5203
SELECT public.rule_row_seed('public.payment_plan_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"2004-07-12","effective_to":null,"owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45(2)(D)(iv): a plan may include a one-time 5% penalty for late payment on the original amount, except where the outstanding bill is unusually high as a result of the utility's error; no finance charge.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_plan","terms_source":"{\"citation\":\"16 TAC 7.45(2)(D)(iv)\",\"finance_charge\":{\"citation\":\"16 TAC 7.45(2)(D)(iv)\",\"kind\":\"not_allowed\"},\"governs\":\"law\",\"one_time_penalty\":{\"barred_on_utility_error\":true,\"citation\":\"16 TAC 7.45(2)(D)(iv)\",\"kind\":\"percent\",\"percent\":5}}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_residential
SELECT public.rule_row_seed('public.payment_plan_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"2004-07-12","effective_to":null,"owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45(2)(D) governs a residential customer's deferred payment plan; another customer's plan is the utility's own policy.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_plan","terms_source":"{\"citation\":\"16 TAC 7.45(2)(D)\",\"governs\":\"delegated_to_utility\",\"note\":\"The section's payment-plan terms are for residential customers; the utility's own policy sets the others.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_small_commercial
SELECT public.rule_row_seed('public.payment_plan_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"2004-07-12","effective_to":null,"owner_types":["cooperative","investor_owned"],"service_type":"gas","source_note":"16 TAC 7.45(2)(D) governs a residential customer's deferred payment plan; another customer's plan is the utility's own policy.","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_plan","terms_source":"{\"citation\":\"16 TAC 7.45(2)(D)\",\"governs\":\"delegated_to_utility\",\"note\":\"The section's payment-plan terms are for residential customers; the utility's own policy sets the others.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_iou_coop_other
SELECT public.rule_row_seed('public.payment_plan_rules', $law${"commission_jurisdiction":null,"customer_class":"residential","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; it sets its own payment plans (K-07).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_plan","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own policy sets its payment plans.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_residential
SELECT public.rule_row_seed('public.payment_plan_rules', $law${"commission_jurisdiction":null,"customer_class":"small_commercial","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; it sets its own payment plans (K-07).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_plan","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own policy sets its payment plans.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_small_commercial
SELECT public.rule_row_seed('public.payment_plan_rules', $law${"commission_jurisdiction":null,"customer_class":"other","effective_from":"1997-09-01","effective_to":null,"owner_types":["municipal"],"service_type":"gas","source_note":"Tex. Util. Code 101.003(7): a municipal corporation is not a gas utility; it sets its own payment plans (K-07).","state_code":"TX","system_kinds":["distribution"],"terms_kind":"payment_plan","terms_source":"{\"citation\":\"Tex. Util. Code 101.003(7)\",\"governs\":\"delegated_to_utility\",\"note\":\"A municipal corporation is not a gas utility under GURA; its own policy sets its payment plans.\"}","terms_version":1}$law$::jsonb);  -- tx_gas_municipal_other


-- ----------------------------------------------------------------------------
-- 9. The guards of the citations (R4, R5)
-- ----------------------------------------------------------------------------
-- One pair of rows, judged for a utility, service, system, state and class on a
-- day: each in force then, the law the one that binds the utility, the tariff
-- the utility's own. Locks both rows against a close until commit.
CREATE OR REPLACE FUNCTION public.lateness_rules_cite(p_what text, p_tag text, p_law_table regclass, p_rule_id uuid, p_tariff_table regclass, p_tariff_id uuid,
    p_tenant_id uuid, p_service_type text, p_system_kind text, p_state_code text, p_customer_class text, p_on date) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_expected uuid;
    v_own      boolean;
BEGIN
    IF p_rule_id IS NOT NULL THEN
        PERFORM public.rule_row_cite(p_law_table, p_rule_id, p_on);
        -- Resolved after the cited row's lock is held, so a close in flight
        -- has either committed (and is seen) or waits.
        v_expected := public.rule_law_row_as_of(p_law_table, p_tenant_id, p_service_type, p_system_kind, p_state_code,
                                                jsonb_build_object('customer_class', p_customer_class), p_on);
        IF v_expected IS DISTINCT FROM p_rule_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: law row %s is not the one that binds this utility for %s customers on %s (that is %s) [%s] (v5.4.2-35)', p_what, p_rule_id, p_customer_class, p_on, v_expected, p_tag),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    IF p_tariff_id IS NOT NULL THEN
        EXECUTE format('SELECT t.tenant_id = $2 AND t.service_type = $3 AND t.system_kind = $4 AND t.state_code = $5 AND t.customer_class = $6 FROM %s t WHERE t.id = $1', p_tariff_table)
           INTO v_own USING p_tariff_id, p_tenant_id, p_service_type, p_system_kind, p_state_code, p_customer_class;
        IF v_own IS DISTINCT FROM true THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: tariff row %s is not this utility''s for %s customers (%s, %s, %s) [%s] (v5.4.2-35)', p_what, p_tariff_id, p_customer_class, p_service_type, p_system_kind, p_state_code, p_tag),
                ERRCODE = 'check_violation';
        END IF;
        PERFORM public.rule_row_cite(p_tariff_table, p_tariff_id, p_on);
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.lateness_rules_cite(text, text, regclass, uuid, regclass, uuid, uuid, text, text, text, text, date) IS
    'v5.4.2-35 (R4, R5). Checks a cited law row and a cited tariff row (either may be NULL) for a utility, service, system, state and class on a day: in force that day; the law row the one that binds the utility; the tariff row the utility''s own for that class. Holds both rows'' shared locks to commit, so a close waits and counts the citation. Raises, with the caller''s tag.';
REVOKE ALL ON FUNCTION public.lateness_rules_cite(text, text, regclass, uuid, regclass, uuid, uuid, text, text, text, text, date) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.lateness_rules_cite(text, text, regclass, uuid, regclass, uuid, uuid, text, text, text, text, date) TO tally_app;

CREATE OR REPLACE FUNCTION public.enforce_collections_decision_rule() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    d         public.collections_decisions%ROWTYPE;
    v_service boolean;
    v_state   boolean;
BEGIN
    PERFORM public.lateness_tenant_check('collections_decision_rules', NEW.tenant_id);
    SELECT * INTO d FROM public.collections_decisions x WHERE x.id = NEW.decision_id AND x.tenant_id = NEW.tenant_id;
    IF NOT FOUND OR d.recorded_txid IS DISTINCT FROM txid_current() THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision %s: its rules are cited in the transaction that records it, never later [R4h] (v5.4.2-35)', NEW.decision_id),
            ERRCODE = 'check_violation';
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
    SELECT i.invoice_date INTO NEW.governing_date FROM public.invoices i WHERE i.id = public.invoice_lineage_root(d.invoice_id);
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
    'v5.4.2-35 (R4). BEFORE INSERT on collections_decision_rules, under READ COMMITTED (rule_row_cite asserts it): written in the decision''s own transaction [R4h]; the decision is about a late fee [R4g]; the bill, or an issued, unvoided child of a consolidated bill, carries that service, at a premise in that state (a bill naming no premise: the state of the utility''s profile) [R4i]; governing_date is the day the bill was first issued (the lineage''s original) and has come [R4k]; the row cited is in force that day and is the law binding this utility, or its own tariff, for the class [R4d].';

-- Ryan 2026-12-23 (r2): a fee entered after a bill went out does not reach it,
-- except one entered while the utility was still being set up.
CREATE OR REPLACE FUNCTION public.lateness_tariff_on_record(p_tenant_id uuid, p_recorded_at timestamp with time zone, p_sent_at timestamp with time zone) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT coalesce(p_recorded_at <= p_sent_at, false)
        OR EXISTS (SELECT 1 FROM public.tenants t LEFT JOIN public.tenant_load_window_closures w ON w.tenant_id = t.id
                    WHERE t.id = p_tenant_id AND (p_recorded_at AT TIME ZONE 'UTC')::date <= coalesce(w.go_live, t.cutover_date, 'infinity'::date))
$fn$;
COMMENT ON FUNCTION public.lateness_tariff_on_record(uuid, timestamp with time zone, timestamp with time zone) IS
    'v5.4.2-35 (R4j; Ryan 2026-12-23). Whether a tariff recorded at the first instant may govern a bill first issued at the second: it was on record by then, or it was recorded on or before the utility''s go-live day (UTC), while it was being set up. A go-live that has passed counts even if it was later moved (tenant_load_window_closures).';
REVOKE ALL ON FUNCTION public.lateness_tariff_on_record(uuid, timestamp with time zone, timestamp with time zone) FROM PUBLIC, tally_app, tally_core;
GRANT EXECUTE ON FUNCTION public.lateness_tariff_on_record(uuid, timestamp with time zone, timestamp with time zone) TO tally_app;

CREATE OR REPLACE FUNCTION public.enforce_late_fee_rules_cited() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_service  text;
    v_services text[];
    v_law      public.collections_decision_rules%ROWTYPE;
    v_tariff   public.collections_decision_rules%ROWTYPE;
    r_law      public.late_fee_rules%ROWTYPE;
    r_tariff   public.late_fee_tariffs%ROWTYPE;
    v_sent     timestamptz;
    v_loose    text[];
    v_barred   text[] := '{}';
    v_fee      integer := 0;
BEGIN
    -- Every service with a line of its own, on the bill or, for a consolidated
    -- bill, on its issued, unvoided child bills. 'general' lines belong to no
    -- service; a bill of nothing else has no rule to rest on.
    SELECT coalesce(array_agg(DISTINCT l.service_type ORDER BY l.service_type), '{}') INTO v_services
      FROM public.invoices b JOIN public.invoice_line_items l ON l.invoice_id = b.id
     WHERE (b.id = NEW.invoice_id OR (b.parent_invoice_id = NEW.invoice_id AND b.tenant_id = NEW.tenant_id AND b.status <> 'void' AND public.is_invoice_issued(b.status)))
       AND l.service_type <> 'general';
    IF v_services = '{}' THEN
        v_services := ARRAY['general'];
    END IF;
    SELECT i.first_issued_at INTO v_sent FROM public.invoices i WHERE i.id = public.invoice_lineage_root(NEW.invoice_id);
    FOREACH v_service IN ARRAY v_services LOOP
        SELECT * INTO v_law FROM public.collections_decision_rules c WHERE c.decision_id = NEW.id AND c.service_type = v_service AND c.late_fee_rule_id IS NOT NULL;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING
                MESSAGE = format('late-fee decision %s: no law row is cited for its %s charges; a fee names the law it was decided under [R4a] (v5.4.2-35)', NEW.id, v_service),
                ERRCODE = 'check_violation';
        END IF;
        SELECT * INTO v_tariff FROM public.collections_decision_rules c WHERE c.decision_id = NEW.id AND c.service_type = v_service AND c.late_fee_tariff_id IS NOT NULL;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING
                MESSAGE = format('late-fee decision %s: no tariff row is cited for its %s charges; where the utility has no late-fee rule there is no fee [R4b] (v5.4.2-35)', NEW.id, v_service),
                ERRCODE = 'check_violation';
        END IF;
        IF (v_law.customer_class, v_law.system_kind, v_law.state_code) IS DISTINCT FROM (v_tariff.customer_class, v_tariff.system_kind, v_tariff.state_code) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('late-fee decision %s: its %s law is cited for %s customers (%s) and its tariff for %s (%s) [R4c] (v5.4.2-35)',
                                 NEW.id, v_service, v_law.customer_class, v_law.system_kind, v_tariff.customer_class, v_tariff.system_kind),
                ERRCODE = 'check_violation';
        END IF;
        SELECT * INTO r_law FROM public.late_fee_rules r WHERE r.id = v_law.late_fee_rule_id;
        SELECT * INTO r_tariff FROM public.late_fee_tariffs t WHERE t.id = v_tariff.late_fee_tariff_id;
        IF r_tariff.terms ->> 'charged' = 'yes' THEN
            -- Measured again, by the same comparison as when the tariff was
            -- written: the law may have tightened since.
            v_loose := public.late_fee_tariff_compare(to_jsonb(r_tariff), jsonb_build_array(to_jsonb(r_law)));
            IF NOT public.lateness_tariff_on_record(NEW.tenant_id, r_tariff.created_at, v_sent) THEN
                v_barred := v_barred || format('%s: tariff row %s was recorded %s, after the bill first went out (%s) and after the utility''s setup; a fee does not reach a bill already sent [R4j]',
                                               v_service, r_tariff.id, r_tariff.created_at, coalesce(v_sent::text, 'not recorded'));
            ELSIF cardinality(v_loose) > 0 THEN
                v_barred := v_barred || format('%s: the law cited does not allow the fee its tariff charges: %s [R4f]', v_service, array_to_string(v_loose, '; '));
            ELSE
                v_fee := v_fee + 1;
            END IF;
        END IF;
    END LOOP;
    -- The fee is one decision for the whole bill: it stands while one service
    -- can carry it (L4).
    IF v_fee = 0 THEN
        RAISE EXCEPTION USING
            MESSAGE = CASE WHEN cardinality(v_barred) > 0
                THEN format('late-fee decision %s: no service on its bill can carry the fee. %s (v5.4.2-35)', NEW.id, array_to_string(v_barred, '; '))
                ELSE format('late-fee decision %s: the tariff it cites charges no late fee [R4e] (v5.4.2-35)', NEW.id) END,
            ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_late_fee_rules_cited() IS
    'v5.4.2-35 (R4). At commit, on an eligible late-fee decision (the trigger''s WHEN: no other decision waits on it): it cites, for every service with a line on its bill or on a consolidated bill''s issued, unvoided children (general lines aside), one law row [R4a] and one tariff row [R4b], both for one class, system and state [R4c]; and at least one service''s tariff charges a fee [R4e], was on record before the bill first went out or was recorded during the utility''s setup [R4j], and is no looser than the law cited with it [R4f]. A service that fails these is set aside, not refused (L4). Any other outcome may cite what it found.';
REVOKE ALL ON FUNCTION public.enforce_collections_decision_rule(), public.enforce_late_fee_rules_cited() FROM PUBLIC, tally_app, tally_core;

CREATE TRIGGER b_enforce_collections_decision_rule BEFORE INSERT ON public.collections_decision_rules
    FOR EACH ROW EXECUTE FUNCTION public.enforce_collections_decision_rule();
ALTER TABLE public.collections_decision_rules ENABLE ALWAYS TRIGGER b_enforce_collections_decision_rule;
CREATE CONSTRAINT TRIGGER z_enforce_late_fee_rules_cited AFTER INSERT ON public.collections_decisions
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.act = 'late_fee' AND NEW.outcome = 'eligible')
    EXECUTE FUNCTION public.enforce_late_fee_rules_cited();
ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER z_enforce_late_fee_rules_cited;

CREATE OR REPLACE FUNCTION public.enforce_payment_plan_rules() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_on   date;
    v_same boolean := false;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        v_same := (NEW.plan_rule_id, NEW.plan_tariff_id, NEW.state_code, NEW.service_type, NEW.system_kind, NEW.customer_class)
               IS NOT DISTINCT FROM (OLD.plan_rule_id, OLD.plan_tariff_id, OLD.state_code, OLD.service_type, OLD.system_kind, OLD.customer_class);
    END IF;
    -- An edit of the other terms leaves the citation, and its day, as they were;
    -- a citation written during setup is dated, and judged, once setup is over.
    IF v_same AND (OLD.rules_cited_on IS NOT NULL OR public.tenant_load_window_open(NEW.tenant_id)) THEN
        NEW.rules_cited_on := OLD.rules_cited_on;
        RETURN NEW;
    END IF;
    NEW.rules_cited_on := NULL;
    -- The coordinates are the CHECK's to require (payment_plan_terms_rules_check).
    IF num_nonnulls(NEW.plan_rule_id, NEW.plan_tariff_id) = 0
       OR num_nonnulls(NEW.state_code, NEW.service_type, NEW.system_kind, NEW.customer_class) < 4 THEN
        RETURN NEW;
    END IF;
    IF NOT public.tenant_load_window_open(NEW.tenant_id) THEN
        NEW.rules_cited_on := (pg_catalog.now() AT TIME ZONE 'UTC')::date;
    END IF;
    SELECT e.effective_start_date INTO v_on FROM public.customer_program_enrollments e WHERE e.id = NEW.enrollment_id;
    BEGIN
        PERFORM public.lateness_rules_cite(format('payment plan %s', NEW.enrollment_id), 'R5a', 'public.payment_plan_rules', NEW.plan_rule_id, 'public.payment_plan_tariffs', NEW.plan_tariff_id,
                                           NEW.tenant_id, NEW.service_type, NEW.system_kind, NEW.state_code, NEW.customer_class, greatest(v_on, NEW.rules_cited_on));
    EXCEPTION WHEN check_violation OR no_data_found THEN
        -- An edit of the amount alone lands here once: say why.
        IF v_same THEN
            RAISE EXCEPTION USING
                MESSAGE = format('payment plan %s: its rules were cited while the utility was being set up, and the first edit after that judges them by its first day or today, whichever is later: %s [R5a] (v5.4.2-35)', NEW.enrollment_id, SQLERRM),
                ERRCODE = SQLSTATE;
        END IF;
        RAISE;
    END;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_payment_plan_rules() IS
    'v5.4.2-35 (R5). BEFORE INSERT OR UPDATE on payment_plan_terms, after -33''s row guard (which locks the enrollment and fixes the terms from activation): a cited plan law or tariff row is in force on the plan''s first day, or today if later, and is this utility''s, for its service, state and class [R5a]. Stamps rules_cited_on when a citation is written; while the utility is being set up it stays empty and the first day alone counts, and the first write after that dates it.';
CREATE TRIGGER b_enforce_payment_plan_rules BEFORE INSERT OR UPDATE ON public.payment_plan_terms
    FOR EACH ROW EXECUTE FUNCTION public.enforce_payment_plan_rules();
ALTER TABLE public.payment_plan_terms ENABLE ALWAYS TRIGGER b_enforce_payment_plan_rules;

CREATE OR REPLACE FUNCTION public.require_payment_plan_rules() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_type text;
    v_on   date;
    t      public.payment_plan_terms%ROWTYPE;
    v_bad  text[];
BEGIN
    IF NEW.to_status IS DISTINCT FROM 'active' THEN
        RETURN NEW;
    END IF;
    SELECT e.program_type, e.effective_start_date INTO v_type, v_on FROM public.customer_program_enrollments e WHERE e.id = NEW.enrollment_id;
    IF v_type IS DISTINCT FROM 'payment_arrangement' THEN
        RETURN NEW;
    END IF;
    SELECT * INTO t FROM public.payment_plan_terms x WHERE x.enrollment_id = NEW.enrollment_id;
    -- An activated plan holds its rows open to its first day, so that day has
    -- come: a mistyped year stays pending, and holds nothing.
    IF v_on > (pg_catalog.now() AT TIME ZONE 'UTC')::date AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) > 0 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a payment plan is activated no earlier than its first day, %s; a pending plan protects nobody from a cut-off, so its first day is the day it is signed, and its installments may start later [R5c] (v5.4.2-35)', NEW.enrollment_id, v_on),
            ERRCODE = 'check_violation';
    END IF;
    -- A plan brought over need not cite its rules; if it cites one it cites
    -- both, since the tariff is judged against the law beside it.
    IF NEW.is_load AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) = 0 THEN
        RETURN NEW;
    END IF;
    IF num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a payment plan is activated with the plan law and the plan tariff it was made under, so that what breaks it is known; one brought over cites both or neither [R5b] (v5.4.2-35)', NEW.enrollment_id),
            ERRCODE = 'check_violation';
    END IF;
    -- Written during setup and still pending after it: judged on its first day
    -- alone, it could take a tariff withdrawn since. Writing the terms again
    -- judges and dates them (they are fixed by now, -33 P3c, so not here).
    IF t.rules_cited_on IS NULL AND NOT public.tenant_load_window_open(NEW.tenant_id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: its rules were cited while the utility was being set up, and setup is over; write its terms again, which judges them by its first day or today, whichever is later, then activate it [R5e] (v5.4.2-35)', NEW.enrollment_id),
            ERRCODE = 'check_violation';
    END IF;
    -- Judged again: while the plan was pending its first day may have moved,
    -- or a row been closed.
    PERFORM public.lateness_rules_cite(format('payment plan %s', NEW.enrollment_id), 'R5a', 'public.payment_plan_rules', t.plan_rule_id, 'public.payment_plan_tariffs', t.plan_tariff_id,
                                       t.tenant_id, t.service_type, t.system_kind, t.state_code, t.customer_class, greatest(v_on, t.rules_cited_on));
    SELECT public.payment_plan_tariff_compare(to_jsonb(x), jsonb_build_array(to_jsonb(l))) INTO v_bad
      FROM public.payment_plan_tariffs x, public.payment_plan_rules l WHERE x.id = t.plan_tariff_id AND l.id = t.plan_rule_id;
    IF cardinality(v_bad) > 0 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: its plan tariff is looser than the plan law it cites: %s [R5d] (v5.4.2-35)', NEW.enrollment_id, array_to_string(v_bad, '; ')),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.require_payment_plan_rules() IS
    'v5.4.2-35 (R5). BEFORE INSERT on customer_program_enrollment_events, after -33''s guard (which holds the enrollment FOR UPDATE): a payment plan is activated no earlier than its first day where it cites a rule [R5c]; only with both its plan law and its plan tariff row, or, for a history load, neither [R5b]; not on rules cited during setup once setup is over [R5e]; and what it cites, load or not, is in force on its first day or the day they were cited if later [R5a], the tariff no looser than the law [R5d].';
CREATE TRIGGER d_require_payment_plan_rules BEFORE INSERT ON public.customer_program_enrollment_events
    FOR EACH ROW EXECUTE FUNCTION public.require_payment_plan_rules();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER d_require_payment_plan_rules;
REVOKE ALL ON FUNCTION public.enforce_payment_plan_rules(), public.require_payment_plan_rules(), public.stamp_lateness_recorder(), public.enforce_utility_calendar_entry(),
    public.enforce_due_date_delay_request(), public.enforce_due_date_delay_event() FROM PUBLIC, tally_app, tally_core;

CREATE TRIGGER b_enforce_utility_calendar_entry BEFORE INSERT ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION public.enforce_utility_calendar_entry();
ALTER TABLE public.utility_calendar_weeks ENABLE ALWAYS TRIGGER b_enforce_utility_calendar_entry;
CREATE TRIGGER b_enforce_utility_calendar_entry BEFORE INSERT ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION public.enforce_utility_calendar_entry();
ALTER TABLE public.utility_calendar_days ENABLE ALWAYS TRIGGER b_enforce_utility_calendar_entry;
CREATE TRIGGER b_enforce_due_date_delay_request BEFORE INSERT ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION public.enforce_due_date_delay_request();
ALTER TABLE public.due_date_delay_requests ENABLE ALWAYS TRIGGER b_enforce_due_date_delay_request;
CREATE TRIGGER b_enforce_due_date_delay_event BEFORE INSERT ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION public.enforce_due_date_delay_event();
ALTER TABLE public.due_date_delay_events ENABLE ALWAYS TRIGGER b_enforce_due_date_delay_event;


-- ----------------------------------------------------------------------------
-- 10. Row security, history, grants of the five records
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['utility_calendar_weeks', 'utility_calendar_days', 'due_date_delay_requests', 'due_date_delay_events', 'collections_decision_rules'] LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
        EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY', t);
        EXECUTE format('CREATE POLICY tenant_isolation ON public.%I USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())))', t);
        EXECUTE format('CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION public.stamp_log_created_at()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER a_stamp_created_at', t);
        IF t <> 'collections_decision_rules' THEN    -- its decision carries who recorded it
            EXECUTE format('CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION public.stamp_lateness_recorder()', t);
            EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER a_stamp_recorder', t);
        END IF;
        EXECUTE format('CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER append_only', t);
        EXECUTE format('CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER no_truncate', t);
        EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, tally_app, tally_core', t);
        EXECUTE format('GRANT SELECT, INSERT ON public.%I TO tally_app', t);
        EXECUTE format('GRANT SELECT ON public.%I TO tally_core', t);
    END LOOP;
END $$;


-- ----------------------------------------------------------------------------
-- 11. -34's version-guard comment, the two retirement cases apart (R6)
-- ----------------------------------------------------------------------------
COMMENT ON FUNCTION public.enforce_notice_template_version() IS
    'v5.4.2-34 (T2); comment reissued by v5.4.2-35. BEFORE INSERT OR UPDATE on notice_template_versions: a version starts as a draft; approval by the session''s active tenant_admin of the utility, stamped, with at least one variant; approved or retired, frozen but for one end date and retirement. Retirement never moves an end date later than one already set. A version already in effect retires with an end date between its start and today; a version not yet in effect retires with its end exactly the day before its start, an empty bracket claiming no day [T2f]. T2e also keeps every day of a sending that cites the version (sendings share-lock the version). Updates only under READ COMMITTED.';


-- ----------------------------------------------------------------------------
-- 12. Invariants: -35's own; -26's and -33's carried forward with their lists
--    refilled (-35 adds triggers and columns on tables they pin). Filled by
--    tests/v5.4.2-35/fill-manifest.py; only the lists differ from tu.sql.
-- ----------------------------------------------------------------------------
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
        'collections_decision_rules collections_decision_rules_late_fee_rule_fkey FOREIGN KEY (late_fee_rule_id) REFERENCES late_fee_rules(id)',
        'collections_decision_rules collections_decision_rules_late_fee_tariff_fkey FOREIGN KEY (late_fee_tariff_id, tenant_id) REFERENCES late_fee_tariffs(id, tenant_id)',
        'collections_decision_rules collections_decision_rules_one_rule_check CHECK ((num_nonnulls(late_fee_rule_id, late_fee_tariff_id) = 1))',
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
        'due_date_delay_bill_day(uuid,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 587840403db9e0c8a697574263a7bc40',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_collections_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | efbcf1af725d232c5880344d5e529360',
        'enforce_collections_decision_rule() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 3bee5fa0d2521c4bf7001cdd56740e7f',
        'enforce_due_date_delay_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 7ae2de1630c95bffbc68e379d88802b2',
        'enforce_due_date_delay_request() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | ef94fe1a57296bdf369f3d7bd2899e18',
        'enforce_late_fee_rules_cited() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 49e495fb1829b7aed7fb639eecb5baee',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_payment_plan_row() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 94f57db4dc0452146fdbe8e41e1816b7',
        'enforce_payment_plan_rules() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 6528b4f0983e322db6b331bad72c9a24',
        'enforce_utility_calendar_entry() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 94bb450ab7acd2170dd03a52db46ea10',
        'invoice_due_date_as_of(uuid,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 4ba857ff1ff473a2ebc4cf828f3a66d2',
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
        'collections_decision_rules.governing_date | date | true | -',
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
        'CREATE INDEX collections_decision_rules_rule_idx ON public.collections_decision_rules USING btree (late_fee_rule_id) WHERE (late_fee_rule_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_tariff_idx ON public.collections_decision_rules USING btree (late_fee_tariff_id) WHERE (late_fee_tariff_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_tenant_idx ON public.collections_decision_rules USING btree (tenant_id)',
        'CREATE INDEX due_date_delay_requests_invoice_idx ON public.due_date_delay_requests USING btree (invoice_id)',
        'CREATE INDEX due_date_delay_requests_premise_idx ON public.due_date_delay_requests USING btree (tenant_id, customer_id, location_id)',
        'CREATE INDEX payment_plan_terms_plan_rule_idx ON public.payment_plan_terms USING btree (plan_rule_id) WHERE (plan_rule_id IS NOT NULL)',
        'CREATE INDEX payment_plan_terms_plan_tariff_idx ON public.payment_plan_terms USING btree (plan_tariff_id) WHERE (plan_tariff_id IS NOT NULL)',
        'CREATE UNIQUE INDEX collections_customer_classes_pkey ON public.collections_customer_classes USING btree (state_code, service_type, class_code)',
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

-- @@CARRIED assert_collections_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_collections_guard_invariants() RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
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
        'CREATE TRIGGER b_enforce_payment_plan_rules BEFORE INSERT OR UPDATE ON public.payment_plan_terms FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_rules() | A',
        'CREATE TRIGGER c_require_enrollment_lapse_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_enrollment_lapse_notice() | A',
        'CREATE TRIGGER d_require_payment_plan_rules BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_payment_plan_rules() | A',
        'CREATE TRIGGER enforce_enrollment_not_agency_pledge BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_not_agency_pledge() | A',
        'CREATE TRIGGER enforce_tenant_configuration_history_immutable BEFORE DELETE OR UPDATE ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION enforce_tenant_configuration_history_immutable() | A',
        'CREATE TRIGGER enforce_tenant_configuration_history_no_truncate BEFORE TRUNCATE ON public.tenant_configuration_history FOR EACH STATEMENT EXECUTE FUNCTION enforce_tenant_configuration_history_immutable() | A',
        'CREATE TRIGGER enrollment_customer_immutable BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_customer_immutable() | O',
        'CREATE TRIGGER enrollment_recompute_dnd AFTER INSERT OR DELETE OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION recompute_do_not_disconnect() | A',
        'CREATE TRIGGER enrollment_supersedes_chain BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION validate_enrollment_supersedes_chain() | O',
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


DO $$ BEGIN
    PERFORM public.assert_lateness_guard_invariants();
    PERFORM public.assert_communication_guard_invariants();
    PERFORM public.assert_enrollment_guard_invariants();
    PERFORM public.assert_collections_guard_invariants();
    PERFORM public.assert_dispute_guard_invariants();
    PERFORM public.assert_shortfall_guard_invariants();
    PERFORM public.assert_suspense_pledge_guard_invariants();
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
-- END PATCH v5.4.2-35
-- ============================================================================

COMMIT;
\endif
