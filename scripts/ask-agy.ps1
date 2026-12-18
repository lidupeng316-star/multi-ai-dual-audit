<#
.SYNOPSIS
  非交互调用 Antigravity CLI（agy / Gemini）做只读审计。
  吃 Google 会员额度，不走付费 API。

.DESCRIPTION
  agy 的登录凭据绑在 Windows 交互式桌面会话上：从 SSH/服务会话调用
  会报 "Please sign in"，哪怕已经登录过。本脚本因此通过隐藏的交互式
  计划任务启动 agy，并轮询结果文件。

  前置条件：在普通终端里跑一次 `agy` 并用 Google 账号登录。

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
if (-not (Test-Path $agy)) { throw "在 $agy 找不到 agy.exe。请先安装 Antigravity CLI 并登录。" }

$packet = (Resolve-Path $PacketFile).Path
$out = [System.IO.Path]::GetFullPath($OutFile)
$err = "$out.err"
$runner = Join-Path $env:TEMP "agy-audit-runner.ps1"
Remove-Item $out, $err -ErrorAction SilentlyContinue

# 在交互式桌面会话里隐藏运行的执行脚本。
@"
`$packetText = Get-Content '$packet' -Raw
& '$agy' --print `$packetText --mode plan --sandbox > '$out' 2> '$err'
"@ | Out-File -Encoding utf8 $runner

$taskName = "AgyAuditOnce"
# 执行策略为 Restricted 时必须带 -ExecutionPolicy Bypass，
# 否则脚本会静默不跑。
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
    throw "agy 在 $TimeoutSec 秒内没有给出答案。检查 $err，并确认 agy 已登录。"
}
Write-Output "答案已写入 $out"
