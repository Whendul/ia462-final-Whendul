#!/usr/bin/env bash
set -euo pipefail
# Intended for the temporary Ubuntu runner with the lab application running.
test "$(docker inspect -f '{{.State.Running}}' ia462-final)" = true
work=$(mktemp -d)
cd "$work"
rev=154869da6418089decf7e1ab0cfca0e1cdfc5c49
curl -fsSL --retry 3 "https://codeload.github.com/docker/docker-bench-security/tar.gz/$rev" -o bench.tar.gz
printf '%s  bench.tar.gz\n' 31b29ac13d36a4cfc155bd5c434ca09dad54518da162f860fba1eda2b6aefcc2 | sha256sum --check --status
tar -xzf bench.tar.gz --strip-components=1
# Keep the image ID in column three for Bench 1.6 on newer Docker CLIs.
mkdir client
printf '%s\n' '{"imagesFormat":"table {{.Repository}}\t{{.Tag}}\t{{.ID}}\t{{.CreatedSince}}\t{{.Size}}"}' > client/config.json
sudo env DOCKER_CONFIG="$work/client" bash ./docker-bench-security.sh -b
