# Team Management Plugin Implementation Plan

> **For Hermes:** Use subagent-driven-development skill to implement this plan task-by-task.
> **Subagent Integration:** Each task will be executed via `delegate_task` with a fresh subagent. See subagent-driven-development skill for implementer/spec-reviewer/code-quality-reviewer prompt templates.

**Goal:** Build a Team Management desktop plugin by forking `agents-hub` — adds `/team-management` page with 5 tabs (Roster, Live Status, Approvals, Kanban, Metrics) for managing AI agent teams in Hermes.

**Architecture:** Fork `mynamezxc/hermes-agent-hub` → `hermes-team-management`. Reuse agents-hub backend (`/api/plugins/agents-hub`), skills, data model (`TEAM.md`, `team.json`). Add 2 new REST endpoints for metrics + unified approvals. New desktop page at `/team-management` registers via `ROUTES_AREA` + sidebar nav.

**Tech Stack:** Hermes Desktop Plugin SDK (`@hermes/plugin-sdk`), React (jsx-runtime), Python FastAPI backend, SQLite (existing kanban.db, state.db), Hermes gateway RPC (`host.request`, `host.onEvent`)

**Spec Reference:** `docs/superpowers/specs/2026-11-27-team-management-plugin-design.md`

**Subagent Model Assignments:**

| Task | Model | Reason |
|------|-------|--------|
| 1-2: Setup/Infrastructure | `deepseek/deepseek-chat-v4-0324:free` | Fast, cheap, mechanical tasks |
| 3-5: Core Logic | `nvidia/nemotron-3-ultra:free` | Strong reasoning for complex implementation |
| 6-7: Integration/Edge Functions | `nvidia/nemotron-3-ultra:free` | Deno/server code, multi-file coordination |
| 8+: Tests/E2E | `qwen/qwen-3.7-72b-instruct:free` | Good for Playwright/integration patterns |
| Reviewers (all) | `nvidia/nemotron-3-ultra:free` | Spec compliance + code quality need best reasoning |

---

## Subagent Context Bundle

**Project Root:** `/Users/ronail/Projects/Agent-Harness-Game-Studios` (but plugin installs to `~/.hermes/plugins/hermes-team-management/` and `~/.hermes/desktop-plugins/team-management/`)

**Key Files to Understand:**
- `~/.hermes/plugins/agents-hub/dashboard/plugin_api.py` — existing backend endpoints
- `~/.hermes/plugins/agents-hub/desktop/plugin.js` — existing desktop page (50KB, study for patterns)
- `~/.hermes/plugins/agents-hub/skills/` — three skills (hub-operating, team-coordination, hub-setup)
- `~/.hermes/plugins/agents-hub/plugin.yaml` — plugin manifest

**Hermes APIs Available in Desktop Plugin:**
- `host.request(method, params)` — gateway JSON-RPC (sessions, kanban, cron, config, etc.)
- `host.onEvent(type, fn)` — live gateway events (`session:*`, `kanban:*`, `cron:*`)
- `ctx.rest(path, { method, body })` — call plugin's own Python backend at `/api/plugins/<id>`
- `ctx.storage.get/set/remove` — plugin-local persistence
- `ctx.register({ id, area, render, data })` — contribute UI (areas: `ROUTES_AREA`, `SIDEBAR_NAV_AREA`, `PALETTE_AREA`, `KEYBINDS_AREA`, `statusBar.right`)

**Data Schemas (from agents-hub backend):**

```python
# GET /api/plugins/agents-hub/agents
{ "agents": [{ "id", "name", "profile", "model", "provider", "status", "current_task", "current_tool", "goal", "last_heartbeat", "avatar" }] }

# GET /api/plugins/agents-hub/team
{ "team": [{ "id", "name", "role", "profile", "skills", "reports_to", "avatar" }] }

# GET /api/plugins/agents-hub/kanban/board
{ "columns": [{ "id", "label", "cards": [{ "id", "title", "assignee", "status", "parent_ids", "summary" }] }] }

# POST /api/plugins/agents-hub/team (create agent)
# PATCH /api/plugins/agents-hub/team/{id} (update agent)
# DELETE /api/plugins/agents-hub/team/{id} (delete agent)
```

**New Endpoints to Add:**

```python
# GET /api/plugins/agents-hub/metrics?window=7d&profile=all
{ "agents": [{ "id", "success_rate", "avg_turn_ms", "tool_error_rate", "tokens_in", "tokens_out", "est_cost_usd", "tasks_completed" }] }

# GET /api/plugins/agents-hub/approvals
{ "items": [{ "type": "kanban"|"permission"|"cron", "id", "agent", "title", "detail", "age_ms", "actions": ["approve","reject","steer"] }] }
```

