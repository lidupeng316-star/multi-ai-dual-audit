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

- **Codex**: `codex exec --sandbox read-only --skip-git-repo-check -C <workdir> -`
  with the packet on stdin. Verify with `codex login status`
  ("Logged in using ChatGPT"). On Windows the binary may not be on PATH; it
  lives under `%LOCALAPPDATA%\OpenAI\Codex\bin\<hash>\codex.exe` (hash changes
  with updates — locate the newest at call time). If the CLI cannot reach the
  vendor from a background/SSH session, set proxy env vars for the process:
  `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY`.
- **Antigravity CLI (`agy`)**: `agy --print "<packet>" --mode plan --sandbox`.
  Note: its login credential is bound to the interactive desktop session on
  Windows — calling it from an SSH/service session reports "Please sign in".
  Run it via a hidden interactive scheduled task
  (`LogonType Interactive`, `powershell -WindowStyle Hidden -ExecutionPolicy Bypass -File <script>`)
  and read the result from a file. See `scripts/ask-agy.ps1`.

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
