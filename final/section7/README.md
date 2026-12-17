# Section 7 · Scanning the Flask service with Bandit

[Bandit](https://github.com/PyCQA/bandit) reviews Python source for common security mistakes. It parses each file into an abstract syntax tree and runs checks against its nodes. One check, B104, looks for a string that can indicate a service listening on every IPv4 interface. That makes it a useful way to connect a Python code review to the network settings in the Section 3 launch script.

The [upstream release](https://github.com/PyCQA/bandit/tree/1.9.4) is licensed under [Apache-2.0](https://github.com/PyCQA/bandit/blob/1.9.4/LICENSE). This project builds Bandit from that release and uses the existing Flask application as the scan target. The upstream code stays in a separate checkout. The Dockerfile, dependency locks, launcher and review policy live in [opensource-project](opensource-project/).

## Run from a fork

Use a Linux shell with Docker, Git, Bash, tar and Python 3. On Windows, use Ubuntu in WSL with Docker integration enabled. Run from the root of a checkout containing Sections 3 and 7.

```bash
bash final/section7/opensource-project/build.sh
bash final/section7/opensource-project/run.sh
```

The first command clones the pinned release into a temporary folder and builds the image. The second prints the version and scans `final/app` in a short-lived container. There is no web server or port to open. [Build instructions](opensource-project/README.md) cover manual cloning, the controlled troubleshooting run and evidence capture.

## What the pipeline checks

The Section 5 dependency audit checks installed package versions. Trivy examines the application image. Bandit adds a source review before the build job exports that image. The scanner gets a read-only mount of the app directory and no network access. The report stays visible in the job log. A scanner failure, an empty scan, a missing application file or an unreviewed finding stops the build.

The only reviewed exception is one medium B104 in the Waitress call on port 8080, conditional on the Section 3 launcher containing its loopback publishing line. The check is a narrow source comparison. Confirm the actual runtime mapping separately after deployment. See [integration challenges](integration-challenges.md) for the reasoning.

## Connect the workflow after testing

From the repository root, run the following once on the Section 7 branch.

```bash
python3 final/section7/opensource-project/connect.py
git diff -- .github/workflows/security-pipeline.yml final/section5/security-pipeline.yml
```

The helper inserts a step in both workflow copies between the Flask tests and `Save the tested image`. It stops if the copies differ. Review both diffs and include both files in the pull request. In GitHub Actions, open **Security pipeline → build → Build Bandit and scan the Flask source** to confirm the step ran. This step uses no signing credentials. The existing main-branch conditions for signing and provenance stay in place.

## Evidence to collect

- `screenshots/25-opensource-project.png` showing the actual version, target, finding counts, review and final result.
- `bandit-report.txt` from the local run. Keep the build and troubleshooting log for the separate Docker lab.
- [Video outline and submission checklist](walkthrough.md) for the separate lab and the shorter Section 7 segment of the final.