**Existing Hermes Gateway Methods to Use:**
- `kanban/list` — `{ status?, assignee?, limit? }` → list tasks
- `kanban/board` — `{ board? }` → full board with columns
- `kanban/create` — `{ title, body, assignee, parents? }` → create task
- `kanban/link` — `{ parent_id, child_id }` — link tasks
- `kanban/block` — `{ task_id, reason }` — block task
- `kanban/complete` — `{ task_id, summary, metadata }` — complete task
- `cron/list` — `{ profile?, status? }` — list cron jobs
- `runs/list` — `{ profile?, limit? }` — run history
- `plan_usage` — `{ profile?, window? }` — token usage
- `session/list` — `{ profile? }` — active sessions

---

## Implementation Tasks

### Task 1: Fork agents-hub Repo & Set Up Dev Environment

**Objective:** Create `hermes-team-management` fork with renamed identifiers, install locally for development.

**Files:**
- Create: `~/.hermes/plugins/hermes-team-management/` (entire fork)
- Create: `~/.hermes/desktop-plugins/team-management/plugin.js` (symlink or copy)
- Modify: `plugin.yaml` — change `name: agents-hub` → `name: team-management`, update `title`, `description`
- Modify: `__init__.py` — update plugin registration name
- Modify: `desktop/plugin.js` — change `PLUGIN_ID = 'agents-hub'` → `'team-management'`, `HUB_PATH = '/hub'` → `'/team-management'`

**Step 1: Fork & Clone**
```bash
cd ~/Projects
git clone https://github.com/mynamezxc/hermes-agent-hub.git hermes-team-management
cd hermes-team-management
# Update remote to your fork
```

**Step 2: Rename Identifiers**
```bash
# plugin.yaml
sed -i '' 's/name: agents-hub/name: team-management/' plugin.yaml
sed -i '' 's/title: Agents Hub/title: Team Management/' plugin.yaml
sed -i '' 's/description: "One Hermes Desktop page to chat with, steer and coordinate every profile.*/description: "Team management page for Hermes: roster, live status, approvals queue, Kanban board, and agent metrics."/' plugin.yaml

# __init__.py
sed -i '' 's/agents-hub/team-management/g' __init__.py

# desktop/plugin.js
sed -i '' "s/const PLUGIN_ID = 'agents-hub'/const PLUGIN_ID = 'team-management'/" desktop/plugin.js
sed -i '' "s/const HUB_PATH = '\\/hub'/const HUB_PATH = '\\/team-management'/" desktop/plugin.js
```

**Step 3: Install Locally**
```bash
# Agent half
mkdir -p ~/.hermes/plugins/hermes-team-management
cp -r dashboard skills __init__.py plugin.yaml plugin.yaml ~/.hermes/plugins/hermes-team-management/
echo "team-management" >> ~/.hermes/config.yaml  # under plugins.enabled (or use hermes plugins enable)

# Desktop half
mkdir -p ~/.hermes/desktop-plugins/team-management
cp desktop/plugin.js ~/.hermes/desktop-plugins/team-management/plugin.js

# Restart gateway + reload desktop plugins
hermes gateway restart
# In Desktop: Cmd+K → "Reload desktop plugins"
```

**Step 4: Verify**
- Open Hermes Desktop → Sidebar should show "Team Management" entry
- Navigate to `/team-management` — should load (initially empty, reusing agents-hub UI)
- Check `hermes plugins list` shows `team-management` enabled

**Commit:**
```bash
git add -A
git commit -m "chore: fork agents-hub → team-management, rename identifiers"
```

---

### Task 2: Add Sidebar Nav + Command Palette + Status Bar Contributions

**Objective:** Register `/team-management` page in sidebar, add palette command, add status bar chip.

**Files:**
- Modify: `desktop/plugin.js` — add `ctx.register` calls for `ROUTES_AREA`, `SIDEBAR_NAV_AREA`, `PALETTE_AREA`, `statusBar.right`

**Step 1: Add Route Registration** (in `register(ctx)` function)
```javascript
// Full page at /team-management
ctx.register({
  id: 'team-management-page',
  area: ROUTES_AREA,
  data: { path: '/team-management' },
  render: () => jsx(TeamManagementPage, { ctx })
})

// Sidebar nav entry
ctx.register({
  id: 'team-management-nav',
  area: SIDEBAR_NAV_AREA,
  data: { path: '/team-management', label: 'Team Management', codicon: 'organization' }
})

// Command palette
ctx.register({
  id: 'team-management-palette',
  area: PALETTE_AREA,
  data: {
    title: 'Team Management',
    description: 'Open team management page',
    action: () => host.navigate('/team-management')
  }
})

// Status bar chip
ctx.register({
  id: 'team-management-status',
  area: 'statusBar.right',
  order: 100,
  render: () => jsx(StatusChip, { ctx })
})
```

