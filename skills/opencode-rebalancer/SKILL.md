---
name: opencode-rebalancer
description: Analyzes actual OpenCode usage data from SQLite and redistributes model routing across providers to optimize cost and rate limit distribution. Use when the user asks to "rebalance models", "optimize model routing", "redistribute providers", "check model usage", or wants to adjust which models handle which agents based on real usage patterns.
---

# Model Rebalancer

Analyzes real usage data from the OpenCode SQLite database and proposes optimized model routing configuration across available providers (GPT, GLM, Kimi, Qwen, etc.).

**Requires**: [oh-my-openagent](https://github.com/code-yeongyu/oh-my-opencode) plugin with `no-sisyphus-gpt` hook enabled.

## When to Use

- User asks to rebalance/redistribute model routing
- User wants to check current model usage distribution
- User wants to optimize costs across multiple provider plans
- User notices rate limiting on a specific provider
- User wants to add a new provider/model to the rotation

## Prerequisites Check

Before proceeding, verify:

**Hard prerequisites (STOP if missing)**:
1. `sqlite3` CLI is available
2. `python3` is available
3. OpenCode SQLite database exists (default: `~/.local/share/opencode/opencode.db`, respects `XDG_DATA_HOME`)

**Soft prerequisites (warn but continue)**:
4. `opencode models` — if unavailable, skip model ID validation and warn user

## File Locations

| File | Path | Role |
|------|------|------|
| **Config** | `~/.config/opencode/oh-my-openagent.json` | Current agent/category model routing |
| **Plan Info** | `~/.config/opencode/rebalancer/plans.json` | User's provider plans and limits |
| **Change Archive** | `~/.config/opencode/rebalancer/archive/` | Timestamped config snapshots |
| **Changelog** | `~/.config/opencode/rebalancer/changelog.md` | Human-readable change history |
| **Usage DB** | `$XDG_DATA_HOME/.../opencode.db` (default `~/.local/share/opencode/opencode.db`) | SQLite with all message history |
| **Scripts** | (this package) `scripts/` | Executable helpers |
| **Lib** | (this package) `lib/` | Shared config and date helpers |

> All paths under `~/.config/` respect `XDG_CONFIG_HOME`; the DB path respects `XDG_DATA_HOME`. Scripts and lib use the same XDG-aware resolution.

## Script Resolution

This skill ships executable helpers in `scripts/` with shared config in `lib/`. When installed via npm, the postinstall script copies the skill to `~/.agents/skills/opencode-rebalancer/`. Scripts are self-locating via `SCRIPT_DIR`:

```bash
# All scripts resolve their own location and source lib/ automatically.
# Just invoke them directly:
bash ~/.agents/skills/opencode-rebalancer/scripts/collect-usage.sh
```

Scripts auto-resolve all paths (XDG-aware) via `lib/config.sh`. No manual path setup needed.

## Step 0: Load Persistent Context

### 0a. Read plan info

```bash
REBALANCER_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/rebalancer"
cat "$REBALANCER_CONFIG/plans.json"
```

If the file exists and `needs_update` is `false`, use it directly — **DO NOT ask the user for plan info again**.

If the file does NOT exist or `needs_update: true`, ask the user:

```
💰 Provider Plan info is needed to make good recommendations:
1. Your plan name and cost for each provider (e.g. ZAI Starter $9/mo, OpenCode Go $10/mo)
2. Usage limits (per 5h / weekly / monthly)
3. Any agent-specific preferences or constraints
```

After collecting, save to `$REBALANCER_CONFIG/plans.json` (see [Plan Info Schema](#plan-info-schema)).

### 0b. Read current config

```bash
cat "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/oh-my-openagent.json"
```

## Step 1: Collect Usage Data

Run the collection script:

```bash
bash ~/.agents/skills/opencode-rebalancer/scripts/collect-usage.sh
```

This outputs:
- Provider distribution (30d & 7d)
- Per-agent per-provider matrix (30d)
- Agent usage ratio (30d)
- Available models (via `opencode models`)

## Step 2: Analyze Current Distribution

Cross-reference usage data with plan limits from `plans.json`.

**NOTE**: "Plan utilization" is a **call-share proxy**, not exact spend. Always present utilization as an estimate.

For each provider:
- **Call share** (from SQLite) vs **plan limit** = estimated utilization %
- **Risk level**: Low (<50%), Medium (50-80%), High (>80%), Critical (>95%)

For each agent:
- **Current primary model** and its call count
- **Whether the model tier matches task complexity**
- **Rate limit risk** based on call frequency

## Step 3: Apply Routing Rules

### HARD CONSTRAINT: no-sisyphus-gpt Hook

oh-my-opencode has a built-in `no-sisyphus-gpt` hook that:

1. **Detects** when Sisyphus uses a GPT model (via `model.includes("gpt")`)
2. **For GPT-5.4+** (`gpt-5.4`, `gpt-5.5`, `gpt-5.6`, etc.): Sets a specialized variant instead of blocking — these have native Sisyphus support
3. **For all other GPT models**: Shows error toast "NEVER Use Sisyphus with GPT" and force-redirects Sisyphus → Hephaestus

**Rule**: Sisyphus MUST use non-GPT models (GLM, Kimi, Qwen). GPT-5.4+ are technically exempt but should be avoided due to cost.

### Agent Classification

**ORCHESTRATOR (GLM/Kimi only — GPT blocked by runtime hook)**:
- `sisyphus` → `zai-coding-plan/glm-5.1` (primary)
  - Fallback: `opencode-go/kimi-k2.6` → `kimi-for-coding/k2p6`

**REASONING (GPT-5.5, low frequency, high quality)**:
- `oracle`, `prometheus`, `metis`, `momus` → `openai/gpt-5.5` (high variant)
- `plan` → `openai/gpt-5.5` (high variant)

**CODING (GPT codex, moderate frequency)**:
- `hephaestus` → `openai/gpt-5.3-codex`
- `sisyphus-junior` → `openai/gpt-5.2-codex` (slightly lower for rate limit headroom)
- `build` → `openai/gpt-5.2-codex`

**LIGHTWEIGHT (OpenCode Go or equivalent — cheapest, generous limits)**:
- `explore`, `librarian`, `atlas` → cheapest available lightweight model
- `OpenCode-Builder` → cheapest available lightweight model

**SPECIAL CASES**:
- `multimodal-looker` → Must use vision-capable model

### Category Classification

| Category | Typical Tier | Rationale |
|----------|-------------|-----------|
| `ultrabrain` | Highest | Hardest tasks, needs top reasoning |
| `deep` | High | Deep autonomous work |
| `visual-engineering` | Medium-High | UI/UX needs capable model |
| `artistry` | Medium | Creative problem solving |
| `unspecified-high` | Medium | General high-effort tasks |
| `quick` | Low | Trivial tasks, save expensive model quota |
| `unspecified-low` | Low | Low effort tasks |
| `writing` | Low | Documentation |

### Full Agent List (14 agents in oh-my-openagent schema)

```
sisyphus, sisyphus-junior, hephaestus, oracle, prometheus,
metis, momus, explore, librarian, atlas, multimodal-looker,
build, plan, OpenCode-Builder
```

### Redistribution Principles

1. **no-sisyphus-gpt**: Sisyphus MUST NOT use GPT. GPT-5.4+ are technically exempt but costly. This is enforced by a runtime hook.
2. **Codex for coding**: hephaestus, sisyphus-junior, build → GPT codex variants
3. **Conserve expensive model rate limits**: Use top-tier models only for reasoning and coding agents.
4. **Reserve primary cheap provider for orchestrator**: If the user has a provider with no weekly cap (e.g. ZAI Starter), use it primarily for Sisyphus.
5. **Use secondary cheap provider for lightweight**: explore, librarian, atlas, writing → cheapest available.
6. **Fallback chains**: Always specify 2-3 fallbacks with different providers.
7. **Manual override**: Note that OpenCode Go includes kimi-k2.5, kimi-k2.6, glm-5.1 — user can manually switch Sisyphus to Go models when primary limits are hit.

## Step 4: Generate Configuration

Read the current config:
```bash
cat "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/oh-my-openagent.json"
```

Generate the updated config. **Before applying, confirm with user**:

```
🎯 How would you like to proceed?
1. **Full refresh**: Update all agents/categories at once
2. **Partial update**: Only change specific agents (e.g. just sisyphus)
3. **Accept recommendation**: Apply data-driven optimization as-is
```

Present changes as a diff.

## Step 5: Apply, Archive, and Report

### 5a. Archive current config

```bash
bash ~/.agents/skills/opencode-rebalancer/scripts/archive.sh
```

### 5b. Apply changes (SAFE WRITE)

**NEVER write directly to `oh-my-openagent.json`.** Use the apply script:

```bash
bash ~/.agents/skills/opencode-rebalancer/scripts/apply.sh /path/to/new-config.json
```

The script validates JSON before replacing the original. If validation fails, the original is preserved untouched.

### 5c. Create changelog entry

```bash
echo "### Changes
- agent: model_before → model_after (reason)

### Provider Distribution
- provider-a: X% (Y calls/7d)

### Plan Utilization
- Plan A: Z% utilization" | bash ~/.agents/skills/opencode-rebalancer/scripts/changelog.sh
```

### 5d. Report to user

1. **Before/After table** showing each agent's model change
2. **Provider distribution projection** (estimated new call distribution)
3. **Plan utilization** (each plan's usage vs limit)
4. **Risk notes** (any agents where the model was changed)

## Plan Info Schema

`$XDG_CONFIG_HOME/opencode/rebalancer/plans.json` (default: `~/.config/opencode/rebalancer/plans.json`):

```json
{
  "last_updated": "YYYY-MM-DD",
  "needs_update": false,
  "providers": {
    "provider-id": {
      "plan_name": "Plan Name",
      "monthly_cost": 0,
      "currency": "USD",
      "limits": {
        "5h": "description",
        "weekly": "description",
        "monthly": "description"
      },
      "notes": "Any provider-specific quirks",
      "models": ["model-a", "model-b"]
    }
  },
  "strategy": {
    "summary": "One-line summary of the routing strategy",
    "rules": [
      "Rule 1",
      "Rule 2"
    ]
  }
}
```

## Config Schema Reference

The `oh-my-openagent.json` file structure:

```json
{
  "$schema": "https://raw.githubusercontent.com/code-yeongyu/oh-my-opencode/master/assets/oh-my-opencode.schema.json",
  "agents": {
    "<agent-name>": {
      "model": "provider/model-id",
      "variant": "high|medium|low|xhigh",
      "fallback_models": ["provider/model-2", "provider/model-3"]
    }
  },
  "categories": {
    "<category-name>": {
      "model": "provider/model-id",
      "variant": "high|medium|low|xhigh",
      "fallback_models": ["provider/model-2", "provider/model-3"]
    }
  },
  "_migrations": ["..."]
}
```

## Important Constraints

- **NEVER** set `sisyphus` to any GPT model (the hook redirects to Hephaestus; GPT-5.4+ are technically exempt but costly)
- **NEVER** set `multimodal-looker` to a model without verified vision support
- **NEVER** use model IDs that don't exist in `opencode models` output
- **ALWAYS** validate fallback model IDs exist
- **ALWAYS** preserve the `$schema` field in config
- **ALWAYS** show changes as diff before applying
- **NEVER** remove existing agent entries (only update/add)
- **ALWAYS** archive current config before applying changes
- **ALWAYS** read `plans.json` first — don't re-ask user for plan info
- **ALWAYS** update `changelog.md` after applying changes
- **ALWAYS** use `python3` for date math (cross-platform, not `date -v` or `date -d`)
