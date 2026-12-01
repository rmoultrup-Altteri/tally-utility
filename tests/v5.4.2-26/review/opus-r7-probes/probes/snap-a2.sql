SET app.user_id = '00000000-0000-4000-8000-0000000026f1'; SET ROLE tally_app;
DO $$ DECLARE n numeric; o numeric; BEGIN
  n := public.collections_late_fee_net('00000000-0000-4000-8000-007700000bc1'); PERFORM pg_sleep(4); o := public.collections_late_fee_written_off('00000000-0000-4000-8000-007700000bc1');
  RAISE NOTICE 'A2 two statements (r6 shape): net=% off=% sum=%', n, o, n + o; END $$;
