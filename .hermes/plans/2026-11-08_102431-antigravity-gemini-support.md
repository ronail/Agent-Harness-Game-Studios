# Antigravity Agent Harness + Latest Gemini Models Implementation Plan

> **For Hermes:** Use subagent-driven-development skill to implement this plan task-by-task.

**Goal:** Add Google Antigravity as a supported agent harness alongside Claude Code, Codex, and Hermes, with the shared `haiku`/`sonnet`/`opus` tiers mapped to the latest Gemini models.

**Architecture:** Keep `.claude/` as the canonical source (49 agents, 76 skills — same pattern as Codex). Generate Antigravity sidecars from that source with a new generator script, rather than hand-maintaining 49+76 copies. Antigravity already discovers `.agents/skills/` (symlinked to `.claude/skills/`), so skills need no new files — only agents, rules, and model mapping are missing.

**Tech Stack:** Python 3 stdlib (generator, mirroring `.codex/generate_compat.py`), Markdown/YAML frontmatter, TOML/JSON manifests, Antigravity App + Antigravity CLI (`agy`).

---

## Current Context / Assumptions

### What exists today
- **Canonical source:** `.claude/agents/*.md` (49 agents), `.claude/skills/*/SKILL.md` (76 skills). Frontmatter: `name`, `description`, `model: haiku|sonnet|opus|inherit`, `tools`, `skills`, `memory`, `maxTurns`.
- **Codex harness:** `.codex/generate_compat.py` generates `.codex/agents/*.toml` + `.claude/skills/*/agents/openai.yaml` from the Claude source. Mapping in `.codex/agent-models.toml`: `haiku=gpt-6-luna`, `sonnet=gpt-6.1-terra`, `opus=gpt-6.1-sol`. Fallback model in `.codex/config.toml` (`gpt-6.1-terra`). Docs in `.claude/docs/{quick-start,setup-requirements,model-tiers,coordination-rules}.md`, README, and `/start codex` (Phase 3e in `.claude/skills/start/SKILL.md`).
- **Hermes harness:** docs-only integration (delegation config in `production/hermes-delegation.yaml`, `/start hermes` Phase 3d). No generated sidecars.
- **`.agents/skills` → `../.claude/skills`** symlink already exists (committed). This is the Antigravity skill discovery path.
- **Root `AGENTS.md`** currently contains only the Codex spawning instructions (1,143 bytes). No `GEMINI.md` exists at root.
- **No Antigravity support exists:** no `.agents/agents/`, no `.agents/rules/`, no Gemini model mapping, no `/start antigravity` path.

### What Antigravity requires (verified against antigravity.google/docs, 2026-11-08)
- Workspace customizations live in `.agents/` (plus root `AGENTS.md` / `GEMINI.md`). Personal scope is `~/.gemini/config/` — not committed, out of scope.
- **Skills:** `.agents/skills/<name>/SKILL.md` — frontmatter needs only `name` (optional, defaults to folder) + `description` (required). ✅ Already satisfied via the symlink.
- **Custom subagents:** `.agents/agents/<name>.md` or `.agents/agents/<name>/agent.md` (one level deep only). Frontmatter: `name` (req), `description` (req), `tools` (string[]), `mainAgent`, `subagent`, `model` (`inherit`|`flash`|`pro`), `commandExecutionPolicy` (`off`|`auto`|`eager`|`sandbox`), `mcpServers`, `skills`/`plugins`. Body = system prompt.
- **Rules:** root `AGENTS.md`/`GEMINI.md` (no frontmatter, always-on) or `.agents/rules/*.md` (YAML frontmatter required: `trigger: always_on|model_decision|glob|manual` + `description`, `globs` for glob mode). 24 KB/file, 20K-token aggregate budget.
- Discovery manifests (`.agents/skills.json`, `rules.json`, `agents.json`) exist for out-of-tree items — not needed for this work.
- Workflows are deprecated in favor of skills (`/migrate-workflows`) — do not generate workflows.

