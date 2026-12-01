. ./lib.sh
K=$(chg 9); P=$(u 301); W=$(u 302); R=$(u 303)
setup() { fixtures 9; echo "$(row $P NULL 5.00 late_fee $K); $(row $W $P -5.00 write_off); $(row $R $W 5.00 write_off_recovery);"; held "setup" $K; echo "COMMIT;"; }
setup > snap-setup.sql
# A: one statement reading both figures, with a commit by B in between (STABLE helpers share the statement's snapshot)
cat > snap-a1.sql <<SQL
SET app.user_id = '$OP'; SET ROLE tally_app;
SELECT 'A1 one statement: off_before=' || public.collections_late_fee_written_off('$K') || ' slept=' || (pg_sleep(4) IS NULL) || ' off_after=' || public.collections_late_fee_written_off('$K') || ' net_after=' || public.collections_late_fee_net('$K');
SELECT 'A1 next statement: net=' || public.collections_late_fee_net('$K') || ' off=' || public.collections_late_fee_written_off('$K');
SQL
# A2: the r6 shape, two statements in a VOLATILE plpgsql block
cat > snap-a2.sql <<SQL
SET app.user_id = '$OP'; SET ROLE tally_app;
DO \$\$ DECLARE n numeric; o numeric; BEGIN
  n := public.collections_late_fee_net('$K'); PERFORM pg_sleep(4); o := public.collections_late_fee_written_off('$K');
  RAISE NOTICE 'A2 two statements (r6 shape): net=% off=% sum=%', n, o, n + o; END \$\$;
SQL
mk_b() { echo "SET app.user_id = '$OP'; SET ROLE tally_app; BEGIN; $1; COMMIT; SELECT 'B committed';"; }
mk_b "$(row $(u 304) $R -5.00 adjustment)" > snap-b1.sql
mk_b "$(row $(u 305) $(u 304) 5.00 adjustment)" > snap-b2.sql
