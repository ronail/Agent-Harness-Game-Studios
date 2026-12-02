---
trigger: model_decision
description: "Doc sync: apply when modifying game code (src/, Assets/, Source/), UI, or creating a PR. Keeps design docs in step with behavior."
---

# Doc Sync

Code that changes gameplay, AI, content, or UI behavior ships with the design docs that describe it.

1. When planning a change under the code root (`src/`, `Assets/`, `Source/`), add a **final task**: "update affected GDDs".
2. Before opening a PR, run `rg -n "<system|symbol|tuning key>" design/` for each system you touched, and update every matching doc (`design/gdd/`, `design/game-brief.md` at `minimal` workflow).
3. `gh pr create` is blocked by `.claude/hooks/validate-pr.sh` (Claude Code; also run by `.agents/hooks/pre-tool-use.sh`) when code changed and nothing under `design/` did.
   For a pure internal refactor or bugfix with zero behavior change, include `no-doc-change` in the command and say why in the PR body.
