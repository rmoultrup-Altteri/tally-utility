D() { docker exec -i tally-pg psql -U tally -d rv26opus -q -At "$@"; }
. ./lib.sh
D < snap-setup.sql 2>&1 | tail -2
D < snap-a1.sql > snap-a1.out 2>&1 & sleep 1.5; D < snap-b1.sql; wait; cat snap-a1.out
D < snap-b2.sql
D < snap-a2.sql > snap-a2.out 2>&1 & sleep 1.5
echo "SET app.user_id = '$OP'; SET ROLE tally_app; BEGIN; $(row $(u 306) $(u 305) -5.00 adjustment); COMMIT; SELECT 'B3 committed';" | D; wait; cat snap-a2.out
