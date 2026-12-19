# Multi-AI Dual Audit

**One executor, two blind auditors, evidence decides.**

[简体中文](README.md) | English

A single AI agent gets stuck in its own reasoning loop surprisingly often: it
retries variations of the same wrong idea and reports progress. This skill
fixes that by giving the executing agent two independent auditors from
different model families — and a strict protocol so they don't just agree
with each other.

## How it works

```
                ┌─────────────┐   problem packet   ┌──────────────┐
   stuck? ────► │  Executor   │ ─────────────────► │ Auditor A    │ (e.g. Codex/GPT)
                │ + dispatcher│ ─────────────────► │ Auditor B    │ (e.g. Gemini/agy)
                └──────┬──────┘   blind, parallel  └──────────────┘
                       │
              agree? ──┴── disagree?
                 │            │
            implement    smallest deciding
                         experiment → evidence wins
```

- **Trigger**: same problem failed 2–3 times, ~30 min without progress, or an
  irreversible architecture decision.
- **Problem packet**, not chat history: goal, red lines, current state, what
  was tried and the exact results, evidence, acceptance criteria
  (template in [`templates/problem-packet.md`](templates/problem-packet.md)).
- **Blind parallel audits**: neither auditor sees the other's answer.
- **No voting**: disagreements are settled by the smallest experiment that
  distinguishes the hypotheses.
- **Round cap**: 2–3 rounds per problem, then escalate to the human with both
  opinions and the evidence.
- **Auditors advise, executor acts**: auditors run read-only / plan mode and
  can never override the user's standing rules.

## Why subscription CLIs instead of APIs

Chat subscriptions (ChatGPT, Gemini) do **not** include API credit — API use
is billed separately. But the vendors' own agent CLIs (OpenAI **Codex**,
Google **Antigravity CLI `agy`**) run on the subscription quota. This skill
calls those, so dual audits cost nothing beyond the memberships you already
have.

## What's in here

| Path | What |
| --- | --- |
| [`SKILL.md`](SKILL.md) | The skill itself — drop it into your agent's skills directory |
| [`templates/problem-packet.md`](templates/problem-packet.md) | Fill-in template for the audit request |
| [`scripts/ask-codex.ps1`](scripts/ask-codex.ps1) | Call Codex non-interactively (Windows, locates the newest binary, optional proxy) |
| [`scripts/ask-agy.ps1`](scripts/ask-agy.ps1) | Call `agy` via a hidden interactive scheduled task (its login is bound to the desktop session) |

## What you need

1. **An executing agent** that can run shell commands on your computer and
   read skill/instruction files (e.g. Muse, Muse, Codex, or any
   similar coding agent). This is the one that does the actual work.
2. **Two auditor CLIs from different model families**, each signed in with
   its subscription account:
   - OpenAI **Codex** CLI, signed in with your ChatGPT account
     (`codex login`; check with `codex login status`).
   - Google **Antigravity CLI** (`agy`), signed in with your Google account
     (run `agy` once in a terminal and complete the sign-in).
   Any other pair of independent agent CLIs works too — the protocol does
   not depend on these two specifically.
3. **Network access** for those CLIs to reach their vendors. If you are
   behind a proxy, the CLIs may need proxy env vars or a TUN-mode proxy;
   a browser being able to open the vendor's website does not prove the
   CLI can connect.

No API keys and no per-call billing for the main dual-audit route: the
auditors run on subscription quota. (The fallback Gemini CLI channel needs
a free AI Studio API key — see Pitfalls; it is only good for small
questions.)

## Quick start (just downloaded this?)

1. Install the two auditor CLIs above and sign in to each once.
2. Give `SKILL.md` to your executing agent: copy it into the agent's skills
   directory if it has one, otherwise paste its rules into the agent's
   standing instructions (e.g. `AGENTS.md` / `MUSE.md`).
3. Smoke-test each auditor with a trivial prompt ("Reply with exactly: OK")
   using the scripts in `scripts/`, so you know both channels work before
   you actually need them.
4. Done. Next time the agent is stuck (failed 2–3 times / ~30 min no
   progress / irreversible decision), it builds a problem packet from
   `templates/problem-packet.md`, asks both auditors blind and in parallel,
   and settles disagreements with a minimal experiment. You only see the
   conclusion.

## Optional: resident auditor side chats

If your agent supports side chats, give Codex and Gemini each a resident side
chat: you type a question there, the main agent relays it to the CLI and posts
the exact reply back, so you can browse what each auditor said anytime.
See "resident auditor side chats" in SKILL.en.md.

## Pitfalls (learned the hard way)

- `agy` called from SSH/service sessions reports "Please sign in" even after
  login — the credential is bound to the interactive desktop session. The
  provided script works around it with a hidden interactive scheduled task.
- Codex may not be on PATH on Windows and may need proxy env vars
  (`HTTP_PROXY`/`HTTPS_PROXY`/`ALL_PROXY`) from background sessions, otherwise
  it reconnects forever.
- PowerShell `Restricted` execution policy silently blocks scheduled scripts;
  use `-ExecutionPolicy Bypass`.
- Check the model tier your subscription actually exposes to the CLI — a
  starter quota may only include the lightest model.
- Codex's default model may not be available to your account (observed:
  immediate error) — pass `--model` explicitly; the newest `bin\<hash>`
  folder may be an empty update-staging folder, pick the one containing
  `codex.exe`.
- Codex `--sandbox read-only` cannot start a shell on some Windows machines
  (the auditor cannot read the project); fall back to
  `danger-full-access` plus a strict read-only packet instruction and verify
  nothing changed afterwards — never auto-escalate by default.
- Non-ASCII packets: PowerShell 5.1 needs `-Encoding UTF8` when reading
  files; non-ASCII inside `.bat` garbles or exits instantly — use English or
  feed via `type <file>` on stdin, `chcp 65001` first in cmd.
- PowerShell pipelines treat CLI stderr progress as a fatal error; use cmd
  redirection to separate files plus a done marker.
- Background children started over SSH are killed by session cleanup; launch
  long jobs via an interactive scheduled task, poll the done file, and always
  check the result — failures are silent.
- `agy` default/high model tiers may 403 (not entitled); pass `--model` with
  an available tier; headless mode needs `--dangerously-skip-permissions`
  (with the read-only constraint); the Starter Quota is tiny and a 429 reset
  takes days — do not retry repeatedly; expired logins need browser
  re-authorization.
- Gemini CLI (`@google/gemini-cli`) free personal login is discontinued; only
  a free AI Studio API key works (`selectedType=gemini-api-key` in
  `settings.json` + `GEMINI_API_KEY` env var, call with
  `--approval-mode yolo --skip-trust`). The free tier cannot sustain a
  full-project audit (light model ~250k input tokens/minute; one large file
  blows it) — small questions / excerpts only; retired models error with the
  name of the currently available one.
- Positioning: Codex on subscription quota reads the whole project and is the
  primary auditor; `agy` is the second auditor when its quota is back; the
  Gemini free key is for small questions only.
- Browser reaching the vendor site ≠ CLI can connect; CLIs ignore the system
  proxy — use proxy env vars or TUN mode.

## License

MIT
