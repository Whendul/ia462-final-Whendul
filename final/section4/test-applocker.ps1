# Evaluate the XML in memory only. This policy would also deny Windows utilities.
$ErrorActionPreference = 'Stop'
Import-Module AppLocker
$xml = Join-Path $PSScriptRoot 'applocker-policy.xml'
$exe = 'C:\Program Files\IA462\ReleaseCheck.exe'
$other = Join-Path $env:WINDIR 'System32\whoami.exe'
if (!(Test-Path -LiteralPath $exe)) { throw 'Missing ReleaseCheck.exe' }
$allowed = Test-AppLockerPolicy -XmlPolicy $xml -Path $exe -User Everyone
$blocked = Test-AppLockerPolicy -XmlPolicy $xml -Path $other -User Everyone
Get-FileHash -Algorithm SHA256 -LiteralPath $exe | Format-List Path, Hash | Out-String -Width 120
@($allowed, $blocked) | Format-Table FilePath, PolicyDecision -AutoSize | Out-String -Width 120
if ($allowed.PolicyDecision -ne 'Allowed' -or $blocked.PolicyDecision -ne 'DeniedByDefault') {
    throw 'Unexpected AppLocker decisions'
}