**Step 2: Create Minimal `TeamManagementPage` Component**
```javascript
function TeamManagementPage({ ctx }) {
  const [tab, setTab] = useState('roster')
  const tabs = [
    { id: 'roster', label: 'Roster', icon: 'account' },
    { id: 'live', label: 'Live Status', icon: 'pulse' },
    { id: 'approvals', label: 'Approvals', icon: 'alert-circle' },
    { id: 'kanban', label: 'Kanban', icon: 'kanban' },
    { id: 'metrics', label: 'Metrics', icon: 'graph-line' }
  ]
  return jsx('div', { className: 'tm-root' }, [
    jsx('div', { className: 'tm-tabs' }, tabs.map(t =>
      jsx('button', { key: t.id, className: cx('tm-tab', tab === t.id && 'active'), onClick: () => setTab(t.id) },
        jsx(Codicon, { name: t.icon }), t.label
      )
    )),
    jsx('div', { className: 'tm-content' }, tab === 'roster' && 'Roster tab coming soon...')
  ])
}
```

**Step 3: Create `StatusChip` Component**
```javascript
function StatusChip({ ctx }) {
  const agents = useHubAgents() // hook to fetch agent count from backend
  const live = agents.filter(a => a.status === 'active').length
  return jsx('span', { className: 'tm-status-chip' }, `Team: ${agents.length} agents, ${live} live`)
}
```

**Step 4: Test**
- Reload desktop plugins (Cmd+K → "Reload desktop plugins")
- Verify sidebar shows "Team Management" with organization icon
- Click → navigates to `/team-management`
- Cmd+K → "Team Management" → navigates
- Status bar shows chip

**Commit:**
```bash
git add desktop/plugin.js
git commit -m "feat: add /team-management route, sidebar nav, palette command, status bar"
```

---

### Task 3: Implement Roster Tab (CRUD for Team Agents)

**Objective:** Full CRUD for team roster — create, read, update, delete agents with name, role, profile, skills[], reportsTo, avatar. Reuse agents-hub's `/api/plugins/agents-hub/team` endpoints.

**Files:**
- Modify: `desktop/plugin.js` — add `RosterTab` component, wire into `TeamManagementPage`
- Backend: No changes needed (reuse existing endpoints)

**Step 1: Add Roster State & Fetch**
```javascript
// In TeamManagementPage or custom hook
const [roster, setRoster] = useState([])
const [loading, setLoading] = useState(true)

useEffect(() => {
  ctx.rest('/team').then(r => { setRoster(r.team); setLoading(false) })
}, [])
```

**Step 2: Build `RosterTab` Component**
```javascript
function RosterTab({ roster, onChange, ctx }) {
  const [editing, setEditing] = useState(null)
  const [form, setForm] = useState({ name: '', role: '', profile: '', skills: '', reports_to: '', avatar: '' })

  const profiles = useProfiles() // fetch from host.request('profile/list')

  const handleSubmit = async (e) => {
    e.preventDefault()
    const data = { ...form, skills: form.skills.split(',').map(s => s.trim()).filter(Boolean) }
    if (editing) {
      await ctx.rest(`/team/${editing}`, { method: 'PATCH', body: data })
    } else {
      await ctx.rest('/team', { method: 'POST', body: data })
    }
    setEditing(null)
    onChange() // refresh
  }

  return jsx('div', { className: 'tm-roster' }, [
    jsx('button', { className: 'tm-add-btn', onClick: () => { setForm(initialForm); setEditing(null) } }, 'Add Agent'),
    roster.map(agent => jsx('div', { key: agent.id, className: 'tm-agent-row' }, [
      jsx(Avatar, { src: agent.avatar, fallback: agent.name }),
      jsx('div', { className: 'tm-agent-info' }, [
        jsx('strong', {}, agent.name),
        jsx('span', { className: 'tm-role' }, agent.role),
        jsx('span', { className: 'tm-profile' }, agent.profile),
      ]),
      jsx('button', { onClick: () => { setForm(agent); setEditing(agent.id) } }, 'Edit'),
      jsx('button', { onClick: () => ctx.rest(`/team/${agent.id}`, { method: 'DELETE' }).then(onChange) }, 'Delete'),
    ])),
    editing && jsx(RosterForm, { form, setForm, onSubmit: handleSubmit, onCancel: () => setEditing(null), profiles })
  ])
}
```

**Step 3: `RosterForm` Component**
```javascript
function RosterForm({ form, setForm, onSubmit, onCancel, profiles }) {
  return jsx('form', { onSubmit, className: 'tm-form' }, [
    jsx('input', { placeholder: 'Name', value: form.name, onChange: e => setForm({...form, name: e.target.value}) }),
    jsx('input', { placeholder: 'Role', value: form.role, onChange: e => setForm({...form, role: e.target.value}) }),
    jsx(Select, { options: profiles.map(p => ({ value: p.id, label: p.name })), value: form.profile, onChange: v => setForm({...form, profile: v}) }),
    jsx('input', { placeholder: 'Skills (comma-separated)', value: form.skills, onChange: e => setForm({...form, skills: e.target.value}) }),
    jsx(Select, { options: [{value:'',label:'None'}, ...roster.map(a=>({value:a.id,label:a.name}))], value: form.reports_to, onChange: v => setForm({...form, reports_to: v}) }),
    jsx('div', { className: 'tm-form-actions' }, [
      jsx('button', { type: 'submit' }, editing ? 'Save' : 'Create'),
      jsx('button', { type: 'button', onClick: onCancel }, 'Cancel'),
    ])
  ])
}
```

