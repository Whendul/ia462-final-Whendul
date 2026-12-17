# Incident playbook | An unexpected Windows account after encoded PowerShell

**Decision to make.** Did an approved administrator provision this account, or does someone have a new way back into the workstation? Start a high-priority case when Sysmon 1 with an encoded argument precedes Security 4720 on one workstation by at most ten minutes. Escalate immediately for successful use of the new SID or unapproved membership in Administrators.

**Exercise boundary.** Section 2 deliberately generated PowerShell, user creation and a failed logon. These independent test records illustrate the evidence sources. Their record numbers alone cannot establish ordering across channels or a common actor. This is a tabletop response to a hypothetical unauthorized account. The public repository contains no live incident case files.

I use five working phases for this exercise, separating containment, eradication and recovery. Preparation supports Govern, Identify and Protect. Analysis maps to Detect, containment and eradication to Respond, and restoration to Recover. Lessons feed back into all five steps. This adapts [NIST SP 800-61 Rev. 3](https://csrc.nist.gov/pubs/sp/800/61/r3/final) and the [earlier incident handling guide](https://csrc.nist.gov/pubs/sp/800/61/r2/final) to the course format.

## 1. Preparation

The on-call analyst opens a restricted case and records UTC time, asset ID, reporter and ticket owner. Confirm workstation scope and an independent recovery account. Use elevated 64-bit Windows PowerShell 5.1 on the authorized host and keep the same session. The example uses the lab account. For a real alert replace the name and time with the actual target and event time. Store evidence on restricted encrypted storage outside Git.

```powershell
$ErrorActionPreference = 'Stop'
$Target = 'IA462Test'
$AlertTime = Get-Date
$Start = $AlertTime.AddMinutes(-30)
$EvidenceRoot = Read-Host 'Enter the existing restricted, encrypted case directory'
if (-not (Test-Path -LiteralPath $EvidenceRoot -PathType Container)) { throw 'Case directory unavailable' }
$Case = Join-Path $EvidenceRoot ("IA462-IR-" + [guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $Case | Out-Null
$Channels = @('Security','Microsoft-Windows-Sysmon/Operational','Microsoft-Windows-PowerShell/Operational')
Get-WinEvent -ListLog $Channels | Select-Object LogName,IsEnabled,RecordCount
Get-Service -Name 'Sysmon*' | Select-Object Name,Status
```

If a source is missing, record the gap and request the forwarded copy. Do not restart logging or overwrite evidence before collection.

## 2. Detection and analysis

Export the source logs first, space permitting. Preserve original files and transfer hashes to the case system with collector name, acquisition time and custody history. Work from copies. For a historical alert, use archived records if the local logs have rolled over.

```powershell
foreach ($Channel in $Channels) {
    $Path = Join-Path $Case (($Channel -replace '/', '-') + '.evtx')
    wevtutil.exe epl $Channel $Path
    if ($LASTEXITCODE -ne 0) { throw "Export failed for $Channel" }
}
Get-ChildItem -Path $Case -Filter '*.evtx' | Get-FileHash -Algorithm SHA256 |
    Export-Csv -Path (Join-Path $Case 'hashes.csv') -NoTypeInformation
$Events = Get-WinEvent -FilterHashtable @{
    Path = (Get-ChildItem -Path $Case -Filter '*.evtx').FullName
    Id = 1,3,4104,4624,4625,4688,4720,4732
    StartTime = $Start
    EndTime = $AlertTime.AddMinutes(30)
}
$Events | Sort-Object TimeCreated |
    Select-Object TimeCreated,LogName,Id,RecordId,Message | Format-List
```

Check the Sysmon image, parent, process GUID and user. Compare script block 4104 as text only. Match the 4720 creator and logon ID to the session, then pivot on TargetSid to logon 4624 and MemberSid in 4732. Confirm the local Administrators group SID S-1-5-32-544. A 4625 record means failure. Check its target name, status and source separately. Confirm the change ticket with the owner through a known channel. Close an exact approved match with the evidence. Escalate mismatches or unexplained activity.

## 3. Containment

The incident lead authorizes isolation through endpoint management while preserving a trusted management path. If active misuse is underway, isolate immediately and document which volatile evidence could not be captured. Confirm the local SID matches the 4720 target before disabling any account. Preview actions below leave accounts unchanged.

```powershell
$Account = Get-LocalUser -Name $Target
$Account | Select-Object Name,SID,Enabled,LastLogon
$RecordedSid = Read-Host 'Enter the exact TargetSid from the reviewed 4720 event'
if ($Account.SID.Value -ne $RecordedSid) { throw 'SID mismatch. Stop and investigate.' }
Get-LocalGroupMember -SID 'S-1-5-32-544' | Select-Object Name,SID
quser.exe
Disable-LocalUser -SID $Account.SID -WhatIf
```

Only the authorized responder should apply the reviewed disable action after checking the SID, recovery access and business impact. Confirm Enabled is false. Revoke active sessions separately and search other hosts for the same creator, command and parent. If the account is gone, preserve the historical SID and investigate remaining access.

## 4. Eradication

Identify scheduled tasks, services and startup changes created during the incident. Save suspicious definitions and hashes before cleanup. Review SYSTEM tasks too, since their owner can differ from the creator.

```powershell
Get-ScheduledTask | Select-Object TaskPath,TaskName,State,Principal,Actions
Get-CimInstance -ClassName Win32_Service | Select-Object Name,StartName,PathName
Get-CimInstance -ClassName Win32_StartupCommand | Select-Object Name,Location,User,Command
Remove-LocalUser -SID $Account.SID -WhatIf
```

The endpoint owner removes confirmed persistence under change control after preservation. Delete an unauthorized account only after checking ownership, dependencies and retention obligations. Rotate exposed credentials from a clean system. Reimage from a trusted base if administrative control or host integrity is uncertain.

## 5. Recovery and review

Use the original case SID and target name. If the workstation was rebuilt, restore the case variables in a trusted session before running these checks. Recheck protection, collection and approved administrators before reconnecting. A renamed account should still be found by its SID.

```powershell
Get-LocalUser | Where-Object { $_.SID.Value -eq $RecordedSid -or $_.Name -eq $Target } |
    Select-Object Name,SID,Enabled
Get-LocalGroupMember -SID 'S-1-5-32-544' | Select-Object Name,SID
Get-MpComputerStatus | Select-Object AntivirusEnabled,RealTimeProtectionEnabled
Get-WinEvent -ListLog $Channels | Select-Object LogName,IsEnabled,LastWriteTime
(Get-Date).ToUniversalTime()
```

The lead releases isolation after verifying that unauthorized access is gone, the endpoint owner can sign in, and a benign event reaches the collector. Monitor for 48 hours for new accounts or matching PowerShell activity. Re-isolate on recurrence. Within two business days document the root cause, time to detect and contain, evidence gaps and a named owner for the rule update. Replay the lab samples before accepting the change.

[Windows event export](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-5.1) · [Disable-LocalUser](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/disable-localuser?view=powershell-5.1) · [Remove-LocalUser](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/remove-localuser?view=powershell-5.1)
