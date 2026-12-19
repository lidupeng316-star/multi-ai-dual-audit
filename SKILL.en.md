---
name: multi-ai-dual-audit
description: When the executing AI agent is stuck (same problem failed 2-3 times, ~30 minutes without progress, or facing an irreversible architecture decision), package the problem and get blind parallel audits from two independent external AI CLIs (e.g. OpenAI Codex and Google Antigravity/Gemini), then decide disagreements by a minimal experiment instead of voting. Uses subscription quotas of the agent CLIs, not paid APIs.
---

# Multi-AI Dual Audit

A single AI agent easily gets stuck in its own reasoning loop. This skill adds two
independent auditors from *different model families* without turning them into a
free-form group chat (which only produces agreement and loops).

## Roles

- **Executor + dispatcher** (the agent running this skill): the only one who touches
  the user's machine, files and project. Builds the problem packet, calls the
  auditors, runs the deciding experiment, reports the conclusion.
- **Auditor A** (e.g. Codex / GPT): architecture audit — fundamental errors, missed
  edge cases, wrong assumptions.
- **Auditor B** (e.g. Antigravity `agy` / Gemini): second audit — explicitly tasked
  to argue against the current approach and propose an alternative route.
- **User**: decides only spending, direction, and final acceptance.

Auditors return text only. Their advice never overrides the user's standing rules
(no visible test windows, ask before spending, never kill the user's processes, etc.).

## When to trigger

- The same problem has failed 2–3 times, OR
- ~30 minutes without measurable progress, OR
- An irreversible architecture / design decision is about to be made.

Do not trigger for routine work — it burns subscription quota.

## Procedure

1. **Build a problem packet** (see `templates/problem-packet.md`): goal, hard
   constraints / red lines, current state, what was already tried and the exact
   results, evidence (logs, screenshots, metrics), acceptance criteria.
   Send the packet, not the whole chat history.
2. **Ask both auditors in parallel, blind.** Neither sees the other's answer, so
   they cannot anchor on each other. Use the scripts in `scripts/` or the CLI
   commands below. Ask each for: root-cause hypothesis, recommended fix,
   risks of that fix, and the smallest experiment that would prove it.
3. **Compare.** If they agree, implement. If they disagree, do not vote —
   run the smallest experiment that distinguishes the two hypotheses and let
   the evidence decide.
4. **Report back one round**: send the experiment result to the auditors for a
   confirmation pass if the outcome is ambiguous.
5. **Cap at 2–3 rounds per problem.** Still stuck after that: stop and report
   to the user with both opinions and the evidence so far.

## Calling the auditors (subscription quota, no API billing)

Chat subscriptions do not include API credit, but the vendors' own agent CLIs
run on the subscription. Use those:

- **Codex** (primary auditor; subscription quota, can read the whole project):
  `codex exec --model <model your account can use> --sandbox read-only --skip-git-repo-check -C <workdir> -`
  with the packet on stdin. Verify with `codex login status`
  ("Logged in using ChatGPT"). **The default model may not be available to
  your account** (observed: it errors out immediately) — always pass `--model`
  explicitly (e.g. `gpt-6-luna`, whatever your account actually supports).
  On Windows the binary may not be on PATH; it lives under
  `%LOCALAPPDATA%\OpenAI\Codex\bin\<hash>\codex.exe` (hash changes with
  updates — **the newest hash folder may be an empty update-staging folder;
  pick the one that actually contains `codex.exe`**). If the CLI cannot reach
  the vendor from a background/SSH session, set proxy env vars for the
  process: `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY`.
- **Antigravity CLI (`agy`)** (second auditor, when its quota is available):
  `agy --print "<packet>" --mode plan --sandbox --model <available tier> --dangerously-skip-permissions`.
  Note: its login credential is bound to the interactive desktop session on
  Windows — calling it from an SSH/service session reports "Please sign in",
  and an expired login needs re-authorization in the browser. Run it via a
  hidden interactive scheduled task
  (`LogonType Interactive`, `powershell -WindowStyle Hidden -ExecutionPolicy Bypass -File <script>`)
  and read the result from a file. See `scripts/ask-agy.ps1`.
- **Gemini CLI (`@google/gemini-cli`, fallback for small questions)**: the
  free personal-account login has been discontinued (it errors and tells you
  to migrate to Antigravity); the only route is a **free API key** from
  Google AI Studio: set `selectedType` to `gemini-api-key` in
  `~/.gemini/settings.json`, put the key in the `GEMINI_API_KEY` env var, and
  call with `--approval-mode yolo --skip-trust`. The free tier cannot sustain
  a full-project audit (see Pitfalls) — small questions / excerpts only.

Always run auditors read-only / plan mode: they advise, the executor acts.

## Pitfalls learned in practice

- Free-form multi-AI chat converges on polite agreement; blind parallel audits
  plus evidence-based tie-breaking is what actually helps.
- A problem packet without "what was already tried + exact results" gets you
  generic advice you have already ruled out.
- Long foreground SSH commands may be cut by tunnel timeouts (~60s); write the
  job to a file, run it in the background, poll the result file.
- Windows PowerShell execution policy may be `Restricted`; scheduled scripts
  need `-ExecutionPolicy Bypass` or they silently never run.
- Check which model tier the subscription actually gives the CLI (e.g. a
  starter quota may only expose the lightest model) and raise reasoning effort
  for real audits.
- **Codex `--sandbox read-only` cannot start a shell on some Windows
  machines** (exec runner pipe timeout; the auditor cannot read the project
  and just replies it cannot audit). Fallback: `--sandbox danger-full-access`
  plus a strict read-only / do-not-modify-any-file instruction in the packet,
  and verify afterwards that the workspace is unchanged. Keep read-only as
  the default; never auto-escalate.
- **Non-ASCII packet encoding**: Windows PowerShell 5.1 `Get-Content` needs
  explicit `-Encoding UTF8` for UTF-8 packets or the auditor gets mojibake;
  non-ASCII text inside a `.bat` file garbles or exits instantly — use English
  commands or feed the packet via `type <file>` on stdin, and run
  `chcp 65001` first in cmd.
- **PowerShell pipelines kill CLIs**: CLI progress on stderr is treated as a
  `NativeCommandError` and terminates the process. Use cmd redirection with
  stdout/stderr to separate files, plus a done-marker file to detect
  completion.
- **Background children started over SSH get killed by session cleanup**
  (they die after seconds, no done marker). Launch long jobs via an
  interactive scheduled task and poll the done file; **always poll for the
  result after launching** — failures are silent, and unchecked jobs look
  like they are still running.
- **`agy` models and quota**: the default / high tiers may return 403 (not
  entitled; unrelated to network region) — pass `--model` with a tier your
  account can use (e.g. `gemini-4-hydrogen-high`); headless tool permissions
  are auto-denied, so add `--dangerously-skip-permissions` together with the
  read-only packet constraint; the Starter Quota is tiny and smoke tests plus
  failed retries burn it fast — after a 429 the reset is measured in days, so
  do not retry repeatedly.
- **Gemini CLI free tier is very limited**: the default model may be over
  quota immediately, and the light model caps input at ~250k tokens/minute,
  which a single large source file blows through — no full-project audits,
  small questions / excerpts only. Older models may be retired for new users;
  the error message names the currently available model.
- **Network**: the browser reaching the vendor's site does not mean the CLI
  can; CLIs ignore the system proxy — set proxy env vars for the process or
  use a TUN-mode proxy.

## Optional: resident auditor side chats

If your agent supports multiple conversations / side chats, give each auditor a
resident side chat so the user can ask it directly and browse its exact words anytime:

- Side chat "Codex (GPT) audit": the user speaking there = asking Codex;
  "Antigravity (Gemini) audit" likewise.
- The main agent in that chat is a **relay**, not the answerer: it forwards the
  question (with a summary of the last few turns as context, since the CLIs are
  stateless) to the CLI and posts the CLI's **exact words** back with attribution —
  no rewriting, no impersonation, no added conclusions. It gives its own view only
  when explicitly asked, clearly separated.
- Report failures honestly (PC off, not signed in, quota exhausted, timeout);
  never pass off the main agent's own answer as the auditor's.
- Everyday Q&A goes through the side chats; a triggered formal dual audit still
  follows the protocol above (problem packet, blind parallel audits, experiment
  tie-break), and its process and conclusion can be mirrored into the side chats.
