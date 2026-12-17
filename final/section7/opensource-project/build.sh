#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
expected=92ae8b82fb422a639f0ed8d99e96cea769594e08
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
demo=no
if [[ ${1:-} == --troubleshoot ]]; then demo=yes; shift; fi
if (( $# > 1 )); then echo "Usage: bash build.sh [--troubleshoot] [upstream-clone]" >&2; exit 2; fi
if (( $# == 0 )); then
  git clone --depth 1 --branch 1.9.4 https://github.com/PyCQA/bandit.git "$work/upstream"
  src="$work/upstream"
else
  src=$1
fi
actual=$(git -C "$src" rev-parse HEAD)
echo "Bandit upstream commit: $actual"
[[ $actual == "$expected" ]] || { echo "Wrong commit. Expected $expected for 1.9.4." >&2; exit 2; }
context="$work/context"
mkdir -p "$context/source"
git -C "$src" archive "$expected" | tar -xf - -C "$context/source"
cp "$here"/{Dockerfile,build.lock,runtime.lock} "$context/"
if [[ $demo == yes ]]; then
  echo 'Controlled reproduction: build an exported tree without its release version.'
  if docker build --progress=plain --target builder --build-arg PBR_VERSION= "$context" > "$work/attempt.log" 2>&1; then
    echo 'Build unexpectedly succeeded without a version. Investigate before reporting a failure.' >&2
    exit 1
  fi
  if ! grep -Fq 'Versioning for this project requires' "$work/attempt.log"; then
    cat "$work/attempt.log" >&2
    echo 'Different error. Diagnose the output above before retrying.' >&2
    exit 1
  fi
  grep -Fm1 'Versioning for this project requires' "$work/attempt.log"
  echo 'Confirmed pbr metadata failure. Retrying with PBR_VERSION=1.9.4 from the checked release.'
fi
docker build --progress=plain --tag ia462-bandit:1.9.4 "$context"
docker image inspect --format 'Image={{.Id}} User={{.Config.User}} Entrypoint={{json .Config.Entrypoint}}' ia462-bandit:1.9.4
