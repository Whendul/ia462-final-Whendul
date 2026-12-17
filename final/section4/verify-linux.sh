#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
sudo grep -Fx 'ia462-final (enforce)' /sys/kernel/security/apparmor/profiles
LAB_APPARMOR=required ./final/section3/run-hardened.sh
app=ia462-final
test "$(docker inspect -f '{{.AppArmorProfile}}' "$app")" = ia462-final
pid=$(docker inspect -f '{{.State.Pid}}' "$app")
label=$(sudo cat "/proc/$pid/attr/apparmor/current" 2>/dev/null || sudo cat "/proc/$pid/attr/current")
printf 'Application PID %s under %s\n' "$pid" "$label"
test "$label" = 'ia462-final (enforce)'
curl --fail --silent --show-error --max-time 10 http://127.0.0.1:5080/health
docker exec -i "$app" /opt/venv/bin/python - <<'PY'
from pathlib import Path
p = Path("/etc/alpine-release")
try:
    p.read_text()
except PermissionError as exc:
    print("AppArmor read test:", exc)
else:
    raise SystemExit("Unexpected access to the probe file")
PY
docker inspect -f 'Network={{.HostConfig.NetworkMode}} Privileged={{.HostConfig.Privileged}} Binds={{json .HostConfig.Binds}} Ports={{json .HostConfig.PortBindings}}' "$app"
docker network inspect -f 'Driver={{.Driver}} ICC={{index .Options "com.docker.network.bridge.enable_icc"}}' ia462-final-bridge
