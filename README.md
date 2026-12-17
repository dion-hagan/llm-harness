# llm-harness

Lightweight hybrid delegation harness for running a frontier **Claude Code (Opus 5.5)** orchestrator on a Claude Max subscription while offloading bounded coding, testing, and exploration loops to low-cost OpenRouter models (**DeepSeek-V4.1-Flash**, **GLM-5.3-Flash**, **GLM-5.4**) and local GPU models (**Qwen4-35B-A3B** via Ollama).

## Contents

- `run-worker.ps1` — Dispatches a task (`-Task` or `-TaskFile`) to an isolated worker profile (`deepseek`, `glm`, `glm-pro`, or `local-qwen`) without touching your global Claude Code subscription settings.
- `start-ollama-64k.ps1` — Configures Ollama with 64k context, Flash Attention, and `q8_0` KV cache for 32 GB GPUs (RTX 5090) and restarts Ollama.
- `skills/delegate-worker/SKILL.md` — Claude Code skill (install to `~/.claude/skills/delegate-worker/SKILL.md`) teaching the Opus 5.5 orchestrator when and how to delegate to workers.
- `prompts/smoke-test-orchestrator.md` — Copy-paste prompt for your top-level orchestrator to run a controlled first test of the worker harness.

## Quick Usage

```powershell
# OpenRouter worker (via Claude Code Router isolated profile)
powershell -NoProfile -ExecutionPolicy Bypass -File C:\code\llm-harness\run-worker.ps1 `
  -Model deepseek -PermissionMode acceptEdits -Cwd C:\code\my-repo -TaskFile "$env:TEMP\brief.md"

# Local RTX 5090 worker (Ollama qwen4:35b-a3b)
powershell -NoProfile -ExecutionPolicy Bypass -File C:\code\llm-harness\run-worker.ps1 `
  -Model local-qwen -PermissionMode plan -Cwd C:\code\my-repo -Task "Summarize the repo architecture."
```
