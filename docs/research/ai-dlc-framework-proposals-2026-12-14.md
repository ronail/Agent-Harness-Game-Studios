# AI DLC — framework change proposals (both readings)

**Date:** 2026-12-14 (rewritten same day) · **Status:** proposal (no framework skill edited yet) · **Evidence:** `la-ai-dlc-external-sweep.md` + `la-ai-dlc-citations.json` (20 sources, re-verified).

## Disambiguation

"AI DLC" is ambiguous and this document covers **both** readings:

- **Reading A (primary): AI-Driven Development Life Cycle** — AI agents/models used across the SDLC. This framework *is* one (49 agents, 75 skills, stage-gated phases) but never names or governs itself as one.
- **Reading B (secondary): AI-generated downloadable/live content** — AI-made assets shipped as DLC, and runtime-generated content (LLM NPCs/dialogue/quests). The external sweep covers this reading; §B below distils it.

The P0 fixes are nearly identical under both readings — the stochastic-testing, provenance, and staged-deploy gaps are the same, only the object changes (agent output vs game content).

## §A — AI-Driven Development Life Cycle (this framework)

### Local inventory (verified)

- Term "AI-driven development" appears **nowhere** in `.claude/`, `docs/`, `studio-tests/` outside the research files (grep, 2026-12-14). SDLC vocabulary is generic: `feature-request` Phase 1 "SDLC Validity Check" (`.claude/skills/feature-request/SKILL.md:60`), `project.stage` gating (`day-one-patch/SKILL.md:37,44`).
- Quality gates are deterministic-only. The one stochastic tier (T2 golden-dataset similarity ≥ 0.85 + ASI drift, `.claude/docs/templates/SKILL-CONTRACT-TEMPLATE.md:413-492`) is adopted by **zero** skills; no runner, no CI job.
- Provenance `origin: ai` + `tool`/`model` exists for prototype assets (`.claude/skills/prototype/references/one-shot-files.md:111-119`) but is not applied to the framework's own outputs and nothing downstream reads it.
- Change control is conventional git/PR review; model/prompt swaps get no shadow/canary/rollback ([5][10][11]).
- Rollback (`day-one-patch` Phase 3, `SKILL.md:101-113`) reverts gold-master builds, human-triggered; no per-agent kill switch or degraded fallback ([7]).
- No cost/latency budgets; vendor list prices only (cheapest tier $0.10/$0.50 per 1M tokens [15]).
- Disclosure: `launch-checklist` has no AI item; framework outputs carry no AI-content record (Steam Content Survey [3], EU Art. 50 marking [19]).

### Proposed changes

| # | Change | Where | Anchor |
|---|--------|-------|--------|
| A-P0-1 | Name the lifecycle: add an AI-DLC section defining stages, per-stage entry/exit criteria for agents, and a model/prompt versioning policy (pin model ID + prompt revision; dateless IDs pin a fixed snapshot for the 4.6 generation and later [14-narrowed]) | `AGENTS.md` or new `docs/ai-dlc.md`; `SKILL-CONTRACT-TEMPLATE.md` | [14] |
| A-P0-2 | Replace single-run T2 ≥0.85 with a sampling protocol: pinned model/prompt, n≥5 runs, median + spread, flake budget, baseline-regeneration trigger. Mark T2 "operator-supplied until a runner exists" — temp-0 variance reached 24% of rows on one task [9] | `SKILL-CONTRACT-TEMPLATE.md:413-492` | [9][2] |
| A-P0-3 | Apply provenance to framework outputs: every skill/agent/doc artifact records `origin`, `tool`, `model`, prompt revision; derive the launch AI-disclosure from it (A-P0-4) | `one-shot-files.md` origin-lines pattern, generalised | [3][19] |
| A-P0-4 | AI-disclosure item in `launch-checklist`, derived from provenance: Steam pre-generated vs live-generated answers + guardrail description; EU Art. 50 machine-readable marking. Re-survey trigger: any content/agent change (some Steam answers lock after approval) | `launch-checklist` Content/Legal | [3][19] |
| A-P1-1 | Grader ladder for agent outputs: code assertions → LLM judge (pinned ID + prompt rev, calibrated vs human sample, recalibrated on judge change) for prose only → human promotion gate | `regression-suite`, `test-evidence-review`, `studio-tests/` | [4][2][5] |
| A-P1-2 | Agent-change staged deploy: shadow (log-only) → canary on one skill/project → full rollout; guarded auto-rollback on metric regression. Prompt config versioned outside skill bodies where hosts allow | `team-live-ops` Phase 4 pattern, applied to framework; `day-one-patch` Phase 3 | [5][10][11] |
| A-P1-3 | Per-skill/agent kill switch with pre-approved degraded fallback (deterministic template / feature off), drilled before release | `day-one-patch` Phase 3 rows | [7] |
| A-P1-4 | Cost + latency budget per skill invocation (tokens/run at design gate); list prices are inputs, not TCO | `SKILL-CONTRACT-TEMPLATE.md` cost section; `economy-designer` pattern | [15] |
| A-P2-1 | Drift watch: ASI-style distribution tracking in CI once A-P0-2 runner exists; alert on spread widening, not single-run dips | `studio-tests/` + CI | [9][4] |

## Corrections to the sweep (applied in place)

