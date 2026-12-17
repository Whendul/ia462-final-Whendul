# Build PyCQA Bandit from source

Use the root of the IA 462 repository as the working directory. The build needs network access to GitHub, the base image registry, Alpine package mirrors and PyPI. The scanner runs offline. This build targets Linux containers with Python 3.12 and Alpine on x86-64 or ARM64. The host only needs Docker with BuildKit, Bash, Git, tar, standard shell utilities and Python 3 for report review.

## Inspect the upstream project

Use a fresh checkout outside the final repository. If the destination already exists, inspect it before reusing it or choose a different unused path.

```bash
docker version
git --version
python3 --version
src="$HOME/ia462-bandit-1.9.4"
git clone --depth 1 --branch 1.9.4 https://github.com/PyCQA/bandit.git "$src"
git -C "$src" remote get-url origin
git -C "$src" rev-parse HEAD
ls "$src"
sed -n '45,58p' "$src/README.rst"
head -5 "$src/LICENSE"
grep -E 'python_requires|setup_requires|pbr=' "$src/setup.py"
cat "$src/requirements.txt" "$src/docker/Dockerfile"
```

The tag should resolve to `92ae8b82fb422a639f0ed8d99e96cea769594e08`. A detached HEAD message is normal for a tag checkout. No commits need to be made in this clone.

| Upstream path | What to look for |
| --- | --- |
| `README.rst` and `LICENSE` | Usage, container support and Apache-2.0 terms |
| `bandit/core/` and `bandit/plugins/` | Parsing and individual security checks |
| `tests/` and `examples/` | Test cases and small Python examples |
| `setup.py` and `setup.cfg` | Python 3.10 or newer, pbr packaging and plugin registration |
| `requirements.txt` | PyYAML, Stevedore and Rich on Linux. Colorama is conditional on Windows. |
| `docker/Dockerfile` | Upstream installs Git and builds using pip. The lab uses a separate builder and an exported source tree. |

## Reproduce a packaging problem and build the image

```bash
set -o pipefail
project=final/section7/opensource-project
bash "$project/build.sh" --troubleshoot "$src" 2>&1 | tee "$HOME/ia462-bandit-build.log"
```

The first attempt deliberately omits the version to reproduce a pbr metadata error. If Docker reports any other failure, stop and read that output. For an ordinary build, omit `--troubleshoot`. The script checks the commit, exports just the tracked source into a temporary context and copies in the two locks and Dockerfile. Local edits in the external clone are excluded. These are the Docker build commands used inside the wrapper, where `$context` is that temporary directory.

```bash
docker build --progress=plain --target builder --build-arg PBR_VERSION= "$context"
docker build --progress=plain --tag ia462-bandit:1.9.4 "$context"
```

The builder installs hash-checked build tools and creates a wheel from source. The runtime installs hash-checked dependencies and that wheel, checks requirements and runs `bandit --version` as UID 10001. Verify the final image ID and entrypoint in the output. The base digest and Python dependencies are pinned. Alpine security updates can change between builds.

## Run and save a report

```bash
set -o pipefail
bash final/section7/opensource-project/run.sh 2>&1 | tee final/section7/bandit-report.txt
echo "Review exit code: $?"
```

[run.sh](run.sh) contains the full Docker invocations. For an expanded trace, use `bash -x final/section7/opensource-project/run.sh`. Each run removes its container on exit. A read-only filesystem, a small temporary filesystem, resource limits, dropped capabilities and no new privileges limit what the scanner can do. The target mount is read-only and excludes the rest of the repository.

A Bandit exit code of 1 means findings may be present. [review.py](review.py) validates the JSON report and applies the policy described in the [section overview](../README.md). A passing review can still include a visible medium finding. Check the real counts before reporting them. The raw JSON can contain source snippets and is removed after review.

If the Section 3 container is running under its default name, verify its live port mapping with `docker port ia462-final 8080/tcp`. Otherwise inspect `grep -n -- '--publish' final/section3/run-hardened.sh` and describe this as a configuration check. Neither operation is needed for the scanner to run.