### Latest Gemini models (verified against aistudio.google.com/docs/models, 2026-11-08)
| Tier | Gemini model | Rationale |
|---|---|---|
| `opus` (flagship) | `gemini-4-argon` | Flagship reasoning model, 1M context, released 2026-10-13. Antigravity subagent `model: pro` maps here. |
| `sonnet` (default) | `gemini-3.8-flash` | GA 2026-09-02, most intelligent Flash, engineered for long-horizon SWE + autonomous agents. Antigravity `model: flash` maps here. |
| `haiku` (fast/cheap) | `gemini-3.5-flash-lite` | GA 2026-07-21, fastest/most cost-effective 3.5; `gemini-3.6-flash` retires 2026-11-19 so do not pin it for the cheap tier. |
| `inherit` | `inherit` | Antigravity native value; session model runs the agent. |

Note: Antigravity subagent frontmatter only accepts `inherit|flash|pro` — it has no per-model ID field. The Gemini model IDs therefore live in the repo's mapping file (like `.codex/agent-models.toml`) and are used by `/start antigravity`, docs, and any external orchestration that spawns Antigravity subagents with an explicit model. Do not invent a `model: gemini-3.8-flash` value in generated agent frontmatter — Antigravity will reject/ignore it.

### Assumptions to confirm at kickoff (do not guess in implementation)
1. Antigravity version target: latest App/CLI (docs marked "2-0"). App and CLI share the same `.agents/` layout, so one generator serves both.
2. Whether Antigravity's `agy` CLI is installed on the dev machine for verification (`command -v agy`). If absent, verification is static (frontmatter validation script) + docs review only.
3. Scope is workspace-level only; `~/.gemini/` global config is documented, never generated.

---

## Proposed Approach

Mirror the Codex pattern exactly, because it already solved this problem:

1. **New generator** `.agents/generate_compat.py` (stdlib-only Python, same structure as `.codex/generate_compat.py`): reads `.claude/agents/*.md`, writes `.agents/agents/<name>.md` with Antigravity frontmatter. Claude source stays canonical; generated files are committed (like `.codex/agents/*.toml`).
2. **Model mapping** `.agents/agent-models.toml`: `haiku`/`sonnet`/`opus` → Gemini IDs above, with a header pointing at the canonical model list and a "last verified" date. Documented in `.claude/docs/model-tiers.md` as a new column, same as the Codex column.
3. **Rules:** root `GEMINI.md` (short pointer to `AGENTS.md` + harness notes; Antigravity reads both, so keep it small and always-on-safe) and `.agents/rules/studio.md` with `trigger: model_decision` summarizing the studio coordination rules (points at `.claude/docs/coordination-rules.md`, does not duplicate it).
4. **Onboarding:** add `/start antigravity` as Phase 3f in `.claude/skills/start/SKILL.md` (mirroring Phase 3d Hermes / 3e Codex): checks `agy` availability, verifies `.agents/agents/` generated, writes nothing unless the generator is stale (then runs it), records harness choice.
5. **Docs:** README harness table + badges, `.claude/docs/quick-start.md` (Antigravity section mirroring Hermes/Codex), `.claude/docs/setup-requirements.md` (Antigravity Setup section), `.claude/docs/coordination-rules.md` (Antigravity routing paragraph), `.claude/docs/model-tiers.md` (Gemini column).
6. **Validation:** generator is deterministic and idempotent (re-run = no diff); a static checker script validates every generated agent's frontmatter against the Antigravity schema; existing studio-tests catalog gets a harness entry if the codebase pattern supports it.

