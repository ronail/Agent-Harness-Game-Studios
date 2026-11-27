# Team Management Plugin Design

**Based on:** Fork & extend `agents-hub` (MIT licensed) — least work, maximum reuse

---

## Problem

Hermes runs many profiles (CEO, tech lead, devs, marketing, support). Once there are more than 2–3, it's hard to see:
- Who is doing what (live status, current task, active tool)
- What needs human approval (blocked Kanban cards, permission requests, cron failures)
- Team capacity and performance (success rate, cost, latency per agent)
- Kanban board overview with ability to assign/reassign cards

Existing `agents-hub` already solves 80% of this at `/hub`. We need a dedicated **Team Management** page at `/team-management` with a management-first UI (not chat-first).

---

## Approach

**Fork `mynamezxc/hermes-agent-hub` → `hermes-team-management`**

- Keep agents-hub's backend (`/api/plugins/agents-hub`), skills, data model (`TEAM.md`, `team.json`)
- Add new desktop page at `/team-management` with 5 tabs
- Reuse backend REST endpoints; add 2 new endpoints for metrics + unified approvals
- Contribute useful changes upstream

---

## UI: `/team-management` Page (5 Tabs)

| Tab | Purpose | Data Source |
|-----|---------|-------------|
| **Roster** | CRUD agents: name, role, profile, skills[], reportsTo, avatar. Read/write `TEAM.md` + `team.json` (agents-hub compatible) | `GET/POST/PATCH/DELETE /api/plugins/agents-hub/team` |
| **Live Status** | Real-time grid: agent \| profile \| model \| current task \| active tool \| goal \| last heartbeat. Auto-refresh 5s | `host.onEvent('session:*')` + `GET /api/plugins/agents-hub/agents` + `GET /kanban/list` + `GET /cron/list` |
| **Approvals** | Unified "needs-you" queue: blocked Kanban cards, permission requests, cron failures, stalled agents. One-click Approve/Reject/Steer per item | `GET /kanban/list?status=blocked` + gateway approval events + `GET /cron/list?status=failed` |
| **Kanban** | Embedded board (read-only default): columns = statuses, cards show assignee avatar, title, parent links. Click → drawer with full context + "Assign to..." dropdown (roster agents). Write via `kanban_create/link/block/complete` | `GET /kanban/board` + `POST /kanban/create` etc. |
| **Metrics** | Per-agent: success rate, avg turn time, tool error rate, token cost (7d/30d), tasks completed. Queries gateway run history + `plan_usage` | `GET /api/plugins/agents-hub/metrics?window=7d\|30d` (new endpoint) |

### Shared Chrome
- Sidebar nav entry: **Team Management** → `/team-management`
- Command palette: "Team Management"
- Status bar chip: "Team: N agents, M live"

---

## Backend Extensions (minimal)

### New REST Endpoints (in `dashboard/plugin_api.py`)

```python
# GET /api/plugins/agents-hub/metrics?window=7d&profile=all
# Returns: { agents: [{ id, successRate, avgTurnMs, toolErrorRate, tokensIn, tokensOut, estCostUsd, tasksCompleted }] }

# GET /api/plugins/agents-hub/approvals
# Returns: { items: [{ type: 'kanban'|'permission'|'cron', id, agent, title, detail, ageMs, actions: ['approve','reject','steer'] }] }
```

### Data Sources (existing Hermes APIs)
- Run history: `host.request('runs/list', { profile, limit: 1000 })`
- Plan usage: `host.request('plan_usage', { profile, window: '7d' })`
- Kanban: `host.request('kanban/list', { status: 'blocked' })`
- Cron: `host.request('cron/list', { status: 'failed' })`

---

## Desktop Plugin Structure

```
hermes-team-management/
├── desktop/
│   └── plugin.js          # Single ESM file, registers page at /team-management
├── dashboard/
│   └── plugin_api.py      # Extended from agents-hub (add 2 endpoints)
├── skills/                # Reuse agents-hub skills unchanged
│   ├── hub-operating/
│   ├── team-coordination/
│   └── hub-setup/
├── plugin.yaml            # Metadata, id: "team-management"
├── LICENSE                # MIT (preserve agents-hub copyright + add ours)
└── README.md
```

---

## Installation

```bash
# From fork
hermes plugins install <your-fork-url> --enable

# Enable desktop half: Settings → Plugins → Team Management (Desktop toggle)
# Open: Sidebar → Team Management  OR  Ctrl+K → "Team Management"
```

---

## Security

- Read-only by default
- Write actions (assign card, approve, create card) require explicit confirm dialog
- No auto-approval; every permission answer is owner's click
- Reuses agents-hub's approval flow

---

## v1 Scope (4 weeks)

| Week | Deliverable |
|------|-------------|
| 1 | Fork repo, set up dev env, add `/team-management` page skeleton with 5 tabs (Roster, Live, Approvals, Kanban, Metrics) — read-only |
| 2 | Wire Live Status tab (real-time grid, 5s poll + session events), wire Roster CRUD (reuse agents-hub team API) |
| 3 | Wire Approvals tab (unified queue), wire Kanban tab (embedded board + assign drawer), add Metrics backend endpoint |
| 4 | Wire Metrics tab, polish UI, add sidebar nav + command palette + status bar, test with 10+ profiles, write README |

---

## v2 Ideas (out of scope)

- Cross-agent memory viewer tab
- Workload balancer (auto-assign suggestions based on skills + load)
- Historical metrics charts (trend lines)
- Mobile/responsive layout
- Web dashboard companion

---

## Decision Log

- **2026-11-27**: Chose fork & extend agents-hub over fresh plugin or override. Reason: agents-hub already has roster, live status, Kanban, approvals, scheduled jobs, skills, backend — covers 80% of v1. MIT license allows commercial fork.
- **2026-11-27**: Page at `/team-management` (not override `/hub`). Reason: management-first UI differs from chat-first; keep agents-hub intact for users who prefer it.
- **2026-11-27**: Reuse agents-hub skills unchanged. Reason: `hub-operating`, `team-coordination`, `hub-setup` teach agents to use the Hub; they work identically for Team Management.