# opencode-rebalancer

Model routing rebalancer skill for [OpenCode](https://opencode.ai) with [oh-my-opencode](https://github.com/code-yeongyu/oh-my-opencode). Analyzes actual usage data from the OpenCode SQLite database and proposes optimized model routing across your providers (GPT, GLM, Kimi, Qwen, etc.).

> **Note**: This skill edits `oh-my-openagent.json` and requires the [oh-my-opencode](https://github.com/code-yeongyu/oh-my-opencode) plugin. It also respects the `no-sisyphus-gpt` hook that prevents the Sisyphus orchestrator from using GPT models (GPT-5.4+ are exempt with specialized variant support).

## What It Does

- **Usage analysis**: Queries the OpenCode SQLite DB to show per-provider and per-agent call distribution over 7d/30d windows
- **Plan-aware recommendations**: Stores your provider plan info persistently so you don't have to repeat it every session
- **Config change tracking**: Archives previous configs and maintains a changelog so you can track what changed and when
- **Smart routing rules**: Built-in knowledge of the `no-sisyphus-gpt` hook, agent classifications, and rate limit constraints

## Prerequisites

- [OpenCode](https://opencode.ai) CLI
- [oh-my-opencode](https://github.com/code-yeongyu/oh-my-opencode) plugin (provides `oh-my-openagent.json` config and agent schema)
- `sqlite3` — for querying usage data
- `python3` — for cross-platform date math in SQL queries
- macOS or Linux

## Files Managed

| File | Path | Action |
|------|------|--------|
| Skill (installed) | `~/.agents/skills/opencode-rebalancer/` | **Created** by postinstall |
| Skill (symlink) | `~/.claude/skills/opencode-rebalancer` | **Symlinked** by postinstall |
| Agent config | `~/.config/opencode/oh-my-openagent.json` | **Modified** — model routing |
| Plan info | `~/.config/opencode/rebalancer/plans.json` | **Created** — your provider plans |
| Changelog | `~/.config/opencode/rebalancer/changelog.md` | **Created** — change history |
| Config backups | `~/.config/opencode/rebalancer/archive/*.json` | **Created** — timestamped snapshots |
| Usage DB | `~/.local/share/opencode/opencode.db` | **Read-only** — SQLite usage data (respects `XDG_DATA_HOME`) |

## Installation

### From npm

```bash
npm install opencode-rebalancer
```

The `postinstall` script automatically:
1. Copies the skill to `~/.agents/skills/opencode-rebalancer/`
2. Symlinks it into `~/.claude/skills/` for broad agent compatibility
3. Removes any old `model-rebalancer` skill (if upgrading from a previous name)
4. Initializes `~/.config/opencode/rebalancer/` with `plans.json` and `changelog.md`

### From source

```bash
git clone https://github.com/s-w-choi/opencode-rebalancer.git
cd opencode-rebalancer
node postinstall.mjs
```

### First-time setup

On first run, the skill will ask for your provider plan info:

```
💰 Provider Plan info is needed:
1. Your plan name and cost for each provider
2. Usage limits (per 5h / weekly / monthly)
3. Any agent-specific preferences
```

This is saved to `plans.json` and never asked again (unless you set `needs_update: true`).

## Usage

Just ask your agent:

- "rebalance models"
- "check current model usage"
- "optimize provider distribution"
- "I'm hitting rate limits on [provider]"

The skill automatically:

1. Reads your plan info from `plans.json`
2. Queries the SQLite DB for 7d/30d usage data
3. Cross-references usage against plan limits
4. Proposes changes as a diff
5. On approval: archives current config, applies changes, updates changelog

## Routing Strategy

The default strategy follows these principles:

1. **Sisyphus = non-GPT** — The `no-sisyphus-gpt` hook from oh-my-opencode blocks GPT for the orchestrator. GPT-5.4+ are exempt (they have specialized variant support). Use GLM/Kimi for Sisyphus.
2. **Reasoning agents = top-tier** — oracle, prometheus, metis, momus use the best available model (low frequency justifies cost).
3. **Coding agents = codex** — hephaestus, sisyphus-junior, build use codex variants.
4. **Lightweight = cheapest** — explore, librarian, atlas, quick, writing use the cheapest available model.
5. **Conserve rate limits** — High-frequency agents (junior) use slightly lower model tiers to stay within message limits.

### The `no-sisyphus-gpt` Hook

oh-my-opencode ships a built-in hook that:

1. Detects when Sisyphus uses a GPT model
2. For GPT-5.4+: Sets a specialized variant instead of blocking (these have native Sisyphus support)
3. For all other GPT models: Shows error toast and force-redirects to Hephaestus

This rebalancer respects that constraint.

## Example Configuration

A best-practice setup using multiple providers (adjust model IDs to what `opencode models` lists for you):

### Agent Routing

| Role | Agent | Primary | Variant | Fallback 1 | Fallback 2 |
|------|-------|---------|---------|-------------|-------------|
| Orchestrator | `sisyphus` | `zai-coding-plan/glm-5.1` | — | `opencode-go/kimi-k2.6` | `opencode-go/kimi-k2.5` |
| Reasoning | `oracle` | `openai/gpt-5.5` | `high` | `openai/gpt-5.4` | `opencode-go/glm-5.1` |
| Reasoning | `prometheus` | `openai/gpt-5.5` | `high` | `openai/gpt-5.4` | `opencode-go/glm-5.1` |
| Reasoning | `metis` | `openai/gpt-5.5` | `high` | `openai/gpt-5.4` | `opencode-go/glm-5.1` |
| Reasoning | `momus` | `openai/gpt-5.5` | `high` | `openai/gpt-5.4` | `opencode-go/glm-5.1` |
| Reasoning | `plan` | `openai/gpt-5.5` | `high` | `openai/gpt-5.4` | `opencode-go/glm-5.1` |
| Coding | `hephaestus` | `openai/gpt-5.3-codex` | — | `openai/gpt-5.2-codex` | `openai/gpt-5.1-codex-max` |
| Coding | `sisyphus-junior` | `openai/gpt-5.2-codex` | — | `openai/gpt-5.3-codex` | `openai/gpt-5.1-codex-max` |
| Coding | `build` | `openai/gpt-5.2-codex` | — | `openai/gpt-5.3-codex` | `openai/gpt-5.1-codex-max` |
| Lightweight | `explore` | `opencode-go/qwen3.6-plus` | — | `opencode-go/qwen3.5-plus` | `opencode-go/minimax-m2.7` |
| Lightweight | `librarian` | `opencode-go/qwen3.6-plus` | — | `opencode-go/qwen3.5-plus` | `opencode-go/minimax-m2.7` |
| Lightweight | `atlas` | `opencode-go/qwen3.6-plus` | — | `opencode-go/qwen3.5-plus` | `opencode-go/minimax-m2.7` |
| Lightweight | `OpenCode-Builder` | `opencode-go/qwen3.6-plus` | — | `opencode-go/qwen3.5-plus` | `opencode-go/minimax-m2.7` |
| Vision | `multimodal-looker` | `openai/gpt-5.2` | — | `openai/gpt-5.4` | `opencode/gpt-5-nano` |

### Category Routing

| Category | Primary | Variant | Fallback 1 | Fallback 2 |
|----------|---------|---------|-------------|-------------|
| `ultrabrain` | `openai/gpt-5.5` | `xhigh` | `openai/gpt-5.4` | `opencode-go/glm-5.1` |
| `deep` | `openai/gpt-5.5` | `medium` | `openai/gpt-5.4` | `opencode-go/glm-5.1` |
| `visual-engineering` | `openai/gpt-5.2` | — | `opencode-go/minimax-m2.7` | `openai/gpt-5.4` |
| `artistry` | `openai/gpt-5.2` | — | `opencode-go/minimax-m2.7` | `openai/gpt-5.4` |
| `unspecified-high` | `openai/gpt-5.2` | — | `opencode-go/minimax-m2.7` | `openai/gpt-5.4` |
| `quick` | `opencode-go/qwen3.6-plus` | — | `opencode-go/qwen3.5-plus` | `opencode-go/minimax-m2.7` |
| `unspecified-low` | `opencode-go/qwen3.6-plus` | — | `opencode-go/qwen3.5-plus` | `opencode-go/minimax-m2.7` |
| `writing` | `opencode-go/qwen3.6-plus` | — | `opencode-go/qwen3.5-plus` | `opencode-go/minimax-m2.7` |

### Provider Mix Rationale

| Provider | Models | Best For | Cost |
|----------|--------|----------|------|
| **ZAI** (GLM) | `glm-5.1` | Sisyphus orchestrator — no weekly cap, generous | $9/mo |
| **OpenCode Go** | `qwen3.6-plus`, `minimax-m2.7`, `kimi-k2.6` | Lightweight agents — cheapest per-call | $10/mo |
| **OpenAI** | `gpt-5.5`, `gpt-5.3-codex`, `gpt-5.2-codex` | Reasoning & coding — highest quality | $20/mo (message-limited) |
| **Kimi** | `k2p5`, `k2p6` | Sisyphus fallback — coding-optimized | $19/mo |

Key principle: fallback chains always cross providers so one provider outage doesn't cascade.

## Uninstall

```bash
npm uninstall opencode-rebalancer
```

The `preuninstall` script removes:
- `~/.agents/skills/opencode-rebalancer/` (installed skill)
- `~/.claude/skills/opencode-rebalancer` (symlink)
- `~/.config/opencode/rebalancer/` (plans, changelog, archives)

Your `oh-my-openagent.json` config is **not modified**.

## Cross-Platform

All SQLite queries use `python3` for date math instead of platform-specific `date` flags. Works on macOS and Linux. Respects `XDG_CONFIG_HOME` and `XDG_DATA_HOME` if set.

## License

MIT