### Files likely to change
| File | Action |
|---|---|
| `.agents/generate_compat.py` | **Create** — Antigravity generator (mirrors `.codex/generate_compat.py`) |
| `.agents/agent-models.toml` | **Create** — tier → Gemini model mapping |
| `.agents/agents/<name>.md` ×49 | **Generate** — Antigravity custom subagents |
| `.agents/rules/studio.md` | **Create** — `model_decision` rule pointing at coordination rules |
| `GEMINI.md` | **Create** — short always-on pointer file |
| `.claude/skills/start/SKILL.md` | **Modify** — Phase 3f `/start antigravity` |
| `.claude/docs/model-tiers.md` | **Modify** — Antigravity/Gemini column |
| `.claude/docs/quick-start.md` | **Modify** — Antigravity setup section |
| `.claude/docs/setup-requirements.md` | **Modify** — Antigravity Setup section |
| `.claude/docs/coordination-rules.md` | **Modify** — Antigravity routing paragraph |
| `README.md` | **Modify** — badge, harness table, quick-start steps |
| `AGENTS.md` | **Modify** — add Antigravity spawning section (keep Codex section) |
| `.gitignore` | **Modify if needed** — check `.agents/agents/` generated files are NOT ignored (Codex agents are committed; follow that) |
| `studio-tests/` | **Modify if pattern supports** — harness spec/catalog entry |
| `.agents/README.md` | **Create** — how to regenerate (`python3 .agents/generate_compat.py`), mirroring Codex docs |

Explicitly **not** changed: `.claude/agents/*.md` and `.claude/skills/*` source content (canonical), `.codex/*`, `.agents/skills` symlink (already correct).

---

## Step-by-Step Plan

### Task 1: Create `.agents/agent-models.toml` with the Gemini tier mapping

**Objective:** Machine-readable tier → Gemini model mapping, single source of truth for Antigravity docs and `/start antigravity`.

**Files:**
- Create: `.agents/agent-models.toml`

**Step 1: Write the mapping file** (copy-pasteable content):

```toml
# Shared agent tiers to Gemini models (Antigravity harness).
# Keep this file in sync with the model field in .claude/agents/*.md and
# .claude/skills/*/SKILL.md. Antigravity subagent frontmatter only accepts
# inherit|flash|pro, so the resolved model is passed explicitly when spawning
# a studio agent; this file is the mapping that resolution uses.
# Last verified against https://aistudio.google.com/docs/models on 2026-11-08.
# Re-verify before bumping: Gemini 3.6 Flash retires 2026-11-19 and
# gemini-2.5-pro routes to gemini-3.8-flash from 2026-12-01.

[tiers]
haiku = "gemini-3.5-flash-lite"
sonnet = "gemini-3.8-flash"
opus = "gemini-4-argon"
```

**Step 2: Validate TOML parses** — Run: `python3 -c "import tomllib; print(tomllib.load(open('.agents/agent-models.toml','rb')))"` — Expected: `{'tiers': {'haiku': 'gemini-3.5-flash-lite', 'sonnet': 'gemini-3.8-flash', 'opus': 'gemini-4-argon'}}`

**Step 3: Commit** — `git add .agents/agent-models.toml && git commit -m "feat(antigravity): add Gemini tier model mapping"`

---

### Task 2: Write `.agents/generate_compat.py` (generator, TDD)

**Objective:** Deterministic generator that produces all 49 Antigravity agent files from `.claude/agents/*.md`.

**Files:**
- Create: `.agents/generate_compat.py`
- Test: `.agents/test_generate_compat.py` (or inline `--check` mode; prefer a test file — see Step 1)

**Step 1: Write the failing test.** Create `.agents/test_generate_compat.py` with at least these cases (stdlib `unittest`, no deps):
- `test_frontmatter_parsing`: `producer.md` parses to name/description/model=opus/tools.
- `test_model_tier_mapping`: opus→`pro`, sonnet/inherit→`flash`/`inherit` per the mapping table below (see Step 2), haiku→`flash`.
- `test_generated_file_is_valid`: generated `producer.md` frontmatter has required `name`+`description`, `model: pro`, `subagent: true`, `mainAgent: false`, `commandExecutionPolicy: sandbox`, and body starts with an Antigravity adapter preamble.
- `test_idempotent`: running generation twice produces byte-identical output.
- `test_stale_cleanup`: a generated file whose source was deleted is removed on re-run (mirror Codex behavior).