**Step 4: Test**
- Navigate to `/team-management` → Roster tab
- Click "Add Agent" → fill form → submit → appears in list
- Click "Edit" → modify → save → updates
- Click "Delete" → confirms → removes
- Verify `TEAM.md` and `team.json` updated in `~/.hermes/agents-hub/` (or new location)

**Commit:**
```bash
git add desktop/plugin.js
git commit -m "feat: roster tab with full CRUD"
```

---

### Task 4: Implement Live Status Tab (Real-Time Agent Grid)

**Objective:** Real-time grid showing all agents with: profile, model, current task, active tool, goal, last heartbeat. Auto-refresh 5s + live `session:*` events.

**Files:**
- Modify: `desktop/plugin.js` — add `LiveStatusTab` component
- Backend: No new endpoints (reuse `/api/plugins/agents-hub/agents` + `host.onEvent`)

**Step 1: Add Live Data Hook**
```javascript
function useLiveAgents(ctx) {
  const [agents, setAgents] = useState([])
  const [now, setNow] = useState(Date.now())

  // Initial fetch
  useEffect(() => {
    ctx.rest('/agents').then(r => setAgents(r.agents))
    const interval = setInterval(() => setNow(Date.now()), 5000)
    return () => clearInterval(interval)
  }, [ctx])

  // Live session events
  useEffect(() => {
    const dispose = host.onEvent('session:*', (evt) => {
      setAgents(prev => prev.map(a => a.id === evt.profile ? { ...a, ...evt.payload, last_heartbeat: Date.now() } : a))
    })
    return dispose
  }, [])

  return agents.map(a => ({ ...a, last_seen_rel: relTime(a.last_heartbeat, now) }))
}
```

**Step 2: Build `LiveStatusTab` Component**
```javascript
function LiveStatusTab({ ctx }) {
  const agents = useLiveAgents(ctx)

  return jsx('div', { className: 'tm-live' }, [
    jsx('table', { className: 'tm-live-table' }, [
      jsx('thead', {}, jsx('tr', {}, [
        'Agent', 'Profile', 'Model', 'Current Task', 'Active Tool', 'Goal', 'Last Seen'
      ].map(h => jsx('th', { key: h }, h)))),
      jsx('tbody', {}, agents.map(a => jsx('tr', { key: a.id }, [
        jsx('td', {}, jsx(Avatar, { src: a.avatar, fallback: a.name })),
        jsx('td', {}, a.profile),
        jsx('td', {}, `${a.model} (${a.provider})`),
        jsx('td', { className: 'tm-task' }, a.current_task || '—'),
        jsx('td', { className: 'tm-tool' }, a.current_tool || '—'),
        jsx('td', { className: 'tm-goal' }, a.goal || '—'),
        jsx('td', { className: 'tm-time' }, a.last_seen_rel),
      ])))
    ])
  ])
}
```

**Step 3: Test**
- Start 2-3 agent profiles with active sessions
- Navigate to Live Status tab
- Verify grid shows all agents with correct data
- Trigger a tool call in one agent → verify "Active Tool" updates live
- Wait 5s → verify "Last Seen" updates

**Commit:**
```bash
git add desktop/plugin.js
git commit -m "feat: live status tab with real-time updates"
```

---

### Task 5: Add Metrics Backend Endpoint

**Objective:** Add `GET /api/plugins/agents-hub/metrics?window=7d&profile=all` to Python backend. Computes per-agent: success rate, avg turn time, tool error rate, token cost, tasks completed.

**Files:**
- Modify: `dashboard/plugin_api.py` — add `/metrics` route
- Test: `tests/test_metrics.py` — unit test for computation logic

**Step 1: Add Metrics Route**
```python
# dashboard/plugin_api.py
from fastapi import Query
from datetime import datetime, timedelta

@router.get("/metrics")
async def get_metrics(window: str = Query("7d"), profile: str = Query("all")):
    # Parse window
    days = 7 if window == "7d" else 30
    since = datetime.utcnow() - timedelta(days=days)

    # Get all profiles or specific
    profiles = [profile] if profile != "all" else get_all_profiles()

    results = []
    for p in profiles:
        # Run history
        runs = await host_request("runs/list", {"profile": p, "limit": 1000})
        runs = [r for r in runs if r["started_at"] >= since.timestamp()]

        # Plan usage
        usage = await host_request("plan_usage", {"profile": p, "window": window})

        # Kanban tasks completed
        tasks = await host_request("kanban/list", {"assignee": p, "status": "done", "limit": 1000})
        tasks = [t for t in tasks if t["completed_at"] and t["completed_at"] >= since.timestamp()]

        # Compute
        total = len(runs)
        succeeded = len([r for r in runs if r["status"] in ("done", "success", "completed")])
        failed = len([r for r in runs if r["status"] in ("failed", "error")])
        tool_errors = sum(r.get("tool_errors", 0) for r in runs)
        turn_times = [r["duration_ms"] for r in runs if r.get("duration_ms")]

        results.append({
            "id": p,
            "success_rate": succeeded / total if total else 0,
            "avg_turn_ms": sum(turn_times) / len(turn_times) if turn_times else 0,
            "tool_error_rate": tool_errors / total if total else 0,
            "tokens_in": usage.get("tokens_in", 0),
            "tokens_out": usage.get("tokens_out", 0),
            "est_cost_usd": usage.get("est_cost_usd", 0),
            "tasks_completed": len(tasks)
        })

    return {"agents": results}
```

