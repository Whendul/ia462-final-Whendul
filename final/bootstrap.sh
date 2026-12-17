#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v docker >/dev/null || { echo 'Install Docker Engine first.' >&2; exit 1; }
docker info >/dev/null
for f in app/app.py requirements.lock section3/Dockerfile section3/seccomp.json section3/run-hardened.sh; do
  test -s "$f" || { echo "Missing $f" >&2; exit 1; }
done
echo 'Ready. No host policy was changed.'
echo 'From the repository root run'
echo 'docker build -t ia462-final:reproduce -f final/section3/Dockerfile final/'
echo './final/section3/run-hardened.sh'
