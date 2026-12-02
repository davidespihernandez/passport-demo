#!/usr/bin/env bash
# Writes the current Passport reference for GET /collections into the "Passport demo" collection variable.
# The reference is not a secret, but it changes with every grant: run this after each approval + refresh.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
passport refresh >/dev/null 2>&1
REF="$(passport whoami 2>&1 | grep -A2 'GET api.getpostman.com/collections$' | grep -o 'vault:[0-9a-f-]*' | head -1)"
[ -n "$REF" ] || { echo "No grant for GET /collections. Request and approve access first."; exit 1; }
F="$REPO/postman/collections/Passport demo/.resources/definition.yaml"
python3 - "$F" "$REF" <<'P'
import re, sys
f, ref = sys.argv[1], sys.argv[2]
s = open(f).read()
s = re.sub(r"(key: passportKey\n    value: )'\{\{vault:[^}]*\}\}'", lambda m: m.group(1) + "'{{" + ref + "}}'", s)
open(f, "w").write(s)
P
echo "passportKey = {{$REF}}"
echo "Postman (Native Git) picks the change up from the repo; re-open the collection if it does not refresh."