**Step 2: Write Unit Test**
```python
# tests/test_metrics.py
import pytest
from datetime import datetime, timedelta
from dashboard.plugin_api import compute_metrics  # extract pure function

def test_compute_metrics_basic():
    runs = [
        {"status": "done", "duration_ms": 1000, "tool_errors": 0, "started_at": (datetime.utcnow() - timedelta(days=1)).timestamp()},
        {"status": "done", "duration_ms": 2000, "tool_errors": 1, "started_at": (datetime.utcnow() - timedelta(days=2)).timestamp()},
        {"status": "failed", "duration_ms": 500, "tool_errors": 2, "started_at": (datetime.utcnow() - timedelta(days=3)).timestamp()},
    ]
    usage = {"tokens_in": 1000, "tokens_out": 500, "est_cost_usd": 0.001}
    tasks = [{"completed_at": (datetime.utcnow() - timedelta(days=1)).timestamp()}]

    result = compute_metrics(runs, usage, tasks, days=7)

    assert result["success_rate"] == 2/3
    assert result["avg_turn_ms"] == 1166  # (1000+2000+500)/3
    assert result["tool_error_rate"] == 3/3
    assert result["tokens_in"] == 1000
    assert result["tasks_completed"] == 1

def test_compute_metrics_empty():
    result = compute_metrics([], {"tokens_in": 0, "tokens_out": 0, "est_cost_usd": 0}, [], days=7)
    assert result["success_rate"] == 0
    assert result["avg_turn_ms"] == 0
    assert result["tool_error_rate"] == 0
```

**Step 3: Run Test**
```bash
cd ~/.hermes/plugins/hermes-team-management
python -m pytest tests/test_metrics.py -v
# Expected: 2 passed
```

**Step 4: Manual Verify**
```bash
curl "http://localhost:PORT/api/plugins/team-management/metrics?window=7d"
# Should return JSON with agents array
```

**Commit:**
```bash
git add dashboard/plugin_api.py tests/test_metrics.py
git commit -m "feat: add /metrics backend endpoint with tests"
```

---

### Task 6: Add Approvals Backend Endpoint

**Objective:** Add `GET /api/plugins/agents-hub/approvals` — unified "needs-you" queue: blocked Kanban cards, permission requests, cron failures.

**Files:**
- Modify: `dashboard/plugin_api.py` — add `/approvals` route

**Step 1: Add Approvals Route**
```python
@router.get("/approvals")
async def get_approvals():
    items = []

    # Blocked Kanban cards
    blocked = await host_request("kanban/list", {"status": "blocked", "limit": 100})
    for card in blocked:
        items.append({
            "type": "kanban",
            "id": card["id"],
            "agent": card["assignee"],
            "title": card["title"],
            "detail": card.get("block_reason", "Blocked"),
            "age_ms": int((datetime.utcnow().timestamp() - card["updated_at"]) * 1000),
            "actions": ["approve", "reject", "steer"]
        })

    # Cron failures
    cron_failed = await host_request("cron/list", {"status": "failed", "limit": 50})
    for job in cron_failed:
        items.append({
            "type": "cron",
            "id": job["id"],
            "agent": job["profile"],
            "title": f"Cron failed: {job['name']}",
            "detail": job.get("last_error", "Unknown error"),
            "age_ms": int((datetime.utcnow().timestamp() - job["last_run"]) * 1000),
            "actions": ["retry", "disable"]
        })

    # Sort by age (newest first)
    items.sort(key=lambda x: -x["age_ms"])

    return {"items": items}
```

**Step 2: Test**
```bash
curl "http://localhost:PORT/api/plugins/team-management/approvals"
# Should return items array with kanban + cron entries
```

**Commit:**
```bash
git add dashboard/plugin_api.py
git commit -m "feat: add /approvals backend endpoint"
```

---

### Task 7: Implement Approvals Tab (Unified Needs-You Queue)

**Objective:** Frontend for approvals — list blocked Kanban cards, permission requests, cron failures with one-click Approve/Reject/Steer.

**Files:**
- Modify: `desktop/plugin.js` — add `ApprovalsTab` component

