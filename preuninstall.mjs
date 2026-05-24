import { rmSync, lstatSync, existsSync } from 'node:fs';
import { join, isAbsolute } from 'node:path';
import { homedir } from 'node:os';

const xdgRaw = process.env.XDG_CONFIG_HOME;
const XDG = (xdgRaw && isAbsolute(xdgRaw)) ? xdgRaw : join(homedir(), '.config');

const SKILL_NAME = 'opencode-rebalancer';
const AGENTS_SKILLS_DIR = join(homedir(), '.agents', 'skills');
const CLAUDE_SKILLS_DIR = join(homedir(), '.claude', 'skills');
const SKILL_DEST = join(AGENTS_SKILLS_DIR, SKILL_NAME);
const CLAUDE_LINK = join(CLAUDE_SKILLS_DIR, SKILL_NAME);
const REBALANCER_DIR = join(XDG, 'opencode', 'rebalancer');

try {
  if (existsSync(SKILL_DEST)) {
    rmSync(SKILL_DEST, { recursive: true, force: true });
    console.log(`opencode-rebalancer: removed skill from ${SKILL_DEST}`);
  }
  try {
    const s = lstatSync(CLAUDE_LINK);
    if (s.isSymbolicLink() || s.isDirectory()) {
      rmSync(CLAUDE_LINK, { recursive: true, force: true });
      console.log(`opencode-rebalancer: removed from ${CLAUDE_LINK}`);
    }
  } catch { /* doesn't exist */ }
  if (existsSync(REBALANCER_DIR)) {
    rmSync(REBALANCER_DIR, { recursive: true, force: true });
    console.log(`opencode-rebalancer: removed config at ${REBALANCER_DIR}`);
  }
  console.log('opencode-rebalancer: uninstalled. Your oh-my-openagent.json was not modified.');
} catch (err) {
  console.warn('opencode-rebalancer: cleanup incomplete — ' + err.message);
}
