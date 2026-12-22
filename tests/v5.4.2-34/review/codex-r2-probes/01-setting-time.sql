-- Codex r2, SOURCE ONLY: unexecuted. Run as owner on a fresh disposable clone
-- with frozen r2 applied; revoke clone TEMP from PUBLIC/tally_app/tally_core first.
-- No role DDL. Setup errors are fatal, never evidence of a finding.
\set ON_ERROR_STOP on
-- B1: ordinary tenant-setting update, no manual history row and no guard disabled.
-- This probes the temporal reader, not a full field-visit insertion or a race.
BEGIN;
INSERT INTO public.tenants (id,name,slug,cutover_date)
VALUES ('00000000-0000-4000-8000-000000003499','Codex R2 setting','codex-r2-setting',
        (now() AT TIME ZONE 'UTC')::date - 400);
DO $$
DECLARE t uuid := '00000000-0000-4000-8000-000000003499'; arrival timestamptz;
        before_value boolean; after_value boolean; effective timestamptz;
BEGIN
  arrival := clock_timestamp();
  before_value := public.disconnect_notice_left_required_as_of(t, arrival);
  BEGIN
    UPDATE public.tenants SET settings = settings || '{"disconnect_notice_left_required":false}'::jsonb WHERE id=t;
    RAISE NOTICE 'B1 setting UPDATE admitted SQLSTATE=00000';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'B1 setting UPDATE SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  END;
  after_value := public.disconnect_notice_left_required_as_of(t, arrival);
  SELECT effective_from INTO effective FROM public.tenant_configuration_history
   WHERE tenant_id=t AND config_key='settings.disconnect_notice_left_required' ORDER BY seq DESC LIMIT 1;
  RAISE NOTICE 'B1 transaction=%, arrival=%, setting effective=%, observed before=%, after=%',
    now(),arrival,effective,before_value,after_value;
  RAISE NOTICE 'B1 predicted true -> false for the SAME past arrival; desired true -> true';
END $$;
ROLLBACK;
