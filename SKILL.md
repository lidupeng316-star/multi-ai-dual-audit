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

1. **写问题包**（见 `templates/problem-packet.md`）：目标、红线/硬约束、现状、已试过什么及确切结果、证据（日志、截图、指标）、验收标准。发问题包，不发整包聊天记录。
2. **并行盲审两个审计。** 互看不见对方答案，无法互相锚定。用 `scripts/` 里的脚本或下面的 CLI 命令。要求每个审计给出：根因假设、推荐修法、该修法的风险、能证明它的最小实验。
3. **对比。** 一致就执行；不一致不投票——跑能区分两种假设的最小实验，让证据裁决。
4. **回传一轮**：实验结果仍含糊时，把结果发给审计做确认轮。
5. **每题最多 2–3 轮。** 仍卡住：停下来，带着双方意见和已有证据上报用户。

## 调用审计（会员额度，不走 API 计费）

聊天会员不含 API 额度，但厂商自家的 agent CLI 吃会员额度。用它们：

- **Codex**（主力审计，吃会员额度、能读全工程）：`codex exec --model <账号可用模型> --sandbox read-only --skip-git-repo-check -C <工作目录> -`，问题包从 stdin 输入。用 `codex login status` 验证（应显示 "Logged in using ChatGPT"）。**默认模型可能账号不支持**（实测默认模型直接报错），须显式 `--model` 指定账号可用模型（如 `gpt-6-luna`，以你账号实际可用为准）。Windows 上二进制可能不在 PATH，在 `%LOCALAPPDATA%\OpenAI\Codex\bin\<hash>\codex.exe`（hash 随更新变；**最新 hash 目录可能是更新暂存的空目录，须选含 `codex.exe` 的那个**）。后台/SSH 会话连不上厂商时，给进程设代理环境变量 `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY`。
- **Antigravity CLI（`agy`）**（第二审计，额度回来时用）：`agy --print "<问题包>" --mode plan --sandbox --model <可用档位> --dangerously-skip-permissions`。注意：Windows 上它的登录凭据绑交互式桌面会话——从 SSH/服务会话调用会报 "Please sign in"；登录过期需在浏览器重新授权。要用隐藏的交互式计划任务运行（`LogonType Interactive`，`powershell -WindowStyle Hidden -ExecutionPolicy Bypass -File <脚本>`），结果写文件再读回。见 `scripts/ask-agy.ps1`。
- **Gemini CLI（`@google/gemini-cli`，备选小问题通道）**：免费个人版登录已停服（报错要求迁移 Antigravity），只能用 Google AI Studio 的**免费 API key**：`~/.gemini/settings.json` 设 `selectedType` 为 `gemini-api-key`，key 放 `GEMINI_API_KEY` 环境变量，调用加 `--approval-mode yolo --skip-trust`。免费层额度撑不起全工程审计（见下「坑」），只适合小问题/摘录问答。

审计永远以只读/计划模式运行：它们出意见，执行者动手。

## 实测踩过的坑

- 多 AI 自由聊天只会礼貌地互相附和；盲审并行 + 证据裁决才是真正有用的。
- 问题包里不写「已试过什么 + 确切结果」，拿到的只会是你早就排除过的泛泛建议。
- SSH 前台长命令可能被隧道超时掐断（约 60 秒）；把任务写文件后台跑，轮询结果文件。
- Windows PowerShell 执行策略可能是 `Restricted`；计划任务脚本不带 `-ExecutionPolicy Bypass` 会静默不跑。
- 检查会员实际给 CLI 的模型档位（如入门额度可能只有最轻量模型），真审计时把推理强度拉高。
- **Codex `--sandbox read-only` 在部分 Windows 机器起不来 shell**（exec runner pipe 超时，审计读不到工程、只回「无法审计」）。兜底：`--sandbox danger-full-access` + 问题包里严格写明只读、禁止修改任何文件，事后核对工作区未被改动。默认仍 read-only，不自动升权限。
- **中文问题包编码**：Windows PowerShell 5.1 `Get-Content` 读 UTF-8 中文须显式 `-Encoding UTF8`，否则乱码喂给审计员；中文直接写进 `.bat` 会乱码/秒退——用英文命令或 `type <文件>` 喂 stdin，cmd 先 `chcp 65001`。
- **PowerShell 管道会杀 CLI**：CLI 的 stderr 进度会被 PowerShell 当 `NativeCommandError` 终止进程。用 cmd 重定向、stdout/stderr 分开落盘，另写 done 标记文件判完成。
- **SSH 后台启动的子进程会被会话清理杀掉**（跑十几秒就没、done 标记不写）。长任务用交互式计划任务启动、轮询 done 文件；**启动后必须轮询结果，别启动完就不管**——失败是静默的，不查就以为在跑。
- **agy 模型与额度**：默认/高档模型可能返回 403 无资格（与网络地区无关），须显式 `--model` 指定账号可用档（如 `gemini-4-hydrogen-high`）；无头模式工具权限会被自动拒绝，须 `--dangerously-skip-permissions` 配合问题包只读约束；Starter Quota 很少，冒烟+失败重试烧得很快，429 后重置周期以天计，别反复重试。
- **Gemini CLI 免费层额度很低**：默认模型可能直接配额超限，轻量模型每分钟输入 token 上限约 25 万，读大文件即爆——全工程审计做不了，只问小问题/喂摘录。旧模型可能对新用户下线，报错信息会提示当前可用模型名，照着换。
- **网络**：浏览器能打开厂商网站 ≠ CLI 能连上；系统代理 CLI 不认，需给进程设代理环境变量，或开 TUN 模式代理。

## 可选：审计常驻旁聊

如果你的 agent 支持多对话/旁聊，可以给每个审计员开一个常驻旁聊，方便用户随时直接提问、翻看原话：

- 旁聊「Codex（GPT）审计」：用户在此发言 = 向 Codex 提问；旁聊「Antigravity（Gemini）审计」同理。
- 旁聊里的主 agent 是**转接员**，不是答题者：把问题（附本旁聊最近几轮问答摘要作上下文，因为 CLI 无状态）发给对应 CLI，把 CLI **原话**贴回并标明来源，不改写、不冒充、不替它补充结论；只有用户明确要求时才另起一段给出自己的判断并明确区分。
- 失败如实报（电脑关机、未登录、额度耗尽、超时），绝不用主 agent 自己的答案冒充审计员回复。
- 日常单问单答走旁聊；卡住触发的正式双审计仍按上面的协议（问题包、盲审并行、实验裁决），过程与结论可同步贴进旁聊留档。
