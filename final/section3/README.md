# Release Check

This Flask service reports its container user ID at `/` and answers `GET /health` with `{"status":"ok"}`. Waitress serves requests on port 8080. The application records the route name, method, response status and latency as JSON. It omits raw URLs, query values, headers and client addresses.

## Build and run

Run from the repository root on a Linux Docker engine.

```bash
./bootstrap.sh
docker build -t ia462-final:reproduce -f final/section3/Dockerfile final/
./final/section3/run-hardened.sh
curl -fsS http://127.0.0.1:5080/
curl -fsS http://127.0.0.1:5080/health
```

The build uses a digest-pinned Python image for both stages. The builder checks the hashes of all eight packages in `final/requirements.lock`. The runtime copies the virtual environment and one application file. The image runs as `appuser` (UID 10001). The code belongs to root and the root filesystem is read-only. The launcher provides an 8 MiB temporary filesystem, drops all capabilities, sets no-new-privileges and limits the process count, CPU and memory. The host port binds to loopback.

## Why use the default seccomp profile?

The service needs ordinary file access, sockets and Python worker threads. The [Moby default profile](https://github.com/moby/profiles/blob/8c7b0d245fcc96dcb12ded02e1c2a976933cda90/seccomp/default.json) covers these operations and returns an error for calls outside its allowlist. I chose it because the application has no feature that needs a broader policy. A smaller custom allowlist would need separate tests for worker startup, normal requests and error handling on each architecture.

The launcher passes this copy explicitly. Its SHA-256 is `3320527d4568265ac97a077609b1bfd4cfd0d789eeb9239b7e094b1526675406`. Review differences and repeat runtime tests before changing profiles. The upstream license is in MOBY-LICENSE.

## Check the image

```bash
docker exec ia462-final id
docker exec ia462-final grep -E '^(NoNewPrivs|Seccomp|CapEff):' /proc/1/status
trivy image --timeout 60m --scanners vuln --severity HIGH,CRITICAL --exit-code 1 ia462-final:reproduce
```

Look for UID 10001, zero effective capabilities, NoNewPrivs set to 1 and Seccomp set to 2. Review any Trivy findings before signing. Store signature evidence under `final/section3/signatures/` and keep the private key outside the repository.

To stop the lab instance and remove its container, run `docker stop ia462-final && docker rm ia462-final`. The image remains available for another run.
