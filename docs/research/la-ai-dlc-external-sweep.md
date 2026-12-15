# External sweep — testing AI-driven / AI-generated DLC and live content drops

**Date:** 2026-12-14 · **Status:** external evidence + ranked gap list · **Scope:** read-only (no framework skill or agent edited)

## Verdict

The framework's QA posture is **deterministic-only**, and the entire external literature on testing generative content in production says that posture is insufficient for AI-driven content: models are non-deterministic even at temperature 0, and every vendor surveyed treats a prompt/model change as a deploy that needs offline evals, shadow, canary and rollback.[2][9][10] The single stochastic tier this repo already defines (`T2: Golden Dataset Consistency`, semantic similarity ≥ 0.85, plus the ASI drift metric) **exists only in a template document and is adopted by zero skills** — no dataset directory, no runner, no CI job — so on the evidence available it is a documented intention, not a capability (P0, own-data-unshown). The second structural hole is disclosure lineage: Steam requires a per-product generative-AI survey that must be re-answered when shipped content changes, and asks specifically what guardrails a *live-generated* feature has.[3] The framework's only AI-provenance signal (`origin: ai` in the prototype skill's `provenance.yaml`) is never read by `launch-checklist` or any DLC gate (P0).

Confidence: **medium-high**. Vendor/policy sources are primary and current; the console-certification (TRC/Lotcheck) specifics are NDA and are *not* covered by any public primary source, so P3 keeps them as constraints rather than findings.

## Method

- **Scope decision.** AI-DLC is read broadly: (a) live-service/DLC content drops that are AI-generated or AI-driven, (b) LLM NPC/dialogue/quest/item generation at runtime, (c) game-AI regression, (d) DLC delivery mechanics. "LA" is read as **live-ops / live-service in the DLC sense** — no product of that name is assumed. Where a finding only holds under a narrower reading, the row is tagged `[narrow]`.
- **Source discipline.** Primary/vendor documentation first (Anthropic, OpenAI, Microsoft/Azure, AWS, Unity, Steamworks, ESRB, European Commission), plus peer-reviewed/preprint work for measurement claims. Secondary explainer blogs were read to find the primary page and then dropped — see **Eliminated**.
- **Every page was extracted, not snippet-cited.** Page text was saved to scratch files and load-bearing claims carry a verbatim quote attached in the ledger (`docs/research/la-ai-dlc-citations.json`).
- **Local evidence re-verified** (parent's grep, re-checked here): `T2`/`ASI` appear only in `.claude/docs/templates/SKILL-CONTRACT-TEMPLATE.md` (lines 413, 455, 506–512); `tests/golden-datasets/`, `tests/behavioral-tests/`, `tests/integration/` do not exist; `grep -rln 'golden'` outside worktrees returns that one template; `studio-tests/` has no stochastic/non-determinism vocabulary (its "tiers" are director/lead tiers in `catalog.yaml`).
- **Live-check notes.** Steam Content Survey, Steam DLC, ESRB FAQ, EU AI Act Art. 50 FAQ, Unity Addressables 2.3, AWS prescriptive guidance, IBM and Microsoft Learn pages all returned live content at sweep time. Anthropic's `demystifying-evals` is dated 2026-01-09; LaunchDarkly and Unleash posts are 2026. `platform.openai.com/docs/models/*` legacy paths redirect — the working eval/pricing/moderation pages are on `developers.openai.com`.

## Prioritised gap list

Rank key: **P0** = the repo claims or implies it and no evidence exists (own-data-unshown); **P1** = standard practice everywhere in the surveyed literature, absence is a real risk; **P2** = parity/nice-to-have at current studio scale; **P3** = do not build, or build only under an explicit constraint.

| # | Gap | What "good" looks like | External anchor | Framework evidence | Scope |
|---|-----|------------------------|-----------------|--------------------|-------|
| P0-1 | Stochastic test tier is template-only | A runner + seeded dataset + CI job that executes the T2/ASI checks | [2][4] | `SKILL-CONTRACT-TEMPLATE.md:413` only; no `tests/golden-datasets/` | broad |
| P0-2 | No reproducibility protocol behind any similarity threshold | Fixed sample count n, pinned model+prompt version, recorded variance band, flake budget | [9][14][10] | T2 asserts `>= 0.85` from a single comparison | broad |
| P0-3 | No AI-content disclosure/provenance gate | Disclosure derived mechanically from per-asset provenance; re-survey trigger on content change | [3][18][19] | `origin: ai` in prototype `one-shot-files.md` only; `launch-checklist` has no AI item | broad |
| P1-1 | No grader taxonomy (code → model → human) | Code-based graders first, LLM judge only for what code cannot check, calibrated against human labels | [4][2][5] | QA skills are assertion/unit-test only | broad |
| P1-2 | No guardrail or red-team stage for generated content | Moderation/PII pass + prompt-injection suite as a gate before content goes live | [8][12][13] | no toxicity, jailbreak or injection vocabulary in `.claude/skills` | [narrow] (only if shipping LLM-backed content) |
| P1-3 | Model/prompt swap is not a staged deploy | shadow → canary (1–5%) → auto-rollback on metric regression | [5][10][11] | `team-live-ops` does A/B for events, not model changes | [narrow] |
| P1-4 | No kill switch / fallback for the model dependency | Per-call switch with a pre-approved degraded mode | [7] | `day-one-patch` rollback is code-patch, human-triggered | [narrow] |
| P1-5 | Content-drop rollback is undefined | Versioned remote catalog + saved content-state per platform + revert path | [6][17] | `day-one-patch` covers code only | broad |
| P2-1 | No game-AI behaviour regression | Golden gameplay logs / replay diffing for agent behaviour | [16][20] | `ai-programmer` has no test responsibility | broad |
| P2-2 | Offline evals not linked to live telemetry | Eval score + live metric in one review | [5][11] | `team-live-ops` A/B exists via analytics-engineer | broad |
| P2-3 | No per-feature cost/latency budget | Budget per AI feature, unit economics checked at design gate | [15][3] | no cost model anywhere in `.claude/skills` | [narrow] |
| P2-4 | Cert matrix has no DLC dimension | Base-game version × platform × DLC compatibility row | [17] | `launch-checklist` `cert_tier` is base-game only | broad |
| P3-1 | Do not build seeded replay of LLM prose | Constrain determinism to the rules/tool layer; assert on structured fields | [9] | — | [narrow] |
| P3-2 | Do not build a homegrown toxicity classifier | Use vendor moderation endpoint + written policy | [12][3] | — | [narrow] |
| P3-3 | Do not chase public TRC/Lotcheck text | Keep cert items tier-gated placeholders | — (NDA) | — | broad |
| P3-4 | Do not ship single-run `similarity >= 0.85` | Replace with distributional assertions | [9][4] | template currently prescribes exactly this | broad |

## Findings in prose

### P0-1 — The stochastic tier is documented, not implemented

`SKILL-CONTRACT-TEMPLATE.md` defines T2 "Golden Dataset Consistency (Stochastic)" with a pass condition of `Semantic similarity >= 0.85 (embedding cosine distance)` and a companion `Agent Stability Index` that alarms below 0.75 across five runs. Re-grepping the repo shows **zero skills adopt it**: the strings `Golden Dataset`, `Semantic Similarity` and `Agent Stability` occur only in that template (and a stale worktree copy), and the directories the template names (`tests/golden-datasets/`, `tests/behavioral-tests/`, `tests/integration/`) do not exist. `studio-tests/` — the framework's self-test harness — contains no stochastic tier at all; its `catalog.yaml` "Tier 1/Tier 2" headings are director/lead agent tiers, not test tiers.

This is the textbook own-data-unshown gap: the repo describes a test class it cannot run. Both major vendors treat this as table stakes rather than optional — OpenAI's eval guide opens by saying variability is exactly why traditional testing is insufficient, and Anthropic's agent-eval write-up recommends combining code-based, model-based and human graders rather than relying on one.[2][4]

### P0-2 — Any similarity threshold needs a sampling protocol before it means anything

The T2 check as written implies a single comparison against a baseline. Measured evidence says a single run is not a measurement: re-executing 1.2 million judge calls across three semantic-query benchmarks, between 0.07% and 10.2% of rows changed operator output across five executions **at temperature 0**, and up to 24.0% on one task.[9] That is the load-bearing number for this whole document: a `>= 0.85` gate evaluated once will pass and fail for reasons unrelated to a regression.

Two adjacent facts complete the picture. Model identity is pinnable for the 4.6 generation and later — Anthropic states the dateless ID "maps to a single, fixed model snapshot" and that Anthropic "does not update the weights or configuration of an existing model ID" — but prompt configuration and context length still move output, which is why treating prompt edits as ordinary code changes under-tests them.[14][10] A defensible standard is therefore: record which model ID and prompt revision produced the baseline, run n ≥ 5 samples, and assert on the *distribution* (median + spread) rather than one cosine score. Until that exists, P0-1's runner would produce noise.

### P0-3 — Disclosure is a content property, and the repo has no path from asset to disclosure

Valve's Content Survey now has a dedicated **Generative Artificial Intelligence Content** section, split into Pre-Generated and Live-Generated, and for the live case it adds a specific requirement: "in the Content Survey, you'll need to tell us what kind of guardrails you're putting on your AI to ensure it's not generating illegal content." [3] Crucially the survey is not a launch-day formality — Valve's own FAQ says some answers cannot be edited after approval without contacting Steam Support, and asks the developer to describe what changed and how a tester can reach it.[3] Disclosure therefore has to be **regenerated whenever shipped AI content changes**, which is precisely a DLC/content-drop problem.

The rating side has the same property: ESRB states that some raters "play-test games post-release to ensure that complete and accurate content disclosure was provided", and that incomplete disclosure is corrected wherever the rating is displayed.[18] Under EU rules, providers of generative systems must ensure outputs are "marked with effective, reliable, robust and interoperable machine-readable marks that enable the outputs to be detected as generated or manipulated by AI systems" (AI Act Art. 50(2)).[19]

Against that, the framework's only provenance signal is `origin: ai` (with `tool` and `model`) in the prototype skill's `assets/provenance.yaml` reference. [local: `.claude/skills/prototype/references/one-shot-files.md:114`] It is excellent raw material — per-asset, machine-readable, carries model identity — but `launch-checklist` never reads it and no DLC gate asks for it. The gap is not "write a disclosure doc"; it is "make the survey answers a *derived artifact* of provenance so a content drop cannot silently invalidate them".

Note the secondary-source caveat: a 2026 explainer states no ESRB/PEGI generative-AI content descriptor was identified, matching what the extracted ESRB FAQ text shows — but absence of a descriptor in one FAQ page is not proof of absence, so treat it as unresolved.[18]

### P1-1 — Adopt the grader taxonomy, not "an LLM judge"

All three vendor write-ups converge on the same structure.[4][2] Anthropic's table of model-based graders lists their weaknesses plainly — "Non-deterministic … Requires calibration with human graders for accuracy" — and pairs them with human graders used to calibrate.[4] OpenAI's guide recommends starting with a strong judge model and validating agreement against human labels before optimising judge cost, and warns that judge quality varies by problem context.[2] AWS frames release promotion as gates aimed at different personas, with a data scientist reviewing evaluation results and humans as the final gate for what automation cannot assess.[5]

For this framework that maps onto an existing pattern: the QA skills already separate smoke, regression, soak and evidence review, and a stochastic tier should slot in as a fifth, with the rules explicit — code assertions wherever the property is checkable (schema, ID formats, no-PII, item budget), judge-based scoring only for prose quality, and a human spot-check sample that calibrates the judge and is re-run when the judge model changes.

### P1-2 — Guardrails and red-teaming are a gate, not a policy paragraph

OWASP's current prompt-injection entry explains why this cannot be delegated to "the model is aligned": LLMs "make no architectural distinction between 'instructions' and 'data'", so there is no parameterised-query equivalent, and memory persistence plus agentic tool execution extend the blast radius beyond the chat surface.[8] Vendor mitigations exist and are cheap: OpenAI's moderation endpoint classifies text and images and is free to use, with results intended to drive filtering or review routing[12]; Azure Prompt Shields detect user-prompt and document attacks, including hidden instructions in retrieved documents.[13]

The Steam angle makes this non-optional for a live-generated feature: the survey explicitly asks what guardrails are in place.[3] A defensible minimum is a pre-release adversarial suite (injection via player chat, via generated quest text fed back as context, via localisation strings) plus a policy document that names the categories blocked and the fallback behaviour when a check fires.

### P1-3 / P1-4 — A model or prompt change is a deploy with a rollback

AWS describes the three-stage pattern in operational terms: **shadow** runs the new version on a copy of live traffic and logs responses without showing them, comparing latency, cost and AI quality against baseline;[5] **A/B** routes a small statistically significant slice, e.g. 5%, to compare business metrics; **canary** starts at 1–5% of traffic and, "if any critical metric degrades, traffic is immediately and automatically rolled back to the previous stable version".[5] LaunchDarkly's argument for why this cannot be left to CI/CD is that a prompt lives in application code, so every prompt edit inherits a full build-and-release cycle, while output also shifts with context length and model version.[10] IBM's guarded-rollout doc supplies the automation half: metric guardrails with statistical comparison and an Auto-rollback toggle that returns the rollout to 0%.[11]

The failure mode without a kill switch is documented by Unleash's incident narrative — three hours of downtime because the only controls were `git push` and the cloud console — and its rule generalises cleanly to an LLM NPC service: "Every external call on a critical path should have its own switch, with a pre-approved fallback." [7]

Anthropic's own guidance starts one step earlier than the harness: write the criterion numerically on a held-out set — F1, non-toxic rate, latency — before building anything.[1] For this repo, `team-live-ops` already owns season/event planning and A/B via analytics-engineer, and `day-one-patch` already forces a written rollback plan — but only "before any code is written", with a manual trigger condition such as "if N or more S1 bugs are reported within X hours". Extending both to a **content drop or model swap** is a small edit with high leverage; it is P1 rather than P0 because it only bites once AI content is live.

### P1-5 — Remote content has its own versioning and revert problem

Unity's Addressables docs describe the mechanism precisely: at runtime the system checks for an updated **content catalog**, downloads it, and pulls newer AssetBundles; content-only updates exist so players do not re-download everything.[6] The operational detail that matters for a rollback plan is that `addressables_content_state.bin` "is required to efficiently publish content-only updates" and must be saved **per published full release, on every platform** — lose it and the cheap update path is gone.[6] On the storefront side, Steam treats owned DLC as an integral part of the game and updates it automatically when a patch is available.[17]

So "roll back the content drop" is not one action: it is revert the catalog pointer, keep the previous bundles addressable, and confirm per-platform state files still exist.[6] None of that is in `day-one-patch`, which reasons entirely about builds and patches.

### P2 — Parity items worth scheduling, not firefighting

Behaviour regression for game AI has usable prior art: one line of work turns gameplay logs into a formal planning model so runs can be replayed and compared, [16] and SAGE does semantic-aware gray-box regression testing of games with LLMs on two test environments (Overcooked Plus, Minecraft), reporting superior bug detection at lower execution cost than automated baselines. [20] For a studio of this size, golden-log replay on the agent layer is cheaper than an LLM-driven test generator.

Cost is real but unquantified by the vendors beyond list price: OpenAI publishes per-million-token prices per model tier, with the cheapest text tier (gpt-6-luna) listed in the $0.10 input / $0.50 output band — **vendor-reported list price, not a measured cost of ownership**.[15] Valve's own FAQ acknowledges the operational shape of this: a game connecting to a live-generated AI service "incurs ongoing costs for each input/output", and it suggests folding that into price, microtransactions, a subscription, or a DLC unlock.[3] Any P2 cost budget should therefore be written as a per-session unit-economics line, not a monthly bill.

### P3 — What not to build

Do not attempt seeded, byte-reproducible replay of LLM prose.[9] The variance measurement above is at temperature 0 and still moves up to 24% of rows on one task, so the correct target is determinism in the rules/tool layer with assertions on structured fields (does the quest reference an existing NPC, is the reward within budget, does the item ID resolve) and distributional checks on prose. Do not build a classifier — the moderation endpoint is free and maintained.[12][12] Do not chase public TRC/Lotcheck text: console certification requirements are under NDA and no primary source was found, so keep them as tier-gated placeholders the way `launch-checklist` already does with `platform.cert_tier`. And do not migrate the template's current single-run `>= 0.85` check into a runner unchanged — it encodes the exact anti-pattern the evidence argues against.[9][4]

## Eliminated / dead candidates

- **Vendor and consultancy blogs on canary/shadow for LLM changes** (`bards.ai`, `devopsness`, `khimananda.com`, `fahimfaisal.info`, `launchdarkly`'s competitors): read for orientation, dropped. Each restates the same pattern without operating detail; AWS's prescriptive guidance and IBM's guarded-rollout documentation carry the same claims with implementation specifics.[5][11]
- **SEO explainers of Steam's AI policy** (`steamaifilter.xyz`, `assetforgeindex.com`, `aiwiki.ai`, `tbreak.com`, `vgkami.com`, `blog.promise.legal`): all paraphrase the Content Survey. Valve's own survey page is short, current and unambiguous, so the primaries replaced them entirely.[3] One of them (`vgkami.com`) is retained only as a *secondary* signal that no ESRB/PEGI generative-AI descriptor exists — flagged as unconfirmed in the gaps.
- **Secondary eval-framework roundups** (`qaskills.sh`, `futureagi.com`, `openlayer.dev`, `freecodecamp.org`): superseded by OpenAI's and Anthropic's own eval documentation, which state the calibration and anti-pattern rules directly.[2][4][1]
- **OWASP Top 10 for LLMs 2023 PDF**: superseded by the 2025/2026 editions; only the current prompt-injection entry is cited.[8]
- **Unity Addressables 1.16–1.20 documentation**: the content-update workflow is materially the same but the 2.3 manual is the current one for the versions in use, so earlier manuals were dropped.[6]
- **Premium feature-flag vendor literature** (LaunchDarkly/Unleash product pages beyond the two cited posts): the *concepts* (kill switch with pre-approved fallback, prompt config outside application code) are cited from the two posts that argue them; the product pitches add nothing citable.[7][10]
- **Console certification "complete guide" sites** (`zerocade.in`, `code-note-vr`, `gamedevoutsourcing`): they present TRC/TCR/Lotcheck items without primary sourcing, and the underlying requirement documents are NDA. Excluded rather than cited, because a secondary restatement of NDA material cannot be verified — recorded as a gap instead.
- **`kindatechnical.com` / `helpmetest.com` "deterministic replays and AI playthroughs" posts**: the claim that replays are the standard game-testing primitive is better evidenced by the peer-reviewed planning-learning work and SAGE, which describe the mechanism and its costs.[16][20]

## Recommended lowest-effort order

1. **Write the sampling protocol first (P0-2), before any runner.** One page: n samples, pinned model ID + prompt revision, median/spread assertion, flake budget. It needs zero code, unblocks everything else, and stops the template's threshold from being copied into CI.
2. **Turn `origin: ai` into a disclosure artifact (P0-3).** The provenance fields already exist; add a `launch-checklist` item and a "re-survey trigger: content changed" line to the DLC path. Cheapest real risk reduction in the list — Valve asks a direct question and the repo already knows the answer per asset.[3]
3. **Extend `day-one-patch` from code to content (P1-5, P1-4).** Reuse the existing rollback-plan phase; add catalog revert, per-platform content-state retention, and a kill-switch row for any live model call. No new skill is needed.
4. **Implement the smallest honest version of P0-1.** One dataset directory, ~20 golden cases per AI feature, a script that runs n samples and reports median similarity + spread, wired into the existing regression invocation. Coverage should not expand before the protocol is agreed.
5. **Then P1-1 calibration and P1-3 shadow/canary**, in that order: a judge without calibration is a coin flip with a rubric, and a canary without an eval baseline has nothing to compare against.

## No source found for

- **Console certification specifics for DLC content updates** (Nintendo Lotcheck, Sony TRC/TCR, Xbox XR): requirements are NDA; no public primary source located. Cited secondary material only confirms the NDA regime, so this stays a constraint, not a finding.
- **An explicit ESRB or PEGI generative-AI content descriptor**: not present in the ESRB FAQ text extracted here; one secondary explainer also reports finding none.[18] Unresolved, not disproven.
- **Save-game compatibility rules for AI-generated content** (storing prompt/model revision alongside generated quest or dialogue state): no primary or vendor source found.
- **Vendor-published latency or rate-limit SLOs for real-time LLM dialogue at player scale**: OpenAI publishes price, not a latency guarantee for this use case;[15] no source states a defensible budget.
- **Telemetry-triggered auto-rollback documented specifically for live *game* content drops** (as opposed to SaaS feature flags): only generic platform documentation found.[11][11]

<!-- SOURCES -->

## Sources

[1] https://platform.claude.com/docs/en/test-and-evaluate/develop-tests — Anthropic: Define success criteria and build evaluations
    > "More questions with slightly lower signal automated grading is better than fewer questions with high-quality human hand-graded evals"
[2] https://developers.openai.com/api/docs/guides/evaluation-best-practices — OpenAI: Evaluation best practices
    > "Generative AI is variable. Models sometimes produce different output from the same input, which makes traditional software testing methods insufficient for AI architectures"
[3] https://partner.steamgames.com/doc/gettingstarted/contentsurvey — Steamworks: Content Survey (generative AI disclosure)
    > "in the Content Survey, you'll need to tell us what kind of guardrails you're putting on your AI to ensure it's not generating illegal content"
[4] https://www.anthropic.com/research/demystifying-evals-for-ai-agents — Anthropic: Demystifying evals for AI agents
    > "Non-deterministic More expensive than code Requires calibration with human graders for accuracy"
[5] https://docs.aws.amazon.com/prescriptive-guidance/latest/gen-ai-lifecycle-operational-excellence/prod-monitoring-advanced-operations.html — AWS Prescriptive Guidance: Advanced operations for generative AI applications in production
    > "If any critical metric degrades, traffic is immediately and automatically rolled back to the previous stable version"
[6] https://docs.unity3d.com/Packages/com.unity.addressables@2.3/manual/content-update-builds-overview.html — Unity Addressables 2.3: Content update builds overview
    > "When you distribute content remotely, you can make content changes without needing to rebuild and republish your entire application"
[7] https://www.getunleash.io/blog/operational-kill-switches-production — Unleash: Feature flags for running production (kill switches)
    > "Every external call on a critical path should have its own switch, with a pre-approved fallback"
[8] https://genai.owasp.org/llm2026/llm012026-prompt-injection — OWASP GenAI: LLM01:2026 Prompt Injection
    > "LLMs make no architectural distinction between “instructions” and “data” (both are tokens on the same stream)"
[9] https://arxiv.org/html/2610.13823v1 — Same Query, Different Answer: Run-to-Run Variance in Semantic Query Processing (arXiv 2610.13823)
    > "At temperature 0, between 0.07% and 10.2% of rows change their operator output over five executions"
[10] https://launchdarkly.com/blog/why-ai-model-deployments-break-standard-cicd — LaunchDarkly: Why AI deployment breaks standard CI/CD
    > "An LLM's outputs change with prompt configuration, context length, and model version"
[11] https://cloud.ibm.com/docs/app-configuration?topic=app-configuration-ac-guarded-rollout — IBM Cloud: Configuring guarded rollout (auto rollback)
    > "App Configuration rolls back the rollout to 0% automatically if you have enabled the Auto rollback toggle"
[12] https://developers.openai.com/api/docs/guides/moderation.md — OpenAI: Moderation guide
    > "Use the results to enforce your application's policy, such as filtering content, routing a request for review"
[13] https://learn.microsoft.com/en-us/azure/ai-services/content-safety/concepts/jailbreak-detection — Microsoft Learn: Prompt Shields (jailbreak detection)
    > "Prompt Shields detect attempts to manipulate your model's behavior through adversarial inputs"
[14] https://platform.claude.com/docs/en/about-claude/models/model-ids-and-versions — Anthropic: Model IDs and versioning
    > "For the 4.6 generation and later, the dateless ID is the canonical model ID for that release. It maps to a single, fixed model snapshot. Anthropic does not update the weights or configuration of an existing model ID."
[15] https://developers.openai.com/api/docs/pricing.md — OpenAI API: Pricing
    > "Standard pricing data"
[16] https://arxiv.org/abs/2402.12393 — On Automating Video Game Regression Testing by Planning and Learning (arXiv 2402.12393)
    > "The basic idea is to generate detailed gameplay logs and apply action model learning to obtain a formal model"
[17] https://partner.steamgames.com/doc/store/application/dlc — Steamworks: Downloadable Content (DLC)
    > "Steam automatically updates the content when a patch is available and installs the content when the user installs the game"
[18] https://www.esrb.org/faqs — ESRB: Frequently Asked Questions
    > "Some raters are also required to play-test games post-release to ensure that complete and accurate content disclosure was provided to ESRB"
[19] https://digital-strategy.ec.europa.eu/en/faqs/transparency-obligations-under-article-50-ai-act — European Commission: Transparency obligations under Article 50 of the AI Act
    > "Providers must also ensure that the outputs of their generative AI systems are marked with effective, reliable, robust and interoperable machine-readable marks that enable the outputs to be detected as generated or manipulated by AI systems."
[20] https://arxiv.org/abs/2512.00560 — SAGE: Semantic-Aware Gray-Box Game Regression Testing with LLMs (arXiv 2512.00560)
    > "Across all environments, SAGE achieves superior bug detection with significantly lower execution cost, while demonstrating strong adaptability to version updates."
