import subprocess, re, sys
R = "/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-26/review/"
S = "/private/tmp/claude-501/s/430791554954/scratchpad/fable-r8/"
base = open(R + "patch-26-frozen-r8.sql").read()
bat = open(R + "battery-26-frozen-r8.sql").read()
OLD = "                IF FOUND AND r.transaction_type = 'late_fee' AND r.reference_type = 'adhoc_charge' THEN"
V = {"m227": "                IF FOUND THEN",
     "m227a": "                IF FOUND AND r.reference_type = 'adhoc_charge' THEN",
     "m227b": "                IF FOUND AND r.transaction_type = 'late_fee' THEN"}
DB = "rv26fable"
def sh(cmd, inp=None, merge=False):
    return subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT if merge else subprocess.PIPE, text=True)
for k in sys.argv[1:]:
    assert base.count(OLD) == 1
    p = base.replace(OLD, V[k])
    inv = "    PERFORM public.assert_collections_guard_invariants();\n"
    assert inv in p
    p = p.replace(inv, "", 1)
    open(S + f"patch-{k}.sql", "w").write(p)
    for q in (f"DROP DATABASE IF EXISTS {DB}", f"CREATE DATABASE {DB} TEMPLATE ci_pre26"):
        r = sh(["docker","exec","tally-pg","psql","-U","tally","-d","postgres","-v","ON_ERROR_STOP=1","-qc",q]); assert r.returncode == 0, r.stderr
    r = sh(["docker","exec","tally-pg","psql","-U","tally","-d",DB,"-v","ON_ERROR_STOP=1","-qc",f"REVOKE TEMP ON DATABASE {DB} FROM PUBLIC, tally_app, tally_core"]); assert r.returncode == 0
    a = sh(["docker","exec","-i","-e","PGOPTIONS=-c search_path= -c check_function_bodies=on","tally-pg","psql","-U","tally","-d",DB,"-v","ON_ERROR_STOP=1","-q","-o","/dev/null","-f","-"], p)
    print(k, "apply rc", a.returncode, a.stderr.strip()[-200:] if a.returncode else "")
    t = sh(["docker","exec","-i","-e","PGOPTIONS=-c statement_timeout=300s","tally-pg","psql","-U","tally","-d",DB,"-v","ON_ERROR_STOP=1","-q","-o","/dev/null","-f","-"], bat, merge=True).stdout
    open(S + f"bat-{k}.log", "w").write(t)
    lines = [re.sub(r"^psql:[^:]+:\d+: ", "", l) for l in t.splitlines()]
    fails = [l for l in lines if re.search(r"\b(FAIL|BROKEN)\b|ERROR|FATAL|PANIC", l)]
    print(k, "PASS", sum("PASS " in l for l in lines), "| first failure:", fails[0][:330] if fails else "none")
