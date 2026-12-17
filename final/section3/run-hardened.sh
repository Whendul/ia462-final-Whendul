#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
image=${IMAGE:-ia462-final:reproduce}
name=${LAB_NAME:-ia462-final}
port=${LAB_PORT:-5080}
network=ia462-final-bridge
[[ "$port" =~ ^[0-9]{4,5}$ ]] && (( 10#$port >= 1024 && 10#$port <= 65535 )) || { echo 'Choose a port from 1024 through 65535.' >&2; exit 2; }
if docker container inspect "$name" >/dev/null 2>&1; then
  echo "Container $name exists. Inspect it or select a different LAB_NAME and LAB_PORT." >&2
  exit 1
fi
docker image inspect "$image" >/dev/null
if ! docker network inspect "$network" >/dev/null 2>&1; then
  docker network create --driver bridge --opt com.docker.network.bridge.enable_icc=false "$network" >/dev/null
fi
[[ $(docker network inspect -f '{{.Driver}}:{{index .Options "com.docker.network.bridge.enable_icc"}}' "$network") == bridge:false ]] || { echo 'Existing bridge does not match the lab isolation settings.' >&2; exit 1; }
extra=()
case ${LAB_APPARMOR:-auto} in
  required) extra+=(--security-opt apparmor=ia462-final) ;;
  auto)
    if grep -qs '^ia462-final (enforce)' /sys/kernel/security/apparmor/profiles; then
      extra+=(--security-opt apparmor=ia462-final)
    else
      echo 'Custom AppArmor profile not verified. Use LAB_APPARMOR=required for Section 4.'
    fi ;;
  *) echo 'LAB_APPARMOR must be auto or required.' >&2; exit 2 ;;
esac
docker run --detach --name "$name" --network "$network" \
  --read-only --cap-drop ALL --security-opt no-new-privileges:true \
  --security-opt "seccomp=$PWD/seccomp.json" "${extra[@]}" \
  --pids-limit 100 --memory 256m --cpus 0.5 \
  --tmpfs /tmp:rw,noexec,nosuid,nodev,size=8m,mode=1777 \
  --log-driver json-file --log-opt max-size=10m --log-opt max-file=3 \
  --publish "127.0.0.1:$port:8080" "$image"
for attempt in {1..30}; do
  if docker exec "$name" /opt/venv/bin/python -c 'import urllib.request,json; assert json.load(urllib.request.urlopen("http://127.0.0.1:8080/health",timeout=2)) == {"status":"ok"}' 2>/dev/null; then
    docker exec "$name" id
    docker exec "$name" whoami
    docker exec "$name" grep -E '^(NoNewPrivs|Seccomp|CapEff):' /proc/1/status
    docker inspect -f 'AppArmor={{.AppArmorProfile}} Readonly={{.HostConfig.ReadonlyRootfs}} Caps={{json .HostConfig.CapDrop}} PIDs={{.HostConfig.PidsLimit}} Memory={{.HostConfig.Memory}} NanoCPUs={{.HostConfig.NanoCpus}}' "$name"
    echo "Ready at http://127.0.0.1:$port/health"
    exit 0
  fi
  if [[ $(docker inspect -f '{{.State.Running}}' "$name") != true ]]; then break; fi
  sleep 1
done
docker logs --tail 15 "$name" >&2
exit 1