Run: `python3 -m unittest .agents/test_generate_compat.py -v` — Expected: FAIL (module does not exist).

**Step 2: Write minimal implementation.** `.agents/generate_compat.py` structure (mirror `.codex/generate_compat.py` — reuse its `split_frontmatter`, `yaml_string`, `display_name` helpers verbatim where possible):

- Walk `.claude/agents/*.md`, parse frontmatter with the same regex parser as Codex.
- Tier → Antigravity `model` mapping (Antigravity only accepts `inherit|flash|pro`):
  | Claude tier | Antigravity `model` | Resolved Gemini (from agent-models.toml) |
  |---|---|---|
  | `opus` | `pro` | `gemini-4-argon` |
  | `sonnet` | `flash` | `gemini-3.8-flash` |
  | `haiku` | `flash` | `gemini-3.5-flash-lite` |
  | `inherit`/missing | `inherit` | (session model) |
- Emit `.agents/agents/<name>.md`:
  ```markdown
  ---
  name: producer
  description: "..."
  tools: []            # Antigravity tool names differ; empty = default set. Do NOT copy Claude tool names (Read/Glob/...) — Antigravity docs warn unmapped tool names can hang the subagent.
  mainAgent: false
  subagent: true
  model: pro
  commandExecutionPolicy: sandbox
  skills: [scope-check, estimate]   # only if the source agent declares skills: and they exist in .claude/skills/
  ---
  Antigravity adapter: ... (preamble: use available Antigravity tools, follow parent approval/sandbox policy; Claude-specific tool names in the source describe capabilities, not literal Antigravity tool names)
  <original body>
  ```
- Header comment in each generated file: `# Generated from .claude/agents/<name>.md — do not edit; run python3 .agents/generate_compat.py`.
- CLI: `python3 .agents/generate_compat.py` (generate) and `--check` (exit 1 + diff list if stale, for CI).
- Reuse `agent-models.toml` values for a comment line in each file: `# Resolved Gemini model: gemini-4-argon (tier: opus)`.

**Step 3: Run tests** — `python3 -m unittest .agents/test_generate_compat.py -v` — Expected: all PASS.

**Step 4: Generate + verify count** — `python3 .agents/generate_compat.py` → prints `Generated Antigravity metadata for 49 custom agents.` Verify: `ls .agents/agents/*.md | wc -l` → 49. Re-run → `git status --porcelain .agents/agents/` shows no changes (idempotent).

**Step 5: Commit** — `git add .agents/generate_compat.py .agents/test_generate_compat.py .agents/agents/ && git commit -m "feat(antigravity): generate custom subagents from canonical agents"`

---

### Task 3: Add Antigravity rules (`.agents/rules/studio.md` + root `GEMINI.md`)

**Objective:** Always-on entry point + one model-decision rule, without duplicating canonical docs.

**Files:**
- Create: `.agents/rules/studio.md`
- Create: `GEMINI.md`

**Step 1: Write `.agents/rules/studio.md`:**

```markdown
---
trigger: model_decision
description: "Game Studio coordination: agent roster, delegation rules, collaboration protocol, and model tiers. Apply whenever planning, delegating, or coordinating studio work."
---

# Studio Coordination

Follow `.claude/docs/coordination-rules.md` for delegation, escalation, and
the collaboration protocol (Question → Options → Decision → Draft → Approval).
Agent roster and tiers: `.claude/docs/agent-roster.md` and
`.claude/docs/model-tiers.md`. Gemini resolution for Antigravity subagents:
`.agents/agent-models.toml` (opus → pro/gemini-4-argon, sonnet → flash/gemini-3.8-flash, haiku → flash/gemini-3.5-flash-lite, inherit → session model).
```

**Step 2: Write root `GEMINI.md`** (no frontmatter — always-on, keep under ~20 lines so it never eats the 20K-token budget):

