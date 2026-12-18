---
name: multi-ai-dual-audit
description: 当执行 AI agent 卡住时（同一问题失败 2–3 次、约 30 分钟无进展、或面临不可逆架构决定），把问题打包，并行盲审两个独立的外部 AI CLI（如 OpenAI Codex 与 Google Antigravity/Gemini），意见不一致时用最小实验裁决而不是投票。使用 agent CLI 的会员额度，不走付费 API。
---

# 多 AI 双审计

单个 AI agent 很容易卡在自己的推理循环里。这个 skill 引入两个来自**不同模型家族**的独立审计，同时避免把它们变成自由聊天群（那只会互相附和、绕圈）。

## 分工

- **执行者兼调度器**（运行本 skill 的 agent）：唯一能碰用户电脑、文件和工程的人。负责写问题包、调用审计、跑裁决实验、汇报结论。
- **审计 A**（如 Codex / GPT）：架构审计——根本性错误、漏掉的边界情况、错误假设。
- **审计 B**（如 Antigravity `agy` / Gemini）：第二审计——明确要求它反对当前方案、提出替代路线。
- **用户**：只裁决花钱、方向和最终验收。

审计只回文字。它们的意见永远不能越过用户的长期规则（如测试无可见窗口、花钱先问、绝不杀用户正在用的进程等）。

## 触发条件

- 同一问题已失败 2–3 次，或
- 约 30 分钟没有可量化的进展，或
- 即将做不可逆的架构/设计决定。

日常工作不要触发——那会白烧会员额度。

## 流程

1. **写问题包**（见 `templates/problem-packet.zh-CN.md`）：目标、红线/硬约束、现状、已试过什么及确切结果、证据（日志、截图、指标）、验收标准。发问题包，不发整包聊天记录。
2. **并行盲审两个审计。** 互看不见对方答案，无法互相锚定。用 `scripts/` 里的脚本或下面的 CLI 命令。要求每个审计给出：根因假设、推荐修法、该修法的风险、能证明它的最小实验。
3. **对比。** 一致就执行；不一致不投票——跑能区分两种假设的最小实验，让证据裁决。
4. **回传一轮**：实验结果仍含糊时，把结果发给审计做确认轮。
5. **每题最多 2–3 轮。** 仍卡住：停下来，带着双方意见和已有证据上报用户。

## 调用审计（会员额度，不走 API 计费）

聊天会员不含 API 额度，但厂商自家的 agent CLI 吃会员额度。用它们：

- **Codex**：`codex exec --sandbox read-only --skip-git-repo-check -C <工作目录> -`，问题包从 stdin 输入。用 `codex login status` 验证（应显示 "Logged in using ChatGPT"）。Windows 上二进制可能不在 PATH，在 `%LOCALAPPDATA%\OpenAI\Codex\bin\<hash>\codex.exe`（hash 随更新变，调用前现找最新）。后台/SSH 会话连不上厂商时，给进程设代理环境变量 `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY`。
- **Antigravity CLI（`agy`）**：`agy --print "<问题包>" --mode plan --sandbox`。注意：Windows 上它的登录凭据绑交互式桌面会话——从 SSH/服务会话调用会报 "Please sign in"。要用隐藏的交互式计划任务运行（`LogonType Interactive`，`powershell -WindowStyle Hidden -ExecutionPolicy Bypass -File <脚本>`），结果写文件再读回。见 `scripts/ask-agy.ps1`。

审计永远以只读/计划模式运行：它们出意见，执行者动手。

## 实测踩过的坑

- 多 AI 自由聊天只会礼貌地互相附和；盲审并行 + 证据裁决才是真正有用的。
- 问题包里不写「已试过什么 + 确切结果」，拿到的只会是你早就排除过的泛泛建议。
- SSH 前台长命令可能被隧道超时掐断（约 60 秒）；把任务写文件后台跑，轮询结果文件。
- Windows PowerShell 执行策略可能是 `Restricted`；计划任务脚本不带 `-ExecutionPolicy Bypass` 会静默不跑。
- 检查会员实际给 CLI 的模型档位（如入门额度可能只有最轻量模型），真审计时把推理强度拉高。
