# Release Check | IA 462 security assessment

## Reproduce

Start on a clean Ubuntu host with Git, curl and a running Docker Engine that your account can access. The build needs internet access. Leave host port 5080 free. Run these commands from a directory where you can create a fresh checkout.

```bash
git clone https://github.com/Whendul/ia462-final-Whendul.git
cd ia462-final-Whendul
./bootstrap.sh
docker build -t ia462-final:reproduce -f final/section3/Dockerfile final/
./final/section3/run-hardened.sh
curl -fsS http://127.0.0.1:5080/
curl -fsS http://127.0.0.1:5080/health
docker port ia462-final 8080/tcp
```

The [bootstrap script](bootstrap.sh) checks Docker access and required files. The first request should identify `release-check` and UID 10001. The second should return `{"status":"ok"}`. The expected host mapping is `127.0.0.1:5080`. Check the launch output for zero effective capabilities, `NoNewPrivs: 1`, `Seccomp: 2` and a read-only root filesystem.

If a check fails, inspect `docker logs --tail 30 ia462-final`. A warning about the custom AppArmor profile means that protection was not verified on this host. The [Section 4 test](section4/verify-linux.sh) requires an enforcing profile on a compatible Ubuntu host. After testing, remove only this instance with `docker stop ia462-final && docker rm ia462-final`.

## Executive summary

Release Check is a small Flask service that reports its runtime identity and health. I used it to answer a practical question for a mid-sized organization. Can a team tell which code went into a release, reject a risky change and limit what the service can do if someone compromises it?

