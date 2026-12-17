#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
app=$(cd "$here/../../app" && pwd)
test -s "$app/app.py" || { echo 'Missing final/app/app.py' >&2; exit 2; }
report=$(mktemp)
trap 'rm -f -- "$report"' EXIT
opts=(--rm --network none --read-only --user 10001:10001 --cap-drop ALL
      --security-opt no-new-privileges:true --pids-limit 100 --memory 256m --cpus 0.5
      --tmpfs /tmp:rw,noexec,nosuid,nodev,size=16m,mode=1777)
image=ia462-bandit:1.9.4
docker run "${opts[@]}" "$image" --version
echo 'Scan: final/app mounted read-only at /target | network=none | no published ports'
rc=0
docker run "${opts[@]}" --mount "type=bind,src=$app,dst=/target,readonly" \
  "$image" -r /target -f json > "$report" || rc=$?
echo "Bandit exit code: $rc"
if (( rc > 1 )); then echo "Scanner or Docker error" >&2; exit "$rc"; fi
python3 "$here/review.py" "$report" "$rc"
