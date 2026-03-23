# Claude Code Invocation Guide

Complete reference for calling `claude -p` from within Codex.

---

## Sandbox Levels

| Level | `--allowedTools` value | Use when |
|-------|----------------------|----------|
| **Read-only** | `"Read,Bash(find *),Bash(grep *),Bash(cat *),Bash(git log *),Bash(git diff *)"` | Analysis, review, explanation |
| **Read + Write** | `"Read,Write,Edit"` | Code generation, docs, test writing |
| **Read + Write + Git** | `"Read,Write,Edit,Bash(git add *),Bash(git commit *)"` | Patch application, auto-commit |
| **Full Agentic** | `"Read,Write,Edit,Bash(*)"` | Migrations, scaffold, build+fix loops |

Default: **Read-only**. Escalate only when user explicitly asks for writes.

---

## Key CLI Flags

| Flag | Description | Default |
|------|-------------|---------|
| `-p "<prompt>"` | Non-interactive mode. Required for scripting. | — |
| `--output-format json` | Returns structured JSON (recommended) | `text` |
| `--output-format text` | Plain text output | — |
| `--output-format stream-json` | Streaming JSON (for real-time display) | — |
| `--allowedTools "<list>"` | Comma-separated tool permissions | All tools (prompts) |
| `--max-turns <n>` | Cap agent iterations | Unlimited |
| `--session-id "<id>"` | Named session for multi-turn | Auto |
| `--resume` | Continue the named/last session | — |
| `--bare` | Skip MCP, hooks, skills, CLAUDE.md auto-discovery | Off |
| `--append-system-prompt "<text>"` | Append to default system prompt | — |
| `--system-prompt "<text>"` | Replace default system prompt entirely | — |
| `--verbose` | Show debug info (useful for troubleshooting) | Off |

---

## JSON Output Schema

```json
{
  "result": "string — Claude Code's final response text",
  "model": "string — model ID used",
  "usage": {
    "input_tokens": 1234,
    "output_tokens": 567,
    "total_tokens": 1801
  },
  "cost_usd": 0.042,
  "session_id": "string — use with --resume for multi-turn",
  "stop_reason": "end_turn | max_turns | tool_use"
}
```

Parse with `jq`:
```bash
RESULT=$(claude -p "..." --output-format json 2>/dev/null)
echo "$RESULT" | jq -r '.result'         # the answer
echo "$RESULT" | jq -r '.cost_usd'       # cost
echo "$RESULT" | jq -r '.session_id'     # save for --resume
echo "$RESULT" | jq -r '.stop_reason'    # did it finish?
```

---

## Multi-Turn Session Pattern

Chain related tasks within a shared context window (up to ~200k tokens):

```bash
SESSION="codex-$(date +%s)"

# Turn 1 — exploration
T1=$(claude -p "Analyze the directory structure and identify the entry points" \
  --allowedTools "Read,Bash(find *)" \
  --output-format json \
  --session-id "$SESSION" 2>/dev/null)

echo "Analysis: $(echo $T1 | jq -r '.result')"

# Turn 2 — action using context from Turn 1
T2=$(claude -p "Now write unit tests for each entry point you found" \
  --allowedTools "Read,Write" \
  --output-format json \
  --session-id "$SESSION" \
  --resume 2>/dev/null)

echo "Tests written: $(echo $T2 | jq -r '.result')"
```

---

## Parallel Invocations

Run multiple independent Claude Code tasks concurrently:

```bash
# Fire both in background
claude -p "Audit src/ for security issues" \
  --allowedTools "Read" --output-format json 2>/dev/null > /tmp/security.json &

claude -p "Audit src/ for performance issues" \
  --allowedTools "Read" --output-format json 2>/dev/null > /tmp/perf.json &

wait  # block until both finish

echo "Security: $(jq -r '.result' /tmp/security.json)"
echo "Performance: $(jq -r '.result' /tmp/perf.json)"
```

---

## Piping Context into Claude Code

Pass file contents or diffs directly via stdin (keep under ~7k chars to avoid the empty-output bug):

```bash
# Small diff review
git diff HEAD~1 | claude -p "Review this diff" \
  --output-format json 2>/dev/null | jq -r '.result'

# Safer: write to a temp file first for large inputs
git diff HEAD~1 > /tmp/current.diff
claude -p "Review the diff at /tmp/current.diff" \
  --allowedTools "Read" \
  --output-format json 2>/dev/null | jq -r '.result'
```

---

## Cost Control

- Always set `--max-turns` to avoid runaway sessions
- Recommended limits by task type:
  - Analysis / review: `--max-turns 10`
  - Test generation: `--max-turns 15`
  - Refactor / migration: `--max-turns 25`
  - Full build-and-fix loop: `--max-turns 30`
- Surface `cost_usd` to user when > $0.10
- Use `--bare` when you want to suppress Claude Code's own skills/MCP loading (faster cold start)

---

## macOS TTY Workaround

If `claude -p` hangs when called from a subprocess (no TTY):

```bash
script -q /dev/null claude -p "$PROMPT" \
  --output-format json \
  --allowedTools "Read" 2>/dev/null
```