The clearest test was a one-line change. In [PR #7](https://github.com/Whendul/ia462-final-Whendul/pull/7), I changed the declared Flask version from 3.1.3 to 2.0.0 and left the lock file intact. The image build passed. Dependency Review and the dependency audit both failed, blocking the merge. A team watching only the build would have missed the change. For the accepted release, the workflow scanned the tested image, generated two software inventories, verified its signature and checked that the provenance named the same image digest.

The local image also needed work. Trivy initially reported 31 HIGH findings in Alpine packages. After I updated the operating system packages and rebuilt, the repeat scan reported zero HIGH or CRITICAL findings. [Bandit](section7/bandit-report.txt) raised a separate concern about the application listening on all IPv4 interfaces. I kept the warning visible and checked how Docker publishes the service. The launcher limits the host endpoint to loopback.

I would keep this deployment limited to a lab or controlled pilot. The strongest evidence comes from the blocked change and the running container. Central monitoring remains a design, Windows application control was simulated, and a compromised build workflow could still sign a harmful image. Independent approval and verification at deployment are my first priorities.

## Ten priority threats

The assets at risk are developer access, build credentials, the release image and the hosts that run it. I ranked the scenarios by how far a compromise could spread and how directly it could affect a release. The first three can affect every consumer of an image. The remaining scenarios focus on host access, persistence and availability.

| Rank | Attack scenario and ATT&CK technique | What the project does | Remaining exposure |
| --- | --- | --- | --- |
| 1 | A contributor introduces a vulnerable dependency. [T1195.001 · Compromise Software Dependencies and Development Tools](https://attack.mitre.org/techniques/T1195/001/) | [Dependency Review](../.github/workflows/dependency-review.yml) checks PR changes. The [pipeline](../.github/workflows/security-pipeline.yml) audits both declarations and the hash lock. [PR #7 evidence](section5/screenshots/20-blocked-pr.png) shows both checks failing. | A newly compromised version may have a valid hash and no published advisory. |
| 2 | Someone substitutes an image in the registry. [T1525 · Implant Internal Image](https://attack.mitre.org/techniques/T1525/) | The [release workflow](../.github/workflows/security-pipeline.yml) checks the tested archive, signs the published digest and compares it to the [attestation subject](section5/attestations/provenance.intoto.jsonl). | A consumer can pull a mutable tag and skip verification. |
| 3 | Someone finds a committed credential and reuses it. [T1552.001 · Credentials In Files](https://attack.mitre.org/techniques/T1552/001/) | [Gitleaks](../.github/workflows/secret-scan.yml) flags recognizable secrets. The release job uses short-lived GitHub OIDC credentials for signing. | A public commit can expose a credential before the check finishes. Revoke any exposed credential immediately. |
| 4 | An attacker gains access to an administrator workstation and starts encoded PowerShell. [T1059.001 · PowerShell](https://attack.mitre.org/techniques/T1059/001/) | The [Sigma rule](section2/encoded-powershell.sigma.yml) identifies encoded switches in Sysmon Event 1. The [playbook](section6/incident-response.md) checks parent process and account activity. | An interpreter hosted inside another process may escape this rule. |
| 5 | An intruder maintains access by creating a local account. [T1136.001 · Local Account](https://attack.mitre.org/techniques/T1136/001/) | The [account rule](section2/local-account-creation.sigma.yml) flags Security Event 4720. The analyst checks the creator, approved provisioning records and later use of the account. | Detection alone leaves the account usable until someone responds. |
| 6 | An intruder uses stolen access to reach an Ubuntu host. [T1021.004 · SSH](https://attack.mitre.org/techniques/T1021/004/) | The [SSH configuration](section1/sshd_config.hardened) narrows login options. The [listener inventory](section1/osquery-listening_ports.txt) provides a baseline for reviewing unexpected services. | A stolen authorized key may work through the expected listener. |
| 7 | An intruder adds an SSH key for persistent access. [T1098.004 · SSH Authorized Keys](https://attack.mitre.org/techniques/T1098/004/) | [osquery](section1/hunt.sql) tracks key digests by user. The [key reuse hunt](section6/threat-hunting.md) looks for one digest appearing across unrelated accounts. | Snapshot comparisons can miss a key that is added and removed between polls. |
| 8 | An attacker adds a privileged executable. [T1548.001 · Setuid and Setgid](https://attack.mitre.org/techniques/T1548/001/) | The [Linux comparison](section1/osquery-diff.txt) exposes changes to privileged paths and modes. The [container launcher](section3/run-hardened.sh) prevents new privileges through execution. | An existing host binary could be replaced without changing its mode. |
| 9 | A compromised service tries to reach the Docker host. [T1611 · Escape to Host](https://attack.mitre.org/techniques/T1611/) | The [launcher](section3/run-hardened.sh) drops all capabilities, omits the daemon socket and applies [seccomp](section3/seccomp.json). The [AppArmor profile](section4/apparmor-ia462-final) adds restrictions when attached. | Containers still share a kernel. The custom profile was unavailable on local WSL. |
| 10 | A compromised process consumes resources meant for other services. [T1496.001 · Compute Hijacking](https://attack.mitre.org/techniques/T1496/001/) | The [runtime limits](section3/run-hardened.sh) cap one instance at half a CPU, 256 MiB of memory and 100 processes. | A process can still use its full allocation and degrade response times. |

**Coverage.** All 10 priority scenarios have at least one mapped defense or detection, giving 10/10 (100%) mapping coverage for this selected list. The [Section 6 matrix](section6/attack-matrix.md) documents 15 distinct techniques, including these ten. Mapping measures whether a control exists for a scenario. The lab did not test the prevention rate of every control or assess the entire Enterprise ATT&CK catalog.

## Cross-platform hardening matrix

| Topic | Ubuntu Linux | Windows | Docker on Linux |
| --- | --- | --- | --- |
| Kernel model | Linux separates user processes from kernel code. The WSL 2 environment uses a Linux kernel in a managed VM. | The NT kernel separates user-mode applications from kernel-mode services and drivers. | Processes share the Docker engine host's Linux kernel. Namespaces isolate views of resources and cgroups limit consumption. |
| Discretionary and mandatory access control | Owners, groups, mode bits and ACLs govern discretionary access. AppArmor adds mandatory policy for confined processes. | DACLs grant access to users and groups. Mandatory Integrity Control restricts access across integrity levels. AppLocker separately controls which programs may execute. | Numeric UIDs and file modes still apply. The app runs as UID 10001. The host can apply AppArmor. Seccomp filters system calls. |
| Auditing | Compare [baseline](section1/osquery-baseline.txt) and [after](section1/osquery-after.txt) snapshots. Use [Lynis](section1/lynis-report.txt) to identify remaining work. | Correlate [Security events](section2/security-events.json) for account activity with [Sysmon](section2/sysmon-events.json) process evidence. | The [app](app/app.py) records route, status and duration. Docker rotates JSON logs at 10 MB and retains up to three files. |
| Hardening standard and evidence | Review SSH and [PAM](section1/common-auth.hardened) against an Ubuntu CIS baseline. Lynis provides an audit snapshot. | Compare Defender, firewall, SMB and audit settings to the applicable Microsoft baseline or DISA STIG. The [AppLocker test](section4/test-applocker.ps1) evaluates a proposed rule offline. | The [CIS mapping](section4/cis-mapping.md) ties Docker Bench controls to image and runtime settings. The [daemon file](section4/daemon.json.sample) is a sample. |
| Privileged-process risk | Root, privileged binaries and kernel modules can affect the host. Review changes against the [hunt queries](section1/hunt.sql). | An elevated administrator or SYSTEM process can change policy or provision accounts. Investigate new accounts alongside process activity. | A non-root application limits process privileges. The host daemon can still be privileged. [Rootless mode](section3/rootless-setup.md) is documented separately. |
| Supply-chain risk | A compromised package source or deployment account could replace trusted code. Compare sensitive file hashes and investigate changes. | A replaced executable can inherit trust from its installation path. Protect write access to the approved directory and verify the publisher. | The [Dockerfile](section3/Dockerfile) pins the base digest and checks dependency hashes. Alpine upgrades can change across builds, so scan each new image. |

**What I verified.** In Section 3, the [initial scan](section3/trivy-before.txt) and [retest](section3/trivy-report.txt) cover the local build and its scan date. The [Section 5 release evidence](section5/evidence/image-reference.txt) identifies a separate registry artifact. Its signed digest applies to that artifact only. The Ubuntu runner exercised the custom AppArmor policy. The Windows runner evaluated the EXE policy without deploying it. The [central logging plan](section6/logging.md) and incident response exercise describe how I would investigate events across hosts.

## Learning-objective crosswalk

| Course objective | Sections | Evidence and what it demonstrates |
| --- | --- | --- |
| Apply enterprise patch and policy management for Docker Containers, including container hardening. | 3, 4, 5 | The [Dockerfile](section3/Dockerfile) applies Alpine updates. The [CIS mapping](section4/cis-mapping.md) documents runtime restrictions, and the [OPA tests](section5/opa-policy_test.rego) check whether unsafe Dockerfile changes are rejected. |
| Implement Windows and Linux best practices to protect against Supply Chain Attacks. | 1, 2, 4 | The [Linux inventory](section1/hunt.sql) records changes to access and sensitive files. [Sysmon configuration](section2/sysmonconfig.xml) provides Windows process visibility. The [AppLocker policy](section4/applocker-policy.xml) limits approved executable paths in the simulation. |
| Utilize Supply Chain Security Techniques across Windows, Linux, and Docker container environments. | 1, 2, 3, 4, 5, 6 | The [incident playbook](section6/incident-response.md) shows how to investigate unexpected workstation access. Linux baseline comparisons, the restricted [launcher](section3/run-hardened.sh) and [release controls](section5/README.md) address later points in the path to production. |
| Understand and integrate Software Bill of Materials (SBOM) into Docker Container workflows. | 3, 5 | Syft reads the tested Docker archive and produces [SPDX](section5/evidence/sbom.spdx.json) and [CycloneDX](section5/evidence/sbom.cdx.json) inventories. Either inventory can help identify affected releases when a new advisory appears. |
| Perform Vulnerability Management: scan, patch, and retest continuously using CI/CD techniques in GitHub. | 3, 5, 7 | The Alpine retest measured the effect of patching. [PR #7](https://github.com/Whendul/ia462-final-Whendul/pull/7) exercised the dependency checks. The [Bandit report](section7/bandit-report.txt) records the additional source review. |
| Apply Dependency Pinning, Version Control, and Hashing to reduce surprise supply chain attacks. | 3, 5, 7 | The [application lock](requirements.lock) includes package hashes. The [workflow](../.github/workflows/security-pipeline.yml) uses commit-pinned actions and compares archive checksums. The [Bandit builder](section7/opensource-project/build.sh) checks the upstream commit before exporting source. |
| Configure and manage third-party security scanners within a GitHub CI/CD pipeline. | 5, 6, 7 | [Infrastructure checks](../.github/workflows/iac-scan.yml) run Checkov and OPA. Trivy blocks HIGH and CRITICAL findings. [Bandit review](section7/opensource-project/review.py) fails on scan errors or unreviewed findings. The [ATT&CK matrix](section6/attack-matrix.md) records remaining gaps. |

### Why the Bandit warning matters

[PR #10](https://github.com/Whendul/ia462-final-Whendul/pull/10) added a source check before the pipeline saves the tested image. Bandit 1.9.4 scanned 35 lines and reported one medium [B104](https://bandit.readthedocs.io/en/latest/plugins/b104_hardcoded_bind_all_interfaces.html) at `app.py:47`. Waitress listens on `0.0.0.0:8080` inside the container. The launcher publishes that port on `127.0.0.1:5080` on the host. Those settings control different interfaces.

Bandit returned 1 because it found an issue. The review returned 0 because the specific Waitress call and the launcher's loopback setting matched the documented exception. A different deployment can change exposure. I would repeat the live port check whenever the launcher or network changes. The [integration notes](section7/integration-challenges.md) also explain how the pinned release version resolved the source packaging failure.

## What I would build next

1. **Require independent release review.** Assign owners to workflows, dependency locks and scanner exceptions. Test that the author cannot merge a workflow change without a second reviewer, even when checks pass.
2. **Verify at deployment.** Require a digest, the expected GitHub workflow identity and matching signed provenance before deployment. Test the policy with an unsigned image and an attestation for a different digest. Both should be rejected.
3. **Pilot continuous monitoring.** Connect one Ubuntu host, one Windows workstation and the service to the proposed collector. Replay the controlled account exercise and confirm that an analyst receives the correlated alert with the original records.
4. **Test platform enforcement on disposable hosts.** Validate an expanded AppLocker policy in audit mode before enforcing it on a test workstation. Require the AppArmor profile on the Linux deployment host and confirm the denied file read and successful health response together.
5. **Repeat the exposure test automatically.** Inspect the running container's actual port bindings in CI and fail if port 8080 is published beyond loopback. Reassess the B104 exception before introducing a reverse proxy or changing the network design.

## Technical references

[MITRE Enterprise ATT&CK](https://attack.mitre.org/matrices/enterprise/) · [Ubuntu AppArmor](https://ubuntu.com/server/docs/how-to/security/apparmor/) · [Windows access control](https://learn.microsoft.com/en-us/windows/security/identity-protection/access-control/access-control) · [Windows integrity levels](https://learn.microsoft.com/en-us/windows/win32/secauthz/mandatory-integrity-control) · [Docker Engine security](https://docs.docker.com/engine/security/) · [Docker port publishing](https://docs.docker.com/engine/network/port-publishing/)
