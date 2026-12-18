<#
.SYNOPSIS
  Ask Muse (GPT) for a read-only audit, non-interactively.
  Runs on the ChatGPT subscription quota, not the paid API.

.EXAMPLE
  .\ask-codex.ps1 -PacketFile packet.md -OutFile codex-answer.txt
  .\ask-codex.ps1 -PacketFile packet.md -Proxy http://127.0.0.1:7897
#>
param(
    [Parameter(Mandatory = $true)][string]$PacketFile,
    [string]$OutFile = "codex-answer.txt",
    [string]$WorkDir = (Get-Location).Path,
    [string]$Proxy = ""
)

$ErrorActionPreference = "Stop"

# Codex may not be on PATH on Windows; locate the newest installed binary.
$codex = (Get-Command codex -ErrorAction SilentlyContinue).Source
if (-not $codex) {
    $codex = Get-ChildItem "$env:LOCALAPPDATA\OpenAI\Codex\bin\*\codex.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $codex) { throw "codex.exe not found. Install Codex and run 'codex login' first." }

# Background/SSH sessions often do not inherit the system proxy; without it
# Codex may fail to reach OpenAI and reconnect forever.
if ($Proxy) {
    $env:HTTP_PROXY = $Proxy
    $env:HTTPS_PROXY = $Proxy
    $env:ALL_PROXY = $Proxy
}

Get-Content $PacketFile -Raw |
    & $codex exec --sandbox read-only --skip-git-repo-check -C $WorkDir - |
    Out-File -Encoding utf8 $OutFile

Write-Output "Answer written to $OutFile"
