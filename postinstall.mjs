import { mkdirSync, cpSync, rmSync, symlinkSync, lstatSync, statSync, existsSync, writeFileSync } from 'node:fs';
import { join, isAbsolute } from 'node:path';
import { homedir } from 'node:os';
import { fileURLToPath } from 'node:url';

const __dirname = fileURLToPath(new URL('.', import.meta.url));

const xdgRaw = process.env.XDG_CONFIG_HOME;
const XDG = (xdgRaw && isAbsolute(xdgRaw)) ? xdgRaw : join(homedir(), '.config');

const SKILL_NAME = 'opencode-rebalancer';
const SKILL_SRC = join(__dirname, 'skills', SKILL_NAME);
const AGENTS_SKILLS_DIR = join(homedir(), '.agents', 'skills');
const CLAUDE_SKILLS_DIR = join(homedir(), '.claude', 'skills');
const SKILL_DEST = join(AGENTS_SKILLS_DIR, SKILL_NAME);
const CLAUDE_LINK = join(CLAUDE_SKILLS_DIR, SKILL_NAME);

const REBALANCER_DIR = join(XDG, 'opencode', 'rebalancer');
const ARCHIVE_DIR = join(REBALANCER_DIR, 'archive');
const PLANS_FILE = join(REBALANCER_DIR, 'plans.json');
const CHANGELOG_FILE = join(REBALANCER_DIR, 'changelog.md');
const TEMPLATE = join(__dirname, 'templates', 'plans.json');

const OLD_SKILL_NAME = 'model-rebalancer';
const OLD_SKILL_DEST = join(AGENTS_SKILLS_DIR, OLD_SKILL_NAME);
const OLD_CLAUDE_LINK = join(CLAUDE_SKILLS_DIR, OLD_SKILL_NAME);

const MINIMAL_PLANS = JSON.stringify(
  { last_updated: null, needs_update: true, providers: {}, strategy: { summary: '', rules: [] } },
  null,
  2
) + '\n';

function isSymlink(p) {
  try { return lstatSync(p).isSymbolicLink(); } catch { return false; }
}

try {
  // ── 1. Remove old skill (model-rebalancer → opencode-rebalancer rename) ──
  if (existsSync(OLD_SKILL_DEST)) {
    rmSync(OLD_SKILL_DEST, { recursive: true, force: true });
    console.log(`opencode-rebalancer: removed old skill '${OLD_SKILL_NAME}' from ${AGENTS_SKILLS_DIR}`);
  }
  if (isSymlink(OLD_CLAUDE_LINK) || existsSync(OLD_CLAUDE_LINK)) {
    rmSync(OLD_CLAUDE_LINK, { force: true });
    console.log(`opencode-rebalancer: removed old symlink '${OLD_SKILL_NAME}' from ${CLAUDE_SKILLS_DIR}`);
  }

  // ── 2. Install skill to ~/.agents/skills/ ──
  if (existsSync(SKILL_SRC)) {
    mkdirSync(AGENTS_SKILLS_DIR, { recursive: true });
    if (existsSync(SKILL_DEST)) rmSync(SKILL_DEST, { recursive: true, force: true });
    cpSync(SKILL_SRC, SKILL_DEST, { recursive: true });
    console.log(`opencode-rebalancer: skill installed to ${SKILL_DEST}`);
  }

  // ── 3. Symlink into ~/.claude/skills/ ──
  if (existsSync(SKILL_DEST)) {
    mkdirSync(CLAUDE_SKILLS_DIR, { recursive: true });
    if (isSymlink(CLAUDE_LINK) || existsSync(CLAUDE_LINK)) rmSync(CLAUDE_LINK, { recursive: true, force: true });
    symlinkSync(SKILL_DEST, CLAUDE_LINK);
    console.log(`opencode-rebalancer: symlinked to ${CLAUDE_LINK}`);
  }

  // ── 4. Create config directories ──
  mkdirSync(ARCHIVE_DIR, { recursive: true });

  // ── 5. Initialize plans.json if missing ──
  if (!isSymlink(PLANS_FILE) && !statSync(PLANS_FILE, { throwIfNoEntry: false })) {
    if (existsSync(TEMPLATE) && !isSymlink(TEMPLATE)) {
      cpSync(TEMPLATE, PLANS_FILE);
    } else {
      writeFileSync(PLANS_FILE, MINIMAL_PLANS, { mode: 0o600 });
    }
  }

  // ── 6. Initialize changelog.md if missing ──
  if (!isSymlink(CHANGELOG_FILE) && !statSync(CHANGELOG_FILE, { throwIfNoEntry: false })) {
    writeFileSync(CHANGELOG_FILE, '# Model Rebalancer Changelog\n', { mode: 0o600 });
  }

  console.log('opencode-rebalancer: initialized');
} catch (err) {
  console.warn('opencode-rebalancer: setup incomplete — ' + err.message);
  console.warn('  Run manually: node ' + join(__dirname, 'postinstall.mjs'));
}
