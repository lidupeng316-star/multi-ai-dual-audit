<#
.SYNOPSIS
  Ask Antigravity CLI (agy / Gemini) for a read-only audit, non-interactively.
  Runs on the Google subscription quota, not the paid API.

.DESCRIPTION
  agy's login credential is bound to the interactive desktop session on
  Windows: calling it from an SSH/service session reports "Please sign in"
  even after a successful login. This script therefore launches agy through
  a hidden interactive scheduled task and polls a result file.

  Prerequisite: run `agy` once in a normal terminal and sign in with Google.

.EXAMPLE
  .\ask-agy.ps1 -PacketFile packet.md -OutFile agy-answer.txt
#>
param(
    [Parameter(Mandatory = $true)][string]$PacketFile,
    [string]$OutFile = "agy-answer.txt",
    [int]$TimeoutSec = 300
)

$ErrorActionPreference = "Stop"

$agy = "$env:USERPROFILE\.gemini\bin\agy.exe"
if (-not (Test-Path $agy)) { throw "agy.exe not found at $agy. Install Antigravity CLI and sign in first." }

$packet = (Resolve-Path $PacketFile).Path
$out = [System.IO.Path]::GetFullPath($OutFile)
$err = "$out.err"
$runner = Join-Path $env:TEMP "agy-audit-runner.ps1"
Remove-Item $out, $err -ErrorAction SilentlyContinue

# Runner executed inside the interactive desktop session, hidden.
@"
`$packetText = Get-Content '$packet' -Raw
& '$agy' --print `$packetText --mode plan --sandbox > '$out' 2> '$err'
"@ | Out-File -Encoding utf8 $runner

$taskName = "AgyAuditOnce"
# -ExecutionPolicy Bypass is required where the policy is Restricted,
# otherwise the script silently never runs.
$action = New-ScheduledTaskAction -Execute "powershell.exe" `
    -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$runner`""
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive
Register-ScheduledTask -TaskName $taskName -Action $action -Principal $principal -Force | Out-Null
try {
    Start-ScheduledTask -TaskName $taskName
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 5
        if ((Test-Path $out) -and (Get-Item $out).Length -gt 0) { break }
    }
} finally {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
}

if (-not (Test-Path $out) -or (Get-Item $out).Length -eq 0) {
    throw "agy produced no answer within $TimeoutSec s. Check $err and that agy is signed in."
}
Write-Output "Answer written to $out"
