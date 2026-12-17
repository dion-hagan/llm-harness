<#
.SYNOPSIS
    Dispatches a bounded coding or research task to a low-cost CCR (OpenRouter)
    or local Ollama (RTX 5090) Claude Code worker without touching your main
    Claude Max subscription session.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File C:\code\llm-harness\run-worker.ps1 `
        -Model deepseek -Cwd C:\code\my-repo -Task "Add unit tests for foo.py and run pytest"

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File C:\code\llm-harness\run-worker.ps1 `
        -Model local-qwen -PermissionMode plan -Cwd C:\code\my-repo -TaskFile C:\Temp\brief.md
#>
[CmdletBinding()]
param(
    [ValidateSet("deepseek", "glm", "glm-pro", "local-qwen")]
    [string]$Model = "deepseek",

    [string]$Task = "",

    [string]$TaskFile = "",

    [string]$Cwd = (Get-Location).Path,

    [ValidateSet("acceptEdits", "plan", "default")]
    [string]$PermissionMode = "acceptEdits",

    [int]$MaxTurns = 30,

    [string[]]$AllowedTools = @(
        "Read", "Edit", "Write", "Glob", "Grep",
        "Bash(python -m unittest *)",
        "Bash(python -m pytest *)",
        "Bash(pytest *)",
        "Bash(python scripts/check.py *)",
        "Bash(ruff *)",
        "Bash(deno task *)",
        "Bash(git status*)",
        "Bash(git diff*)",
        "PowerShell(python -m unittest *)",
        "PowerShell(python -m pytest *)",
        "PowerShell(pytest *)",
        "PowerShell(python scripts/check.py *)",
        "PowerShell(ruff *)",
        "PowerShell(deno task *)",
        "PowerShell(git status*)",
        "PowerShell(git diff*)"
    )
)

$ErrorActionPreference = "Stop"

if (-not $Task -and -not $TaskFile) {
    Write-Error "Provide either -Task or -TaskFile."
    exit 2
}

if ($TaskFile) {
    if (-not (Test-Path -LiteralPath $TaskFile)) {
        Write-Error "TaskFile not found: $TaskFile"
        exit 2
    }
    $promptText = Get-Content -LiteralPath $TaskFile -Raw -Encoding UTF8
} else {
    $promptText = $Task
}

if (-not (Test-Path -LiteralPath $Cwd)) {
    Write-Error "Working directory not found: $Cwd"
    exit 2
}

$ccrWrapper = Join-Path $env:APPDATA "claude-code-router\bin\ccr-claude-code-wrapper-claude-code.cmd"
$localConfigDir = Join-Path $env:USERPROFILE ".claude\worker-profiles\local-qwen"

$sw = [System.Diagnostics.Stopwatch]::StartNew()
Push-Location -LiteralPath $Cwd
try {
    $claudeArgs = @(
        "-p",
        "--permission-mode", $PermissionMode,
        "--max-turns", $MaxTurns.ToString(),
        "--output-format", "text"
    )
    if ($PermissionMode -ne "plan" -and $AllowedTools -and $AllowedTools.Count -gt 0) {
        $claudeArgs += @("--allowedTools", ($AllowedTools -join ","))
    }

    $filterNoise = {
        process {
            $line = $_.ToString()
            if ($line -match '^\[claude-code:unrecognized_model\]') { return }
            if ($line -match "We're changing auto mode to no longer charge for classifier") { return }
            Write-Output $line
        }
    }

    if ($Model -eq "local-qwen") {
        if (-not (Test-Path -LiteralPath $localConfigDir)) {
            New-Item -ItemType Directory -Path $localConfigDir -Force | Out-Null
        }
        $prevBaseUrl = $env:ANTHROPIC_BASE_URL
        $prevAuthToken = $env:ANTHROPIC_AUTH_TOKEN
        $prevApiKey = $env:ANTHROPIC_API_KEY
        $prevConfigDir = $env:CLAUDE_CONFIG_DIR
        $prevMaxCtx = $env:CLAUDE_CODE_MAX_CONTEXT_TOKENS
        $prevEap = $ErrorActionPreference
        try {
            $env:ANTHROPIC_BASE_URL = "http://127.0.0.1:11434"
            $env:ANTHROPIC_AUTH_TOKEN = "ollama"
            $env:ANTHROPIC_API_KEY = ""
            $env:CLAUDE_CONFIG_DIR = $localConfigDir
            $env:CLAUDE_CODE_MAX_CONTEXT_TOKENS = "60000"
            $ErrorActionPreference = "Continue"

            Write-Host "[worker] model=local-qwen (ollama/qwen4:35b-a3b) mode=$PermissionMode cwd=$Cwd" -ForegroundColor Cyan
            $promptText | & claude --model "qwen4:35b-a3b" @claudeArgs 2>&1 | & $filterNoise
            $exitCode = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
            $env:ANTHROPIC_BASE_URL = $prevBaseUrl
            $env:ANTHROPIC_AUTH_TOKEN = $prevAuthToken
            $env:ANTHROPIC_API_KEY = $prevApiKey
            $env:CLAUDE_CONFIG_DIR = $prevConfigDir
            $env:CLAUDE_CODE_MAX_CONTEXT_TOKENS = $prevMaxCtx
        }
    } else {
        if (-not (Test-Path -LiteralPath $ccrWrapper)) {
            Write-Error "CCR wrapper not found at $ccrWrapper. Open Claude Code Router and save your Open Router profile first."
            exit 2
        }

        $modelMap = @{
            "deepseek" = "OpenRouter/deepseek/deepseek-v4.1-flash[1m]"
            "glm"      = "OpenRouter/z-ai/glm-5.3-flash[1m]"
            "glm-pro"  = "OpenRouter/z-ai/glm-5.4"
        }
        $selectedModel = $modelMap[$Model]

        $prevEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = "Continue"
            Write-Host "[worker] model=$selectedModel mode=$PermissionMode cwd=$Cwd" -ForegroundColor Cyan
            $promptText | & $ccrWrapper --model $selectedModel @claudeArgs 2>&1 | & $filterNoise
            $exitCode = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
        }
    }
} finally {
    Pop-Location
    $sw.Stop()
    Write-Host "[worker] finished in $([math]::Round($sw.Elapsed.TotalSeconds, 1))s (exit=$exitCode)" -ForegroundColor DarkGray
}

exit $exitCode
