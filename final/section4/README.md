# Enterprise policy checks

[Section 4 policy checks](../../.github/workflows/section4-policy.yml) uses temporary Ubuntu and Windows runners. Push the policy files on the section4-enterprise-policy branch. After merging, use the manual workflow trigger to repeat the checks. Both jobs use read-only repository permissions.

## Linux

The Ubuntu job validates both identical copies of daemon.json.sample, which cover the two paths in the assignment. It leaves the running daemon configuration unchanged. The sample enables user namespace remapping, live restore, log rotation and no-new-privileges. It disables communication between containers on the default bridge and sets a default open-file limit. Test daemon-wide changes separately on a disposable host.

The job loads the ia462-final AppArmor profile and rebuilds the Section 3 image from source. The new build may have a different digest from the locally signed image. The launcher must attach the profile before the application can start. The job checks the host label of the actual service process, verifies the health endpoint and checks that Python cannot read the Alpine release file. The policy uses that harmless file as a test case. It also blocks sensitive files and restricts execution and writes.

Docker Bench runs directly from a pinned, checksum-verified upstream source archive on the disposable host. The report describes this runner. Inspect warnings, errors and any unusual identifiers before copying the report to the public repository. Preserve failures and identify redactions.

## Windows

The Windows job packages the Section 3 Flask routes with a Windows entry point. It binds only to loopback and uses a null user ID because Windows lacks the Linux effective UID. The executable is installed at C:\Program Files\IA462\ReleaseCheck.exe on the runner.

The standalone XML allows that single executable path for Everyone. Other EXE collection paths are denied by default. The rule assumes that only administrators can replace files in this installation directory. The hash in the test output identifies the tested build. The rule itself checks the path. Script, DLL, installer and packaged app collections are outside this EXE test.

**Do not import this XML on a workstation.** It would deny normal Windows programs. The job uses [Test-AppLockerPolicy](https://learn.microsoft.com/en-us/powershell/module/applocker/test-applockerpolicy) to evaluate the application and whoami.exe without installing the policy.

## Evidence

After both jobs pass, download section4-linux and section4-windows from the same workflow run. Place the reviewed docker-bench-report.txt, apparmor-check.txt and applocker-check.txt here. Capture the following expanded steps under screenshots/.

| Filename | Workflow step |
| --- | --- |
| 16-docker-bench.png | Run Docker Bench for Security |
| 17-applocker.png | Test AppLocker allow and default denial without applying policy |
| 18-apparmor-attached.png | Verify AppArmor attachment and application health |

See the [CIS control mapping](cis-mapping.md), [network isolation plan](network-segmentation.md) and [Docker AppArmor documentation](https://docs.docker.com/engine/security/apparmor/).
