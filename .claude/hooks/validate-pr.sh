#!/bin/bash
# Claude Code PreToolUse (Bash) hook: doc-sync gate for `gh pr create`.
# Blocks (exit 2, message on stderr) when the branch changes a code root
# (src/, Assets/, Source/) but nothing under design/. Escape hatch: put
# `no-doc-change` anywhere in the command, for pure internal refactors.
# Also run by the Antigravity adapter (.agents/hooks/pre-tool-use.sh).
# Rule: .agents/rules/doc-sync.md

CMD=$(python3 -c 'import sys,json
try: print(json.load(sys.stdin).get("tool_input",{}).get("command",""))
except Exception: pass' 2>/dev/null)

case "$CMD" in *"gh pr create"*) ;; *) exit 0 ;; esac
case "$CMD" in *no-doc-change*) exit 0 ;; esac

CHANGED=$(git diff --name-only origin/main...HEAD 2>/dev/null)
CODE=$(printf '%s\n' "$CHANGED" | grep -E '^(src|Assets|Source)/')
if [ -n "$CODE" ] && ! printf '%s\n' "$CHANGED" | grep -q '^design/'; then
  echo "Doc-sync: code changed but no design/ docs (design/gdd/, design/game-brief.md) did: $(printf '%s\n' "$CODE" | head -3 | tr '\n' ' ')... Run rg over design/gdd/ for affected systems, update the GDDs, or add 'no-doc-change' to the command for pure internal refactors." >&2
  exit 2
fi
exit 0
