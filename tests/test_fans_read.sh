#!/bin/sh
# Runs bin/fans-read against a fake sysfs tree. Usage: sh tests/test_fans_read.sh
set -e
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/hwmon/hwmon3" "$T/hwmon/hwmon4"
echo applesmc > "$T/hwmon/hwmon3/name"; echo coretemp > "$T/hwmon/hwmon4/name"
echo 67250 > "$T/hwmon/hwmon4/temp1_input"
for n in 1 2; do
  echo $((2000 + n)) > "$T/hwmon/hwmon3/fan${n}_input"
  echo 1250 > "$T/hwmon/hwmon3/fan${n}_min"; echo 6300 > "$T/hwmon/hwmon3/fan${n}_max"
  echo "Side <b>$n</b>  " > "$T/hwmon/hwmon3/fan${n}_label"
done
printf '# profile = quiet\n[general]\nlow_temp = 70\nhigh_temp = 75\nmax_temp = 92\n' > "$T/mbpfan.conf"
touch "$T/helper"; chmod +x "$T/helper"

out=$(FANS_HWMON="$T/hwmon" FANS_CONF="$T/mbpfan.conf" FANS_HELPER="$T/helper" FANS_SERVICE=active FANS_MBPFAN=1 sh bin/fans-read)
echo "$out"
python3 - "$out" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["temp"] == 67.2, d
assert [f["rpm"] for f in d["fans"]] == [2001, 2002], d
assert d["fans"][0]["label"].strip() == "Side b1b", d["fans"][0]   # < > / stripped
assert (d["low"], d["high"], d["maxTemp"], d["profile"]) == (70, 75, 92, "quiet"), d
assert d["service"] == "active" and d["installed"] and d["helper"], d
PY

# Nothing installed, no hardware: must still print valid JSON.
out=$(FANS_HWMON="$T/none" FANS_CONF="$T/none" FANS_HELPER="$T/none" FANS_SERVICE=inactive FANS_MBPFAN=0 sh bin/fans-read)
python3 -c 'import json,sys; d=json.loads(sys.argv[1]); assert d["fans"]==[] and not d["installed"] and not d["helper"], d' "$out"
echo "ok"
