# Two proactive hunts for persistence

These weekly hunts use the proposed [EndpointEvents schema](logging.md). They look for activity that can stay below short alert thresholds. The queries require historical data and a Kusto workspace. Neither hunt represents a confirmed intrusion in the lab.

## 1. Find a key that spreads slowly across Linux accounts

**Hypothesis.** Someone with access to one account could reuse a public key across other accounts over several days. One key addition per host might look routine. A matching digest across unrelated accounts gives me a reason to check who approved it.

I would group additions by SHA-256 digest over 30 days, then count distinct host and UID pairs. The inner summary collapses repeat observations for each pair. The outer summary counts pairs exactly. Initial inventory events must be removed during ingestion.

```kql
EndpointEvents
| where TimeGenerated >= ago(30d) and Source == "osquery"
| where QueryName == "authorized_keys" and Action == "added"
| where isnotempty(KeyDigest) and isnotempty(Computer) and isnotempty(Uid)
| summarize FirstSeen=min(TimeGenerated), LastSeen=max(TimeGenerated)
    by KeyDigest, Computer, Uid
| extend Account=strcat(Computer, "/", Uid)
| summarize Accounts=count(), SeenOn=make_set(Account, 50),
    First=min(FirstSeen), Last=max(LastSeen) by KeyDigest
| where Accounts >= 2
| order by Accounts desc
```

**Investigate.** Check provisioning tickets and key rotation records first. For an unexpected pair, compare the latest authorized_keys inventory with the [baseline](../section1/osquery-baseline.txt) and review sshd acceptance records after the first addition. Match the account and key fingerprint locally using the same digest format. Escalate an unapproved addition with subsequent access. Preserve fingerprints without exporting key material.

**Limits and validation.** Shared automation keys are a likely source of noise. Scope exceptions to the owner, approved hosts and an expiry date. One digest repeated on one UID and host should produce no result. The same digest added to a second UID should yield one row with Accounts equal to 2. Unique keys per victim and changes between polls can evade this hunt. [ATT&CK T1098.004](https://attack.mitre.org/techniques/T1098/004/)

## 2. Look for recurring PowerShell network activity

**Hypothesis.** A long-lived foothold may repeatedly launch encoded PowerShell from the same parent and contact a stable destination. I would look for recurrence even if each individual connection blends into normal administration.

This query joins Sysmon 1 and 3 on host and process GUID. A distinct process must contact the destination within ten minutes of starting on at least three different UTC days in a two-week window. Using an inner join keeps multiple connections from one process available for review.

```kql
let sys = EndpointEvents
    | where TimeGenerated >= ago(14d) and Source == "sysmon"
    | where isnotempty(Computer) and isnotempty(ProcessGuid);
let starts = sys
    | where EventID == 1
    | where Image endswith @"\powershell.exe" or Image endswith @"\pwsh.exe"
    | where CommandLine matches regex @"(?i)(^|\s)-(e|en|enc|encodedcommand)(\s|$)"
    | project Computer, ProcessGuid, Started=TimeGenerated, ParentImage, User;
sys
| where EventID == 3 and isnotempty(DestinationIp)
| project Computer, ProcessGuid, Connected=TimeGenerated, DestinationIp, DestinationPort
| join kind=inner (starts) on Computer, ProcessGuid
| where Connected between (Started .. Started + 10m)
| summarize Days=make_set(startofday(Started), 16), Processes=make_set(ProcessGuid, 100),
    First=min(Connected), Last=max(Connected)
    by Computer, User, ParentImage, DestinationIp, DestinationPort
| where array_length(Days) >= 3 and array_length(Processes) >= 3
| project Computer, User, ParentImage, DestinationIp, DestinationPort,
    ActiveDays=array_length(Days), First, Last, Processes
| order by ActiveDays desc
```

**Investigate.** Look up the parent executable, task schedule, script owner and approved management destinations. Pivot to 4104 script blocks and available DNS or proxy records in the same window. Inspect scripts as text only. Escalate a recurring unapproved parent and destination, especially if a new account also appears. Preserve event IDs and the timeline in a restricted case.

**Limits and validation.** Scheduled software deployment can repeat daily. A rotating destination or missing Sysmon network events can hide activity. Confirm event 3 collection before treating an empty result as meaningful. Three matching process and connection pairs on different days should yield a row. A different GUID or a connection 11 minutes after launch should drop that pair. The Section 2 PowerShell test alone cannot prove recurrence. [ATT&CK T1059.001](https://attack.mitre.org/techniques/T1059/001/) · [Kusto joins](https://learn.microsoft.com/en-us/kusto/query/join-operator)