**Step 1: Build `ApprovalsTab` Component**
```javascript
function ApprovalsTab({ ctx }) {
  const [approvals, setApprovals] = useState([])
  const [loading, setLoading] = useState(true)

  const fetch = useCallback(async () => {
    const r = await ctx.rest('/approvals')
    setApprovals(r.items)
    setLoading(false)
  }, [ctx])

  useEffect(() => { fetch(); const i = setInterval(fetch, 10000); return () => clearInterval(i) }, [fetch])

  const handleAction = async (item, action) => {
    if (item.type === 'kanban') {
      if (action === 'approve') await host.request('kanban/complete', { task_id: item.id, summary: 'Approved via Team Management' })
      if (action === 'reject') await host.request('kanban/block', { task_id: item.id, reason: 'Rejected via Team Management' })
      if (action === 'steer') host.navigate(`/hub?agent=${item.agent}&card=${item.id}`)
    }
    if (item.type === 'cron') {
      if (action === 'retry') await host.request('cron/run', { job_id: item.id })
      if (action === 'disable') await host.request('cron/pause', { job_id: item.id })
    }
    fetch()
  }

  if (loading) return jsx('div', { className: 'tm-loading' }, 'Loading approvals...')
  if (approvals.length === 0) return jsx('div', { className: 'tm-empty' }, 'No items needing your attention')

  return jsx('div', { className: 'tm-approvals' }, approvals.map(item => jsx('div', { key: item.id, className: 'tm-approval-card' }, [
    jsx('div', { className: 'tm-approval-header' }, [
      jsx('span', { className: 'tm-type' }, item.type.toUpperCase()),
      jsx('span', { className: 'tm-agent' }, item.agent),
      jsx('span', { className: 'tm-age' }, relTime(Date.now() - item.age_ms)),
    ]),
    jsx('div', { className: 'tm-title' }, item.title),
    jsx('div', { className: 'tm-detail' }, item.detail),
    jsx('div', { className: 'tm-actions' }, item.actions.map(a =>
      jsx('button', { key: a, onClick: () => handleAction(item, a) }, a.charAt(0).toUpperCase() + a.slice(1))
    ))
  ])))
}
```

**Step 2: Test**
- Create a blocked Kanban card (`kanban_block` with reason)
- Create a failed cron job
- Navigate to Approvals tab
- Verify both appear with correct details
- Click "Approve" on Kanban → card completes
- Click "Retry" on cron → job re-runs

**Commit:**
```bash
git add desktop/plugin.js
git commit -m "feat: approvals tab with unified needs-you queue"
```

---

### Task 8: Implement Kanban Tab (Embedded Board + Assign Drawer)

**Objective:** Read-only Kanban board with columns = statuses, cards show assignee avatar, title, parent links. Click card → drawer with full context + "Assign to..." dropdown (roster agents).

**Files:**
- Modify: `desktop/plugin.js` — add `KanbanTab` component

**Step 1: Build `KanbanTab` Component**
```javascript
function KanbanTab({ ctx, roster }) {
  const [board, setBoard] = useState(null)
  const [selectedCard, setSelectedCard] = useState(null)

  useEffect(() => {
    ctx.rest('/kanban/board').then(r => setBoard(r))
  }, [ctx])

  const handleAssign = async (cardId, assigneeId) => {
    await host.request('kanban/block', { task_id: cardId, reason: `Reassigned to ${assigneeId}` })
    // Note: actual reassignment would need kanban API support; for now block + create new
    await host.request('kanban/create', { title: card.title, body: card.body, assignee: assigneeId, parents: card.parent_ids })
    setSelectedCard(null)
    // Refresh board
    ctx.rest('/kanban/board').then(setBoard)
  }

  if (!board) return jsx('div', { className: 'tm-loading' }, 'Loading board...')

  return jsx('div', { className: 'tm-kanban' }, [
    jsx('div', { className: 'tm-kanban-board' }, board.columns.map(col => jsx('div', { key: col.id, className: 'tm-column' }, [
      jsx('h3', {}, col.label),
      col.cards.map(card => jsx('div', { key: card.id, className: 'tm-card', onClick: () => setSelectedCard(card) }, [
        jsx(Avatar, { src: card.assignee_avatar, fallback: card.assignee }),
        jsx('strong', {}, card.title),
        card.parent_ids?.length && jsx('span', { className: 'tm-parents' }, `← ${card.parent_ids.length} parent(s)`)
      ]))
    ]))),
    selectedCard && jsx(KanbanDrawer, { card: selectedCard, roster, onClose: () => setSelectedCard(null), onAssign: handleAssign })
  ])
}
```

**Step 2: `KanbanDrawer` Component**
```javascript
function KanbanDrawer({ card, roster, onClose, onAssign }) {
  return jsx('div', { className: 'tm-drawer' }, [
    jsx('div', { className: 'tm-drawer-header' }, [
      jsx('h2', {}, card.title),
      jsx('button', { onClick: onClose }, jsx(Codicon, { name: 'close' }))
    ]),
    jsx('div', { className: 'tm-drawer-body' }, [
      jsx('p', {}, card.body || card.summary || 'No description'),
      jsx('div', { className: 'tm-meta' }, [
        jsx('span', {}, `Status: ${card.status}`),
        jsx('span', {}, `Assignee: ${card.assignee}`),
        card.parent_ids?.length && jsx('span', {}, `Parents: ${card.parent_ids.join(', ')}`),
      ]),
      jsx('hr'),
      jsx('label', {}, 'Reassign to:'),
      jsx(Select, {
        options: roster.map(a => ({ value: a.id, label: a.name })),
        onChange: v => onAssign(card.id, v)
      })
    ])
  ])
}
```

