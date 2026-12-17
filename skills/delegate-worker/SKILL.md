---
name: delegate-worker
description: Delegate bounded implementation, test-writing, refactoring, or codebase exploration tasks to low-cost OpenRouter (DeepSeek-V4.1-Flash / GLM-5.3-Flash / GLM-5.4) or local RTX 5090 (Qwen4-35B-A3B) Claude Code workers via run-worker.ps1. Use this to offload heavy token loops from the Claude Opus 5.5 orchestrator.
---

# Delegate to Low-Cost & Local Workers

Use `C:\code\llm-harness\run-worker.ps1` to offload bounded coding and research work from your Opus 5.5 orchestrator session without burning Claude API quota.

## When to Delegate vs. Keep in Opus 5.5

- **Delegate to a worker:**
  - Implementing a well-specified feature or bug fix once you have decided the design.
  - Writing or expanding unit/integration tests.
  - Mechanical multi-file refactors, renames, type annotations, lint/check fixes.
  - Broad codebase exploration, file summarization, or locating call sites (`-PermissionMode plan`).
- **Keep in Opus 5.5:**
  - Architecture, design trade-offs, and ambiguous requirements.
  - Hard cross-file root-cause debugging after a worker gets stuck.
  - Final `git diff` review, merge decisions, and anything touching secrets, billing, auth, or production.

## Choosing a Worker Model (`-Model`)

- `deepseek` (`deepseek-v4.1-flash`, OpenRouter) — **Default implementer.** Fastest, crispest tool-calling and clean diffs.
- `glm` (`glm-5.3-flash`, OpenRouter) — **Tenacious debugger / UI.** Great for stubborn logic bugs, messy legacy code, or multimodal/UI tasks.
- `glm-pro` (`glm-5.4`, OpenRouter) — **Heavy worker reasoning** when a task is too complex for Flash but doesn't need Opus 5.5.
- `local-qwen` (`qwen4:35b-a3b`, local RTX 5090 via Ollama, $0) — **Zero-cost fast worker** for read-only exploration (`-PermissionMode plan`), summaries, boilerplate, and quick edits.

## How to Write a Good Worker Brief (Critical)

Flash and local models perform near-frontier when given a sharp brief and wander when given a vague one. Always write the brief to a temporary file (e.g. `$env:TEMP\worker-brief.md`) and pass `-TaskFile` so multi-line prompts don't hit PowerShell escaping issues.

Every brief must include:
1. **Goal:** One-paragraph description of the exact change or question.
2. **Scope:** Exact file paths / directories to read or edit (and what NOT to touch).
3. **Conventions:** Relevant rules (e.g. LF line endings, no touching `.env`, specific test command).
4. **Verification:** Exact command the worker must run before finishing (e.g. `python -m unittest tests.test_foo`).
5. **Output:** Ask for a concise summary of files changed, verification results, and any blockers.

## Invoking a Worker

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\code\llm-harness\run-worker.ps1" `
  -Model deepseek `
  -Cwd "<repo-or-worktree-path>" `
  -PermissionMode acceptEdits `
  -MaxTurns 30 `
  -TaskFile "$env:TEMP\worker-brief.md"
```

For read-only research/exploration on the local 5090:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\code\llm-harness\run-worker.ps1" `
  -Model local-qwen `
  -Cwd "<repo-or-worktree-path>" `
  -PermissionMode plan `
  -MaxTurns 15 `
  -TaskFile "$env:TEMP\worker-brief.md"
```

## After the Worker Returns

Always inspect `git status` and `git diff` in the orchestrator before accepting or committing the worker's changes. If a worker fails twice on the same issue, escalate to `glm-pro` or take over directly in Opus 5.5.
