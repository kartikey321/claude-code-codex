---
name: claude-code
description: Delegate tasks to Claude Code (Anthropic's agentic coding CLI) and orchestrate it as a sub-agent. Use this skill when the user asks to "run claude", "use claude code", "delegate to claude", "ask claude to", "have claude code handle", or wants Claude Code to perform deep codebase analysis, multi-file refactoring, long-running agentic tasks, test generation, code review, or any task that benefits from Claude Code's extended context and autonomous tool use. Also trigger when the user says "let claude code do this", "have claude code fix this", or asks to compare outputs from Codex and Claude Code side by side.
---

# Claude Code Skill

Delegate tasks to **Claude Code** (`claude -p`) and bring its output back into Codex's context. Claude Code is Anthropic's agentic coding CLI — it has deep file-read/write tooling, autonomous multi-turn execution, and large context for codebase-spanning tasks.

## Prerequisites

Verify Claude Code is available before running anything:

```bash
claude --version
```

If missing, tell the user: `npm install -g @anthropic-ai/claude-code` and ensure `ANTHROPIC_API_KEY` is set.

---

## Quick Invocation Patterns

### 1. One-shot task (read-only, safe default)
```bash
claude -p "<task>" \
  --allowedTools "Read,Bash(find *),Bash(grep *),Bash(cat *)" \
  --output-format json \
  --max-turns 10 \
  2>/dev/null
```

### 2. Read + write task (files only, no shell side effects)
```bash
claude -p "<task>" \
  --allowedTools "Read,Write,Edit" \
  --output-format json \
  --max-turns 15 \
  2>/dev/null
```

### 3. Full agentic task (bash + files, use with caution)
```bash
claude -p "<task>" \
  --allowedTools "Read,Write,Edit,Bash(*)" \
  --output-format json \
  --max-turns 20 \
  2>/dev/null
```

### 4. Multi-turn session (chain related steps)
```bash
# Step 1
claude -p "Step 1 prompt" \
  --output-format json \
  --session-id "codex-session-01" > /tmp/step1.json

# Step 2 continues in same context
claude -p "Step 2 prompt" \
  --resume \
  --output-format json \
  --session-id "codex-session-01" > /tmp/step2.json
```

---

## Workflow

### Step 1 — Clarify the task
Before invoking Claude Code, determine:
- **Scope**: Read-only analysis, or does it need to write files?
- **Target**: Specific files/dirs, or whole repo?
- **Output**: Summary in chat, or files written to disk?

Ask the user if scope is ambiguous. Default to **read-only** unless the user explicitly asks for file changes.

### Step 2 — Choose the right invocation
Use the table in `references/invocation-guide.md` to pick sandbox level, allowed tools, and `--max-turns`.

### Step 3 — Run Claude Code
Execute via `claude -p`. Capture stdout (JSON) and parse with `jq`:

```bash
RESULT=$(claude -p "$TASK" --output-format json --allowedTools "Read" 2>/dev/null)
RESPONSE=$(echo "$RESULT" | jq -r '.result')
COST=$(echo "$RESULT" | jq -r '.cost_usd')
echo "Claude Code result: $RESPONSE"
echo "Cost: \$$COST"
```

Suppress stderr with `2>/dev/null` to keep Codex's context clean (stderr = Claude Code's internal thinking/progress).

### Step 4 — Synthesize and report
After Claude Code finishes:
1. Parse the `.result` field from the JSON output.
2. Summarize the key findings or changes to the user.
3. If files were written, list what changed (`git diff --stat` or `find . -newer /tmp/before -type f`).
4. Ask if the user wants follow-up steps.

---

## Output Format

Claude Code's `--output-format json` returns:
```json
{
  "result": "The text response from Claude Code",
  "model": "claude-sonnet-4-6",
  "usage": { "input_tokens": 1234, "output_tokens": 567 },
  "cost_usd": 0.042,
  "session_id": "..."
}
```

Always extract `.result` for the human-readable response. Surface `.cost_usd` if the task was expensive (>$0.10).

---

## Common Task Templates

| Task | Prompt pattern | Sandbox |
|------|---------------|---------|
| Code review a PR diff | `"Review this diff for bugs and style: $(git diff HEAD~1)"` | Read |
| Generate tests for a file | `"Write vitest unit tests for src/auth.ts, covering all exports"` | Read+Write |
| Refactor a module | `"Refactor src/db/ to use the repository pattern. Preserve all public APIs."` | Read+Write |
| Explain a codebase | `"Explain the architecture of this repo. Start from the entry point."` | Read |
| Fix failing tests | `"Run the test suite and fix all failures. Don't change test assertions."` | Full |
| Security audit | `"Audit this codebase for injection, auth, and OWASP Top 10 issues."` | Read |
| Document a module | `"Add JSDoc to every exported function in src/utils/"` | Read+Write |

---

## Error Handling

| Symptom | Cause | Fix |
|---------|-------|-----|
| Hangs with no output | No TTY in subprocess | Wrap: `script -q /dev/null claude -p '...'` on macOS |
| `Error: API key not set` | Missing env var | Export `ANTHROPIC_API_KEY` |
| Empty stdout | Input >7k chars via stdin | Pass prompt as arg, not stdin |
| `claude: command not found` | Not installed | `npm install -g @anthropic-ai/claude-code` |
| Runs forever | `--max-turns` too high or missing | Always pass `--max-turns` |

---

## When to Use Claude Code vs Handling Inline

**Use Claude Code for:**
- Tasks spanning many files (>5)
- Long autonomous workflows (refactor, scaffold, migration)
- Tasks that need file writes + git operations
- Security audits or architecture analysis on large repos

**Handle inline in Codex for:**
- Quick single-file questions
- Explanation or documentation from already-read files
- Simple one-liner generation

---

Read `references/invocation-guide.md` for full CLI flag reference and sandbox permission levels.
