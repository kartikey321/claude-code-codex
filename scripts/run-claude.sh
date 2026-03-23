#!/usr/bin/env bash
# run-claude.sh — Helper for Codex to invoke Claude Code
# Usage: ./run-claude.sh [sandbox] "prompt"
#   sandbox: read (default) | write | git | full
#
# Outputs the .result field to stdout.
# Exits non-zero on failure.

set -euo pipefail

SANDBOX="${1:-read}"
PROMPT="${2:?Usage: run-claude.sh [read|write|git|full] \"your prompt\"}"

# Build --allowedTools based on sandbox level
case "$SANDBOX" in
  read)
    TOOLS="Read,Bash(find *),Bash(grep *),Bash(cat *),Bash(git log *),Bash(git diff *)"
    MAX_TURNS=10
    ;;
  write)
    TOOLS="Read,Write,Edit"
    MAX_TURNS=15
    ;;
  git)
    TOOLS="Read,Write,Edit,Bash(git add *),Bash(git commit *),Bash(git status)"
    MAX_TURNS=20
    ;;
  full)
    TOOLS="Read,Write,Edit,Bash(*)"
    MAX_TURNS=30
    ;;
  *)
    echo "Unknown sandbox level: $SANDBOX. Use: read | write | git | full" >&2
    exit 1
    ;;
esac

# Check claude is available
if ! command -v claude &>/dev/null; then
  echo "ERROR: 'claude' CLI not found. Install with: npm install -g @anthropic-ai/claude-code" >&2
  exit 1
fi

# Check API key
if [[ -z "${ANTHROPIC_API_KEY:-}" ]]; then
  echo "ERROR: ANTHROPIC_API_KEY is not set." >&2
  exit 1
fi

# Run Claude Code
RAW=$(claude -p "$PROMPT" \
  --allowedTools "$TOOLS" \
  --output-format json \
  --max-turns "$MAX_TURNS" \
  2>/dev/null)

# Parse and output
RESULT=$(echo "$RAW" | jq -r '.result // "ERROR: empty result"')
COST=$(echo "$RAW" | jq -r '.cost_usd // 0')
STOP=$(echo "$RAW" | jq -r '.stop_reason // "unknown"')

echo "$RESULT"

# Surface cost and stop_reason to stderr (visible in Codex debug, not polluting stdout)
echo "[claude-code] cost=\$$COST stop_reason=$STOP" >&2
