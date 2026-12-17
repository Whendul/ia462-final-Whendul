# Logging design for Release Check

I would answer two questions from one timeline. Did someone change access to a host, and did the application behave differently afterward? The lab captured snapshots and event exports. The collectors, central storage and alerts below are a design for continuous monitoring. I did not deploy a SIEM.

```mermaid
flowchart LR
    L["Ubuntu<br/>journald and osquery"] --> A["Linux collector"]
    D["Docker json-file<br/>stdout and stderr"] -->|Docker logs API| A
    W["Windows<br/>Security, Sysmon, PowerShell"] --> B["Windows Event Log agent"]
    A -->|mTLS| C["Private ingest gateway<br/>UTC, normalization, deduplication"]
    B -->|mTLS| C
    C --> S["SIEM<br/>EndpointEvents and AppEvents"]
    S --> R["Sigma matches and hunts"]
    R --> I["Analyst queue or on-call page"]
    S --> V["Encrypted archive"]
```

## What I would collect

| Stream | Driver and transport | Fields kept for analysis |
| --- | --- | --- |
| Ubuntu authentication and kernel | Read systemd journal entries for sshd, sudo, PAM and the kernel with a host agent. | UTC, host ID, unit, process ID, priority, result, masked user and source identifier, policy denial |
| Ubuntu inventory | Schedule the [Section 1 queries](../section1/hunt.sql) in osqueryd every five minutes. Use the filesystem logger and tail its differential JSON results. | Query name, action, host identifier, Unix time, UID, key digest, binary path, permissions, module name or watched path and hash |
| Windows | Use an Event Log agent with per-channel bookmarks. Read Security 4624, 4625, 4688, 4720 and 4732, Sysmon Operational 1 and 3, and PowerShell Operational 4104. | Computer, channel, event and record IDs, creator, target SID and name, logon type, source, image, parent, process GUID, command line, destination, script block ID |
| Release Check | The [launcher](../section3/run-hardened.sh) uses Docker json-file, 10 MB per file and three files. A restricted host service streams stdout and stderr through the logs API. | Container ID, image digest when available, stream and Docker timestamp plus [app JSON](../app/app.py) fields time, service, route, method, status and duration_ms |

The app records endpoint names such as `health` and `index`. I would keep unmatched requests under `unknown`. I would never add request bodies, tokens or query strings to the index. Treat non-JSON stderr as restricted diagnostic text. Keep Docker socket access away from the app and general-purpose collectors. The host service must expose only the approved log stream. Local rotation limits disk use and can lose data during a long outage.

## How events become searchable

1. Send batches over mutual TLS using one certificate per collector. Buffer up to 256 MiB on encrypted local storage during disconnects, retry with backoff and alert at 80% utilization. Record dropped counts. A missing heartbeat for ten minutes creates a high-priority monitoring ticket.
2. Normalize event time to UTC in `TimeGenerated`, preserve ingestion time separately and flag clock drift over two minutes. Scope `Computer` to a stable asset ID. Deduplicate Windows events using computer, channel, record ID and source timestamp. Deduplicate osquery by asset, query, epoch, counter, action and row digest.
3. In the proposed Kusto table `EndpointEvents`, use string columns for Computer, Source, QueryName, Action, Uid, KeyDigest, Image, ParentImage, CommandLine, ProcessGuid, DestinationIp and User. EventID and DestinationPort are integers. Keep native Sigma fields such as TargetUserName and IpAddress. Set Source to `osquery`, `journal`, `security`, `sysmon` or `powershell`. Map osquery name, action, columns.uid and columns.key_digest to QueryName, Action, Uid and KeyDigest. The first inventory establishes the baseline. Suppress initial additions after onboarding or a query reset.
4. Apply the [Sigma rules](queries/) at ingest on the designated streams before masking command arguments. Restrict raw scripts and command lines to responders. In the hunt view retain executable names and switches but replace argument values. Tokenize user and source identifiers consistently for joins. Store request events separately in `AppEvents` and join only through a time-bounded host-to-container inventory. Host proximity alone cannot attribute a web request to a Windows user.

## Alert decisions

| Priority | Trigger | First action |
| --- | --- | --- |
| Low | One [4625 failure](queries/failed-logon.sigma.yml) or [4720 creation](queries/account-created.sigma.yml) on a workstation | Retain for correlation. Check provisioning approval for a new SID. |
| Medium | One [encoded command](queries/encoded-command.sigma.yml), one [new SSH key](queries/linux-key-added.sigma.yml) after initialization, or five failures for the same host, target and source in five minutes | Create a ticket for review within four hours. Keep missing source addresses in a local-only group. |
| Medium | At least five HTTP 5xx results in five minutes for one container, excluding health probes | Check application errors and the deployed digest against the release record. |
| High | Unapproved 4720 or encoded PowerShell followed by 4720 on the same host within ten minutes | Page within 15 minutes. Use the [account playbook](incident-response.md) to verify the creator and time sequence. |
| Critical | A high-priority creation followed within 30 minutes by a successful logon or local Administrators addition for the same new SID | Page immediately. Assign an incident lead and preserve evidence before remediation. |

Group repeated alerts for the same host, rule and target for 15 minutes, keeping first and last time and count. Escalation always opens a notification. A proposed SOAR workflow would attach the change ticket, host owner and matching records. A human approves containment.

## Retention and checks

Keep searchable endpoint events for 30 days and archive them through day 180. Keep application logs for 14 days searchable and through day 90 in the archive. Expire restricted raw command text after seven days unless an incident hold applies. Keep case summaries and evidence hashes for one year. Encrypt storage, audit access and test a sample restore monthly. Keep private logs outside the public repository.

I would test the Windows mapping against the [Section 2 verification](../section2/screenshots/12b-sigma-verification.png) and [failed logon](../section2/screenshots/11f-failed-logon.png). The expected records are Sysmon 890611 and Security 679861 and 679881. The exported JSON may omit raw detection fields. For Linux, replay added authorized_keys rows from the [snapshot diff](../section1/osquery-diff.txt) as normalized additions, excluding the diff header. Compare results with approved maintenance and confirm an unchanged snapshot stays quiet. The two Section 2 rules are references for the same behaviors. I would deploy only one version per behavior to avoid duplicate tickets.

## Technical references

[Docker JSON logging](https://docs.docker.com/engine/logging/drivers/json-file/) · [osquery result logging](https://osquery.readthedocs.io/en/stable/deployment/logging/) · [Sysmon event fields](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon) · [Sigma rule specification](https://sigmahq.io/sigma-specification/specification/sigma-rules-specification.html)