**Step 3: Test**
- Navigate to Kanban tab
- Verify board loads with columns (Triage, Todo, Ready, Running, Review, Blocked, Done)
- Click a card → drawer opens with details
- Select different assignee from dropdown → "Assign" → new card created for that agent
- Verify board refreshes

**Commit:**
```bash
git add desktop/plugin.js
git commit -m "feat: kanban tab with embedded board and assign drawer"
```

---

### Task 9: Implement Metrics Tab (Per-Agent Performance)

**Objective:** Display metrics from backend: success rate, avg turn time, tool error rate, token cost (7d/30d), tasks completed. Window selector (7d/30d).

**Files:**
- Modify: `desktop/plugin.js` — add `MetricsTab` component

**Step 1: Build `MetricsTab` Component**
```javascript
function MetricsTab({ ctx }) {
  const [window, setWindow] = useState('7d')
  const [metrics, setMetrics] = useState([])
  const [loading, setLoading] = useState(true)

  const fetch = useCallback(async () => {
    const r = await ctx.rest(`/metrics?window=${window}`)
    setMetrics(r.agents)
    setLoading(false)
  }, [ctx, window])

  useEffect(() => { fetch() }, [fetch])

  if (loading) return jsx('div', { className: 'tm-loading' }, 'Loading metrics...')

  return jsx('div', { className: 'tm-metrics' }, [
    jsx('div', { className: 'tm-window-selector' }, [
      jsx('label', {}, 'Window:'),
      jsx(SegmentedControl, { value: window, onChange: setWindow, options: [
        { value: '7d', label: '7 days' },
        { value: '30d', label: '30 days' }
      ]})
    ]),
    jsx('table', { className: 'tm-metrics-table' }, [
      jsx('thead', {}, jsx('tr', {}, [
        'Agent', 'Success Rate', 'Avg Turn', 'Tool Error %', 'Tokens In', 'Tokens Out', 'Est. Cost', 'Tasks Done'
      ].map(h => jsx('th', { key: h }, h)))),
      jsx('tbody', {}, metrics.map(m => jsx('tr', { key: m.id }, [
        jsx('td', {}, jsx(Avatar, { fallback: m.id })),
        jsx('td', { className: cx('tm-metric', m.success_rate >= 0.8 ? 'ok' : m.success_rate >= 0.5 ? 'warn' : 'err') }, `${(m.success_rate * 100).toFixed(1)}%`),
        jsx('td', {}, `${(m.avg_turn_ms / 1000).toFixed(1)}s`),
        jsx('td', { className: cx('tm-metric', m.tool_error_rate <= 0.1 ? 'ok' : m.tool_error_rate <= 0.3 ? 'warn' : 'err') }, `${(m.tool_error_rate * 100).toFixed(1)}%`),
        jsx('td', {}, compact(m.tokens_in)),
        jsx('td', {}, compact(m.tokens_out)),
        jsx('td', {}, `$${m.est_cost_usd.toFixed(4)}`),
        jsx('td', {}, m.tasks_completed),
      ])))
    ])
  ])
}
```

**Step 2: Test**
- Run several agent profiles with activity over past 7 days
- Navigate to Metrics tab
- Verify table shows all agents with computed metrics
- Switch to 30d window → verify data updates
- Color coding works (green/amber/red)

**Commit:**
```bash
git add desktop/plugin.js
git commit -m "feat: metrics tab with 7d/30d window selector"
```

---

### Task 10: Polish UI, Add Theme Support, Write README

**Objective:** Ensure plugin follows Hermes theme variables, works in light/dark, add proper loading/error states, write comprehensive README.

**Files:**
- Modify: `desktop/plugin.js` — add CSS using theme vars (`var(--ui-text-secondary)`, `var(--ui-stroke-secondary)`, `var(--ui-accent)`, `var(--card)`)
- Create: `README.md` — installation, features, development