```markdown
# Antigravity Entry Point

This repo is a Claude Code-first game studio framework with Codex and Hermes
harness support. In Antigravity, skills live in `.agents/skills/` (symlinked to
`.claude/skills/`), custom subagents in `.agents/agents/` (generated — see
`.agents/README.md`), and rules in `.agents/rules/`.

Canonical instructions: `AGENTS.md` (harness spawning), `CLAUDE.md`
(collaboration protocol), `.claude/docs/coordination-rules.md`.
Model tiers → Gemini models: `.agents/agent-models.toml`.
Onboarding: `/start antigravity`.
```

**Step 3: Validate** — Rule frontmatter check: `python3 -c "import re; t=open('.agents/rules/studio.md').read(); assert re.match(r'^---\ntrigger: model_decision\n', t), 'bad frontmatter'; print('ok')"` → `ok`. Size: `wc -c .agents/rules/studio.md GEMINI.md` — both well under 24 KB.

**Step 4: Commit** — `git add .agents/rules/studio.md GEMINI.md && git commit -m "feat(antigravity): add studio rules and GEMINI.md entry point"`

---

### Task 4: Add Antigravity spawning section to `AGENTS.md`

**Objective:** Antigravity users get the same spawn-time instructions Codex users have.

**Files:**
- Modify: `AGENTS.md` (append a section; do not alter the Codex section)

**Step 1: Append** (exact content):

```markdown
## Antigravity studio-agent spawning

When Antigravity spawns a game-studio agent, use the agent definition in
`.agents/agents/<agent-name>.md` as the source of truth (generated from
`.claude/agents/<agent-name>.md` by `.agents/generate_compat.py`). Read its
YAML frontmatter `model` field (`inherit`, `flash`, or `pro`) and resolve
the shared tier through `.agents/agent-models.toml` before creating the
subagent.

| Agent frontmatter | Antigravity tier | Gemini model |
|-------------------|------------------|--------------|
| `model: flash` (haiku source tier) | `flash` | `gemini-3.5-flash-lite` |
| `model: flash` (sonnet source tier) | `flash` | `gemini-3.8-flash` |
| `model: pro` (opus source tier) | `pro` | `gemini-4-argon` |
| `model: inherit` | `inherit` | (session model) |

Pass the resolved Gemini model explicitly on the subagent or child-task
request when the harness allows it. Do not rely on the session model for
`pro`/`flash` agents. Before spawning, also read any original skill
referenced by the agent or orchestration workflow. The model mapping changes
execution selection; it does not replace the original skill or agent
instructions.
```

**Step 2: Verify** — `tail -30 AGENTS.md` reads correctly; Codex section intact (`grep -c "Codex studio-agent spawning" AGENTS.md` → 1).

**Step 3: Commit** — `git add AGENTS.md && git commit -m "docs(antigravity): add studio-agent spawning instructions"`

---

### Task 5: Add `/start antigravity` (Phase 3f) to `.claude/skills/start/SKILL.md`

**Objective:** Onboarding path mirroring Phase 3d (Hermes) and 3e (Codex).

**Files:**
- Modify: `.claude/skills/start/SKILL.md`

**Step 1: Update the argument hint** (line ~16): `argument-hint: "[claude|codex|hermes|antigravity]"` and add the bullet `- \`/start antigravity\` — verifies Antigravity setup and Gemini model mapping (Phase 3f)`.

