# 多 AI 双审计（Multi-AI Dual Audit）

**一个执行者，两个盲审审计，证据裁决。**

简体中文 | [English](README.en.md)

单个 AI agent 很容易卡在自己的推理循环里：换着花样重试同一个错误想法，还汇报说有进展。这个 skill 给执行 agent 配两个来自不同模型家族的独立审计，并用一套严格协议防止它们只是互相附和。

## 怎么运作

```
                ┌─────────────┐    问题包     ┌──────────────┐
   卡住了？ ──► │   执行者    │ ────────────► │  审计 A      │（如 Codex/GPT）
                │  兼调度器   │ ────────────► │  审计 B      │（如 Gemini/agy）
                └──────┬──────┘  盲审、并行   └──────────────┘
                       │
              一致？ ──┴── 不一致？
                 │            │
              直接执行     最小裁决实验
                           → 证据说了算
```

- **触发条件**：同一问题失败 2–3 次、约 30 分钟无进展、或要做不可逆的架构决定。
- **发问题包，不发聊天记录**：目标、红线、现状、已试过什么及确切结果、证据、验收标准（模板见 [`templates/problem-packet.md`](templates/problem-packet.md)）。
- **盲审并行**：两个审计互看不见对方的答案，无法互相锚定。
- **不投票**：意见不一致时，用能区分两种假设的最小实验裁决。
- **轮次上限**：每题最多 2–3 轮，仍解决不了就带着双方意见和证据上报给人。
- **审计只出意见，执行者动手**：审计以只读/计划模式运行，永远不能越过用户的长期规则。

## 为什么用会员 CLI 而不是 API

ChatGPT、Gemini 的聊天会员**不含** API 额度，API 是单独按量计费的。但厂商自家的 agent CLI（OpenAI 的 **Codex**、Google 的 **Antigravity CLI `agy`**）吃的是会员额度。这个 skill 调用它们，双审计不花会员之外的钱。

## 仓库内容

| 路径 | 说明 |
| --- | --- |
| [`SKILL.md`](SKILL.md)（英文版 [`SKILL.en.md`](SKILL.en.md)） | 技能本体——放进你的 agent 技能目录即可 |
| [`templates/problem-packet.md`](templates/problem-packet.md) | 问题包模板（中文版） |
| [`scripts/ask-codex.ps1`](scripts/ask-codex.ps1) | 非交互调用 Codex（Windows，自动找最新二进制，可选代理） |
| [`scripts/ask-agy.ps1`](scripts/ask-agy.ps1) | 通过隐藏的交互式计划任务调用 `agy`（其登录凭据绑桌面会话） |

## 你需要什么

1. **一个能干活的主 AI（执行者）**：能在你的电脑上跑命令、能读技能/指令文件的 agent（如 Muse、Muse、Codex 等同类编程 agent）。实际干活的是它。
2. **两个不同厂商的审计 CLI**，各自用会员账号登录好：
   - OpenAI **Codex** CLI，用 ChatGPT 账号登录（`codex login`，用 `codex login status` 检查）。
   - Google **Antigravity CLI**（`agy`），用 Google 账号登录（在终端跑一次 `agy` 完成登录）。
   换成其他两家独立的 agent CLI 也行，协议不绑定这两家。
3. **网络能让这两个 CLI 连上厂商**。如果你走代理，CLI 可能需要代理环境变量或 TUN 模式代理；浏览器能打开厂商网站，不代表 CLI 能连上。

双审计主线不需要 API key、不按次付费：审计吃的是会员额度。（备选的 Gemini CLI 通道需要一个 AI Studio 免费 API key，见下「踩过的坑」；它只适合问小问题。）

## 快速上手（刚下载这个？）

1. 装好上面两个审计 CLI，各登录一次。
2. 把 `SKILL.md`交给你的主 AI：有技能目录就放进去，没有就把规则贴进它的长期指令文件（如 `AGENTS.md` / `MUSE.md`）。
3. 用 `scripts/` 里的脚本给每个审计发一句「只回复 OK」冒烟测试，确保两条通道都通，再等真需要时用。
4. 完成。下次主 AI 卡住（失败 2–3 次 / 约 30 分钟无进展 / 不可逆决定），它会按模板写问题包、盲审并行问两个审计、用最小实验裁决分歧。你只看结论。

## 可选：审计常驻旁聊

如果你的 agent 支持旁聊/多对话，可以给 Codex 和 Gemini 各开一个常驻旁聊：你在旁聊里打字提问，主 AI 把问题转给对应 CLI、把原话贴回来，方便随时查看每个审计员说过什么。规则见 SKILL.md「审计常驻旁聊」一节。

## 踩过的坑（实测）

- `agy` 从 SSH/服务会话调用会报「Please sign in」，哪怕已经登录过——凭据绑在交互式桌面会话上。提供的脚本用隐藏的交互式计划任务绕过这一点。
- Codex 在 Windows 上可能不在 PATH 里，后台会话里可能需要代理环境变量（`HTTP_PROXY`/`HTTPS_PROXY`/`ALL_PROXY`），否则会一直重连失败。
- PowerShell 执行策略为 `Restricted` 时，计划任务脚本会被静默拦截；要用 `-ExecutionPolicy Bypass`。
- 检查你的会员实际给 CLI 的模型档位——入门额度可能只有最轻量的模型。
- Codex 默认模型可能你的账号不支持（实测直接报错），须显式 `--model` 指定账号可用模型；`bin\<hash>` 最新目录可能是更新暂存的空目录，要选含 `codex.exe` 的。
- Codex `--sandbox read-only` 在部分 Windows 机器起不来 shell（审计读不到工程）；兜底 `danger-full-access` + 问题包严格只读、事后核对未改文件，默认不自动升权限。
- 中文问题包：PowerShell 5.1 读文件须 `-Encoding UTF8`；中文写进 `.bat` 会乱码/秒退，用英文或 `type` 文件喂 stdin，cmd 先 `chcp 65001`。
- PowerShell 管道会把 CLI 的 stderr 进度当错误杀进程；用 cmd 重定向分开落盘 + done 标记判完成。
- SSH 后台启动的子进程会被会话清理杀掉；长任务用交互式计划任务启动并轮询 done 文件，启动后必须查结果——失败是静默的。
- `agy` 默认/高档模型可能 403 无资格，须显式 `--model` 指定可用档；无头模式须 `--dangerously-skip-permissions`（配合只读约束）；Starter Quota 很少，429 后重置以天计，别反复重试；登录过期需浏览器重新授权。
- Gemini CLI（`@google/gemini-cli`）免费个人版登录已停服，只能用 AI Studio 免费 API key（`settings.json` 的 `selectedType=gemini-api-key` + `GEMINI_API_KEY` 环境变量，调用加 `--approval-mode yolo --skip-trust`）；免费层额度撑不起全工程审计（轻量模型每分钟输入 token 上限约 25 万，读大文件即爆），只适合小问题/摘录问答；旧模型可能对新用户下线，报错会提示可用模型名。
- 定位：Codex 吃会员额度、能读全工程，当主力；`agy` 额度回来当第二审计；Gemini 免费 key 只问小问题。
- 浏览器能开厂商网站 ≠ CLI 能连；系统代理 CLI 不认，需代理环境变量或 TUN 模式。

## 许可证

MIT