**Step 1: Add Scoped CSS**
```javascript
// In plugin.js, inject styles once
const STYLE_ID = 'team-management-style'
if (!document.getElementById(STYLE_ID)) {
  const style = document.createElement('style')
  style.id = STYLE_ID
  style.textContent = `
    .tm-root { padding: 16px; background: var(--card); color: var(--ui-text-primary); }
    .tm-tabs { display: flex; gap: 8px; border-bottom: 1px solid var(--ui-stroke-secondary); margin-bottom: 16px; }
    .tm-tab { display: flex; align-items: center; gap: 6px; padding: 8px 12px; border: none; background: transparent; color: var(--ui-text-secondary); cursor: pointer; border-radius: 6px; }
    .tm-tab.active { background: var(--ui-accent); color: var(--ui-accent-foreground); }
    .tm-table { width: 100%; border-collapse: collapse; font-size: 13px; }
    .tm-table th, .tm-table td { padding: 8px 12px; text-align: left; border-bottom: 1px solid var(--ui-stroke-secondary); }
    .tm-metric.ok { color: var(--ui-success); }
    .tm-metric.warn { color: var(--ui-warning); }
    .tm-metric.err { color: var(--ui-error); }
    .tm-card { padding: 12px; margin: 8px 0; background: var(--card); border: 1px solid var(--ui-stroke-secondary); border-radius: 8px; cursor: pointer; }
    .tm-card:hover { border-color: var(--ui-accent); }
    .tm-drawer { position: fixed; right: 0; top: 0; bottom: 0; width: 400px; background: var(--card); border-left: 1px solid var(--ui-stroke-secondary); padding: 16px; z-index: 100; }
    .tm-status-chip { padding: 4px 10px; background: var(--ui-accent); color: var(--ui-accent-foreground); border-radius: 999px; font-size: 12px; }
  `
  document.head.appendChild(style)
}
```

**Step 2: Write README.md**
```markdown
# Hermes Team Management Plugin

A desktop plugin for managing AI agent teams in Hermes Agent. Provides a unified view at `/team-management` with five tabs:

- **Roster** — CRUD for team agents (name, role, profile, skills, reporting line)
- **Live Status** — Real-time grid: current task, active tool, goal, heartbeat
- **Approvals** — Unified "needs-you" queue: blocked Kanban cards, permission requests, cron failures
- **Kanban** — Embedded board with assign/reassign drawer
- **Metrics** — Per-agent performance: success rate, turn time, tool errors, token cost

## Install

```bash
hermes plugins install <your-fork-url> --enable
```

Then in Hermes Desktop: **Settings → Plugins → Team Management** → enable Desktop toggle.

## Development

```bash
# Backend changes: restart gateway
hermes gateway restart

# Desktop changes: Cmd+K → "Reload desktop plugins"
```

## Architecture

- Fork of `agents-hub` (MIT licensed)
- Backend: FastAPI at `/api/plugins/team-management`
- Desktop: Plain ESM plugin.js using `@hermes/plugin-sdk`
- Data: Reuses agents-hub's `TEAM.md` + `team.json`
```

**Step 3: Test Full Flow**
- Install fresh on another machine/profile
- Verify all 5 tabs work
- Verify light/dark theme switching
- Verify status bar, sidebar, palette all present

**Commit:**
```bash
git add desktop/plugin.js README.md
git commit -m "chore: polish UI, add theme support, write README"
```

---

### Task 11: Run Full Test Suite & Verify No Regressions

**Objective:** Run all backend tests, verify desktop plugin loads without errors, test with 10+ profiles.

**Commands:**
```bash
# Backend tests
cd ~/.hermes/plugins/hermes-team-management
python -m pytest tests/ -v
# Expected: all tests pass (including new test_metrics.py)

# Desktop: open Hermes Desktop, check console for errors
# Should load without "Plugin team-management failed to load" toast

# Integration: start 5 profiles with activity, verify all tabs show data
```

**Commit:**
```bash
git add -A
git commit -m "test: full suite passes, verified with 10 profiles"
```

---

## Execution Handoff

**Plan complete and saved.** Two execution options:

### 1. Subagent-Driven (Recommended) — Use `subagent-driven-development` skill
- Fresh `delegate_task` per task with full context bundle
- Two-stage review after each task: **spec compliance first**, then **code quality**
- Model assignments per header table
- Controller stays in-session, orchestrates all subagents

### 2. Inline Execution — Use `executing-plans` skill
- Batch execution with checkpoints for review
- Same session, no subagent isolation

**If Subagent-Driven chosen:**
1. Read plan file once: `docs/plans/2026-11-27-team-management-plugin.md`
2. Extract all tasks with full text, note context bundle
3. Create TodoWrite with all tasks
4. For each task:
   a. Dispatch **implementer subagent** with full task text + context bundle
   b. Handle implementer questions before work begins
   c. After `DONE`: dispatch **spec compliance reviewer** subagent
   d. If issues: implementer fixes → re-review until ✅
   e. After spec ✅: dispatch **code quality reviewer** subagent
   f. If issues: implementer fixes → re-review until ✅
   g. Mark task complete
5. After all tasks: dispatch **final code reviewer** for entire implementation
6. Use `finishing-a-development-branch` skill

**Required skills loaded for execution:**
- `subagent-driven-development` (this workflow)
- `test-driven-development` (subagents follow TDD)
- `finishing-a-development-branch` (finalize branch)
- `requesting-code-review` (reviewer templates)

**Prompt templates:** `~/.hermes/skills/software-development/subagent-driven-development/`
- `implementer-prompt.md`
- `spec-reviewer-prompt.md`
- `code-quality-reviewer-prompt.md`