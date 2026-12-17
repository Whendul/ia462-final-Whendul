# Integration challenges

## Building a wheel without repository history

**Symptom.** In a Python 3.12 source-build test, pip stopped during metadata generation with `Versioning for this project requires either an sdist tarball, or access to an upstream git repository`. Bandit had not started scanning.

**Diagnosis.** Upstream `setup.py` enables pbr. The upstream Dockerfile installs Git. The lab exports the tracked source with `git archive`, which excludes the Git history. A Git source archive also lacks the generated metadata of a Python source distribution. Installing the build dependencies alone left pbr without the release number.

**Test and fix.** These commands isolate the change in a build environment with the locked tools installed, from the root of an exported tree.

```bash
PBR_VERSION='' python -m pip wheel --no-index --no-deps --no-build-isolation --wheel-dir /wheels .
PBR_VERSION=1.9.4 python -m pip wheel --no-index --no-deps --no-build-isolation --wheel-dir /wheels .
```

The second test produced `bandit-1.9.4-py3-none-any.whl`. A clean Python environment accepted that wheel and `pip check` found no broken requirements. The build script verifies the tag's commit before allowing the Dockerfile to supply the release number. Its `--troubleshoot` option repeats the comparison in Docker. The first failure in that mode is intentional. Use the actual Docker log as evidence and record any different error separately.

## Reviewing B104 in the application

A reference scan of the Section 3 application reported B104 at the Waitress call in `app.py`. The application listens on `0.0.0.0:8080` inside its container. [B104](https://bandit.readthedocs.io/en/latest/plugins/b104_hardcoded_bind_all_interfaces.html) flags this because an unintended interface may accept traffic.

The Section 3 launcher uses `--publish "127.0.0.1:$port:8080"`. With its default settings the [published host endpoint](https://docs.docker.com/engine/network/port-publishing/) is `127.0.0.1:5080`. Binding Waitress only to the container's own loopback could break forwarding to the container interface. The launcher also uses a dedicated bridge with inter-container communication disabled.

The review retains B104 in the report and checks for that specific call and publishing line. A different launcher, direct container routing or a changed network configuration can alter exposure. The source check cannot prove live isolation. Inspect the running container and reassess the exception when changing how the app is deployed. Bandit itself is a command-line tool and publishes no ports.