- **[14] Anthropic pinning narrowed:** dateless IDs pin *for the 4.6 generation and later*; earlier dated IDs are the pinning mechanism — not every model ID is pinned. Proposal wording follows the narrow reading.
- **[19] EU quote replaced** with live Article 50(2) wording: outputs must be "marked with effective, reliable, robust and interoperable machine-readable marks".
- **[20] SAGE quote replaced** with abstract text from the arXiv abs page; the "inference latency" claim is withdrawn (abs page reports *lower* execution cost than baselines, two test environments only).
- Sweep §Method scope line rewritten: broad reading recorded as a decision, not a timeout artefact.

## §B — AI-generated DLC / live content (games built with this framework)

Full evidence in the sweep. Distilled proposals; `[live]` = runtime-generated only.

| # | Change | Where | Anchor |
|---|--------|-------|--------|
| B-P0-1 | Disclosure derived from `provenance.yaml` (same mechanism as A-P0-3/4, game-side): scan `origin: ai` assets → Steam survey (Pre-Generated vs Live-Generated + guardrails), ESRB; runtime generation currently needs **no** provenance entry (`one-shot-files.md:119`) — add one | `launch-checklist`; prototype skill | [3][18] |
| B-P0-2 | Sampling protocol for generated-content QA (same as A-P0-2) | `SKILL-CONTRACT-TEMPLATE.md` | [9][2] |
| B-P1-1 `[live]` | Guardrail gate: vendor moderation on input+output (free endpoint [12]), adversarial suite (player-chat injection [8], generated-text loops, localisation, memory poisoning), written policy + fallback. Azure Prompt Shields is the reference control [13] | `launch-checklist`; `team-live-ops` | [3][8][12][13] |
| B-P1-2 `[live]` | Model/prompt swap staged deploy + per-feature kill switch (same machinery as A-P1-2/3) | `team-live-ops` Phase 4; `day-one-patch` Phase 3 | [5][7][10][11] |
| B-P1-3 | Content-drop rollback: revert catalog pointer, keep prior bundles addressable, save per-platform content-state per full release; sequence vs base-game rollback (Steam downloads DLC only on newest base version) | `day-one-patch` Phase 3 | [6][17] |
| B-P1-4 | DLC delivery checklist: depot strategy (ship-to-all + ownership gate vs owners-only), `BIsSubscribedApp` client vs `CheckAppOwnership` server, base-version compatibility, ≥48h ownership recheck, no currency/tradables in DLC | `launch-checklist` §4; cross-ref `security-audit:240` | [17] |
| B-P2-1 | Game-AI behaviour regression: golden gameplay-log/replay diffing on the rules layer [16]; SAGE-style LLM gray-box testing reported lower cost on two environments [20-corrected] | `ai-programmer` agent; QA skills | [16][20] |
| B-P2-2 `[live]` | Per-feature cost budget (tokens/session); monetisation route named (price / microtransactions / subscription / DLC unlock) | `team-live-ops` Phase 1/3 | [3][15] |
| B-P2-3 | Cert matrix × DLC dimension + ESRB check (DLC exceeding core rating must be submitted; post-release playtesting) | `launch-checklist` `cert_tier` | [17][18] |

Local facts behind §B: no skill owns DLC delivery (`security-audit:240` ownership validation and `unity-specialist:102` are the only DLC mentions); `launch-checklist:281` "Moderation team briefed" is community moderation, not AI-content moderation; `team-live-ops` Phase 4 A/B covers reward cadences only.

## Shared order (both readings)

1. **A-P0-2/B-P0-2 sampling protocol** — doc edit; stops a false gate being copied into every contract.
2. **A-P0-3/4 + B-P0-1 provenance→disclosure** — fields exist; risk drops immediately.
3. **Kill-switch + content/agent rollback rows** (A-P1-3, B-P1-3) — reuse `day-one-patch` Phase 3.
4. **DLC/cert rows** (B-P1-4, B-P2-3) — verified Steam/ESRB mechanics into `launch-checklist` §4.
5. **Staged deploy + one-review rule** (A-P1-2, B-P1-2) — extends existing `team-live-ops` Phase 4.
6. **Grader ladder + pilot runner** in `studio-tests/` (A-P1-1) — real code, last.
7. **Guardrails** (B-P1-1) — jumps the queue when a project ships live-generated content.

**Do not build (both readings):** seeded byte-replay of LLM prose [9]; homegrown toxicity classifier [12]; public TRC/Lotcheck text (NDA — keep tier-gated placeholders); single-run similarity gates.

## Unresolved

Console TRC/Lotcheck/XR specifics (NDA); explicit ESRB/PEGI generative-AI descriptor (not found on ESRB FAQ — unresolved, not disproven); save-game compatibility for generated content; vendor latency SLOs at player scale; which harness owns the framework-side kill switch (Codex/Antigravity parity).

## Sources

Ledger `la-ai-dlc-citations.json` (20, accessed 2026-12-14). Verified verbatim this session: [2][3][4][5][6][7][8][9][10][11][12][13][15][16][17][18]; corrected: [14] narrowed to 4.6+ dateless IDs, [19] Art. 50(2) marking wording, [20] SAGE abstract (latency claim withdrawn). [1] criterion style confirmed; ledger quote not re-verified verbatim.