**Step 2: Add Phase 3f after Phase 3e** (mirror 3e's structure, Antigravity specifics):
- Check `command -v agy` (Antigravity CLI) — if absent, say installation is needed (`https://antigravity.google/docs`), print the `.agents/` verification steps, and continue to Phase 3b without blocking.
- Verify `.agents/agent-models.toml` exists and parses; verify `.agents/agents/*.md` count == `.claude/agents/*.md` count; if stale, run `python3 .agents/generate_compat.py` (with user approval, per collaboration protocol).
- Verify `.agents/skills` symlink resolves to `.claude/skills`.
- Confirm tier mapping table (opus→pro/gemini-4-argon, sonnet→flash/gemini-3.8-flash, haiku→flash/gemini-3.5-flash-lite) and record harness choice in the same place Phase 3d/3e record theirs.
- Proceed to Phase 3b.

**Step 3: Validate skill frontmatter** — `head -8 .claude/skills/start/SKILL.md` still parses (name/description/argument-hint); run the repo's skill validator if present (`ls .claude/hooks/yaml-helper.sh` pattern — check what `/skill-test static` uses for `start`).

**Step 4: Commit** — `git add .claude/skills/start/SKILL.md && git commit -m "feat(antigravity): add /start antigravity onboarding phase"`

---

### Task 6: Documentation sweep (model-tiers, quick-start, setup-requirements, coordination-rules, README)

**Objective:** Every place Codex/Hermes is documented, Antigravity is documented the same way. Additive only — no existing text removed.

**Files:**
- Modify: `.claude/docs/model-tiers.md` — add `Antigravity model` column (opus→`gemini-4-argon` via `pro`, sonnet→`gemini-3.8-flash` via `flash`, haiku→`gemini-3.5-flash-lite` via `flash`, inherit→session). Note the Antigravity `inherit|flash|pro` frontmatter constraint.
- Modify: `.claude/docs/quick-start.md` — add "Optional: Antigravity Harness" section after the Hermes section: install Antigravity App/CLI, open repo root, verify `.agents/` discovery in Customizations panel, run `/start antigravity`, regenerate with `python3 .agents/generate_compat.py` after editing `.claude/agents/`.
- Modify: `.claude/docs/setup-requirements.md` — add "Antigravity Setup (Alternative Harness)" section mirroring "Hermes Setup (Alternative Harness)": install link, `agy --version` check, `.agents/` layout table (skills/rules/agents), verification steps.
- Modify: `.claude/docs/coordination-rules.md` — add one paragraph: Antigravity routing resolves tiers via `.agents/agent-models.toml` (cite AGENTS.md section), subagents are `.agents/agents/*.md`.
- Modify: `README.md` — Antigravity badge next to Claude/Codex badges, harness table row, prerequisites line, quick-start step mention (`/start antigravity`), directory-structure listing entry for `.agents/agents/`.
- Create: `.agents/README.md` — regenerating (`python3 .agents/generate_compat.py`, `--check` for CI), do-not-edit-generated note, model mapping pointer, Antigravity docs links (customization-discovery, subagents, skills, rules).

**Validation:** `grep -rn "antigravity" README.md .claude/docs/*.md AGENTS.md | wc -l` — expect hits in all five docs. Markdown sanity: every edited file still renders (no broken tables — check pipe counts in edited tables).

**Commit** — one commit per file (user prefers per-task commits): `git add README.md && git commit -m "docs(antigravity): README harness support"`, etc.

---

### Task 7: Tests, studio-tests catalog, and CI check

**Objective:** Prove the harness works and stays in sync.

**Files:**
- Modify: `.github/workflows/*` (only if a workflow already runs Codex compat checks — check `grep -rn "generate_compat" .github/`)
- Modify: `studio-tests/catalog.yaml` + `studio-tests/` spec (only if the catalog has harness entries — check first; do not force it)

**Step 1: Generator `--check` in CI.** If `.github/workflows/` has a Codex compat step, add the Antigravity equivalent: `python3 .agents/generate_compat.py --check`. If no such step exists, skip CI changes and note it as a follow-up (do not invent a workflow).

**Step 2: studio-tests.** `grep -n "codex\|hermes" studio-tests/catalog.yaml` — if harness specs exist, add an Antigravity spec following the same template (`studio-tests/templates/agent-test-spec.md` / `skill-test-spec.md`); if not, skip and note it.

**Step 3: Full validation run:**
```bash
python3 -m unittest .agents/test_generate_compat.py -v   # generator tests
python3 .agents/generate_compat.py --check               # committed == generated
python3 .codex/generate_compat.py --check 2>/dev/null || python3 .codex/generate_compat.py && git status --porcelain .codex/  # Codex untouched
ls .agents/agents/*.md | wc -l    # 49
ls -d .agents/skills/*/ | wc -l   # 76 (via symlink)
git status --porcelain             # only intended files
```

**Step 4: Commit** — `git commit -m "test(antigravity): generator checks and catalog coverage"`

---

## Tests / Validation Summary

| Check | Command | Expected |
|---|---|---|
| TOML parses | `python3 -c "import tomllib; ..."` | 3 tiers, correct IDs |
| Generator unit tests | `python3 -m unittest .agents/test_generate_compat.py -v` | all PASS |
| Idempotent | run generator twice, `git status` clean | no diff |
| Count parity | `ls .agents/agents/*.md \| wc -l` vs `ls .claude/agents/*.md \| wc -l` | 49 == 49 |
| Skills via symlink | `ls -d .agents/skills/*/ \| wc -l` | 76 |
| Frontmatter schema | generator test + manual `head` on 3 samples (opus/sonnet/inherit) | name+description present, model ∈ {inherit,flash,pro} |
| Rules valid | regex frontmatter check on `studio.md` | `trigger: model_decision` + description |
| Codex untouched | `git status --porcelain .codex/` after Codex generator | clean |
| Antigravity CLI (if installed) | `agy --version`, open Customizations panel | 49 agents + 76 skills listed |

## Risks, Tradeoffs, and Open Questions

**Risks:**
- **Antigravity tool-name mismatch:** Claude `tools: Read, Glob, Grep...` are not Antigravity tool names (`view_file`, `grep_search`, `run_command`). Copying them into generated frontmatter risks the documented hang-on-unmapped-tool bug. Mitigation: generate `tools: []` (default set) and note it — do not guess a mapping table.
- **Scan depth:** Antigravity scans one level deep. `.agents/agents/<name>.md` flat layout is required; nested `agents/<name>/agent.md` is an alternative — choose flat to match `.claude/agents/*.md` 1:1.
- **Model ID drift:** Gemini ships fast (3.6 Flash retires 2026-11-19, 2.5 Pro reroutes 2026-12-01). Mitigation: "last verified" date in `agent-models.toml`, re-verify at each release; never hardcode IDs in docs without pointing at the TOML.
- **Rule budget:** `always_on` rules share a 20K-token budget. Keeping `GEMINI.md` tiny and the studio rule `model_decision` avoids demotion.
- **`model` frontmatter constraint:** Antigravity only accepts `inherit|flash|pro`. A future reader may try `model: gemini-3.8-flash` — the AGENTS.md section and generator comments must preempt this.

**Tradeoffs:**
- Generated files committed (Codex pattern) vs. gitignored + generated at setup. Committed wins: zero-setup discovery in Antigravity, diffs visible in review. Cost: 49 generated files in every diff that touches `.claude/agents/` — acceptable, matches `.codex/agents/` precedent.
- No MCP/hooks/plugins generation: Antigravity supports `mcp_config.json` and `hooks.json`, but the repo has no canonical MCP/hook definitions to generate from (Codex has its own `.codex/hooks.json`). Out of scope; note as follow-up.

**Open questions (ask user before Task 5 if unresolved):**
1. Target Antigravity surface: App, CLI (`agy`), or both? (Plan assumes both — same `.agents/` layout.)
2. Should `/start antigravity` also offer `~/.gemini/config/` global installation (copying skills/agents to personal scope)? Plan says workspace-only; confirm.
3. Is `agy` installed on this machine for live verification, or is static validation sufficient for this PR?

---

## Execution Handoff

Plan complete and saved. Ready to execute using subagent-driven-development — I'll dispatch a fresh subagent per task with two-stage review (spec compliance then code quality). Shall I proceed?
