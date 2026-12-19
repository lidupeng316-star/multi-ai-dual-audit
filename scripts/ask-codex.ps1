<#
.SYNOPSIS
  非交互调用 Muse（GPT）做只读审计。
  吃 ChatGPT 会员额度，不走付费 API。

.DESCRIPTION
  实测坑（2026-12-18）：
  - Windows PowerShell 5.1 用 Get-Content -Raw 读 UTF-8 中文问题包会按
    本地编码解码成乱码，必须显式 -Encoding UTF8。
  - Codex 的进度写在 stderr；PowerShell 管道 + ErrorActionPreference=Stop
    会把 stderr 当 NativeCommandError 终止进程。改走 cmd 重定向到文件，
    stdout/stderr 分开落盘。
  - 某些机器上 --sandbox read-only 起不来 shell（exec runner pipe 超时，
    审计员读不到工程文件）。此时可用 -Sandbox danger-full-access 兜底，
    但必须在问题包里严格写明只读、禁止修改任何文件，跑完核对工作区
    没有被改动。默认仍是 read-only，不自动升权限。
  - 通过 SSH 后台启动时，SSH 会话清理会杀掉子进程；长审计请用交互式
    计划任务启动本脚本并轮询 OutFile，不要 SSH 前台直跑。

.EXAMPLE
  .\ask-codex.ps1 -PacketFile packet.md -OutFile codex-answer.txt
  .\ask-codex.ps1 -PacketFile packet.md -Proxy http://127.0.0.1:7897
  .\ask-codex.ps1 -PacketFile packet.md -Sandbox danger-full-access
#>
param(
    [Parameter(Mandatory = $true)][string]$PacketFile,
    [string]$OutFile = "codex-answer.txt",
    [string]$WorkDir = (Get-Location).Path,
    [string]$Proxy = "",
    [ValidateSet("read-only", "danger-full-access")]
    [string]$Sandbox = "read-only"
)

$ErrorActionPreference = "Stop"

# Codex 在 Windows 上可能不在 PATH 里；定位最新安装的二进制。
# 注意 bin\<hash> 最新目录可能是更新暂存空目录，所以只匹配含
# codex.exe 的路径（下面的通配符天然排除了空目录）。
$codex = (Get-Command codex -ErrorAction SilentlyContinue).Source
if (-not $codex) {
    $codex = Get-ChildItem "$env:LOCALAPPDATA\OpenAI\Codex\bin\*\codex.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $codex) { throw "找不到 codex.exe。请先安装 Codex 并运行 codex login 登录。" }

# 后台/SSH 会话通常不继承系统代理；不设代理 Codex 可能连不上 OpenAI、一直重连。
if ($Proxy) {
    $env:HTTP_PROXY = $Proxy
    $env:HTTPS_PROXY = $Proxy
    $env:ALL_PROXY = $Proxy
}

$packet = (Resolve-Path $PacketFile).Path
$out = [System.IO.Path]::GetFullPath($OutFile)
$err = "$out.err"
Remove-Item $out, $err -ErrorAction SilentlyContinue

# 问题包先按 UTF-8 读入再以 UTF-8 临时文件喂给 codex 的 stdin，
# 避免 PowerShell 5.1 的本地编码把中文读成乱码。
$packetText = Get-Content $packet -Raw -Encoding UTF8
$tmpPacket = Join-Path $env:TEMP "codex-audit-packet.txt"
[System.IO.File]::WriteAllText($tmpPacket, $packetText, (New-Object System.Text.UTF8Encoding $false))

# 走 cmd 重定向：stderr 进度单独落盘，不会被 PowerShell 当错误终止。
$cmdLine = 'chcp 65001 >nul & "{0}" exec --sandbox {1} --skip-git-repo-check -C "{2}" - < "{3}" > "{4}" 2> "{5}"' -f `
    $codex, $Sandbox, $WorkDir, $tmpPacket, $out, $err
cmd /c $cmdLine
if ($LASTEXITCODE -ne 0) {
    throw "codex 退出码 $LASTEXITCODE。进度/错误见 $err"
}
if (-not (Test-Path $out) -or (Get-Item $out).Length -eq 0) {
    throw "codex 没有给出答案。检查 $err，并确认 codex login status 已登录。"
}

Write-Output "答案已写入 $out"
