# Review brief — v5.4.2-36 r1 (2026-12-24)

Frozen: `patch-36-frozen-r1.sql` (md5 3e6735827eca5cee7317e7c3bdd76777), `battery-36-frozen-r1.sql` (md5 4f86d36e92d83550e52bb5c88bf0e25f). Do not edit them. Base: `tally` (tu.sql through -35).
Work on your own clone (CREATE DATABASE … TEMPLATE tally, then REVOKE TEMP from PUBLIC, tally_app and tally_core). Never write `tally`, tu.sql or the patch.

**What it does.** (1) `enforce_dry_run_no_ledger` and `enforce_dry_run_no_read_locks` read billing_runs in a nested statement, so a role that may not read that table (tally_void) is not refused when PostgreSQL picks a generic plan. (2) `due_date_delay_bill_day`: the date on an original that has not gone out counts no later than the day the bill that replaced it went out. (3) `assert_lateness_guard_invariants` is -35's text with that one fingerprint changed.

**Please try to break:**
1. Is what the two guards refuse unchanged for every writer and every row, NULLs included?
2. Is there any other trigger, or any function a trigger calls, that tally_void, tally_seal, tally_close or tally_dispute can reach and that names a table the role may not read in a query it does run? The author read the trigger functions and ran the batteries with generic plans; a path no battery takes would be missed.
3. Does part 2 change the day of any bill whose original did go out, or that has no original? Does it take a delay from any bill that had one under -35?
4. Is the carried invariant equal to tu.sql's but for the one line (`build-invariant.py --check`)?
5. Are the header's statements true, including when the failure happens?

**Verdict:** ready, or not yet, with blocking / should fix / notes, each with steps that reproduce it. Say what you executed and what you only read.
