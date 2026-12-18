<#
.SYNOPSIS
  非交互调用 Muse（GPT）做只读审计。
  吃 ChatGPT 会员额度，不走付费 API。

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

# Codex 在 Windows 上可能不在 PATH 里；定位最新安装的二进制。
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

Get-Content $PacketFile -Raw |
    & $codex exec --sandbox read-only --skip-git-repo-check -C $WorkDir - |
    Out-File -Encoding utf8 $OutFile

Write-Output "答案已写入 $OutFile"
