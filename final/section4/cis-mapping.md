# CIS Docker Benchmark mapping

This table uses the numbering in [Docker Bench for Security 1.6.0](https://github.com/docker/docker-bench-security/tree/154869da6418089decf7e1ab0cfca0e1cdfc5c49/tests). The scope is the Release Check application. The report also examines the temporary Ubuntu runner and any preinstalled images. A host warning requires review even when the application meets a control.

The [Dockerfile](../section3/Dockerfile) defines the image. The [launcher](../section3/run-hardened.sh) defines the container. The [runtime check](verify-linux.sh) inspects the running process and network. The daemon sample is a proposed host baseline and is excluded from the count of enforced controls.

| CIS | Control | Implementation and evidence |
| --- | --- | --- |
| 4.1 | Dedicated user | Dockerfile creates appuser and sets USER. The launcher runs id to check UID 10001. |
| 4.4 | Scan and patch | Section 3 records the Alpine upgrade in the Dockerfile and the before and after scans in trivy-before.txt and trivy-report.txt. These results apply to the Section 3 build. |
| 4.6 | Image health check | Dockerfile uses HEALTHCHECK to request /health on the loopback interface inside the container. |
| 4.9 | Controlled file copies | Dockerfile uses COPY for the dependency lock, virtual environment and application code. |
| 5.2 | AppArmor | The workflow loads apparmor-ia462-final. The runtime check requires the profile, checks the application PID label and tests a denied read. |
| 5.4 | Capabilities | The launcher drops ALL capabilities and displays CapEff from PID 1. |
| 5.5 | Privileged mode | The launcher uses standard unprivileged mode. The runtime check prints HostConfig.Privileged. |
| 5.6 | Host directories | The launcher uses a temporary filesystem for scratch data. The runtime check prints the container's host binds. |
| 5.8 | Unprivileged ports | The launcher maps host port 5080 to container port 8080. |
| 5.10 | Network namespace | The launcher joins ia462-final-bridge. The runtime check prints NetworkMode. |
| 5.11 | Memory | The launcher sets --memory 256m and displays the byte limit of 268435456. |
| 5.13 | Read-only root | The launcher uses --read-only and inspects ReadonlyRootfs. |
| 5.14 | Specific host interface | The launcher publishes on 127.0.0.1 only. The runtime check prints PortBindings. |
| 5.22 | Seccomp | The launcher loads the reviewed seccomp.json and checks PID 1 for seccomp filter mode 2. |
| 5.26 | Privilege escalation | The launcher sets no-new-privileges and prints NoNewPrivs for PID 1. |
| 5.29 | Process limit | The launcher sets --pids-limit 100 and displays PidsLimit. |
| 5.30 | Dedicated bridge | The launcher creates a project bridge and checks the driver and ICC option before startup. |
| 5.32 | Docker socket | The launcher omits host socket mounts. The runtime check displays host binds. |

The CPU quota limits the workload to half a CPU. Benchmark check 5.12 may separately evaluate relative scheduling priority. The score is a diagnostic result, not a certification.
