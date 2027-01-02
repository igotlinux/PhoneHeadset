#!/usr/bin/env node
// Generates structured Markdown release notes for a git tag:
//   - "What's Changed" grouped from commits since the previous v* tag
//   - "Contributors" with GitHub @handles (via `gh api` compare) + Co-authored-by trailers
//   - SHA-256 checksums (from build/checksums.txt when present)
//
// Usage:
//   node scripts/generate-release-notes.mjs <tag> [outputPath]

import { execFileSync } from 'node:child_process';
import fs from 'node:fs';

const tag = process.argv[2];
const outPath = process.argv[3] || '';

if (!tag) {
  console.error('Usage: node scripts/generate-release-notes.mjs <tag> [outputPath]');
  process.exit(1);
}

const version = tag.replace(/^v/, '');
const repo = process.env.GITHUB_REPOSITORY || 'igotlinux/PhoneHeadset';

function run(cmd, args, allowFail = false) {
  try {
    return execFileSync(cmd, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  } catch (err) {
    if (allowFail) return '';
    throw err;
  }
}

// Find previous v* tag before `tag`
const allTags = run('git', ['tag', '--sort=-v:refname'], true)
  .split('\n')
  .map((s) => s.trim())
  .filter((s) => /^v\d/.test(s));

const tagIdx = allTags.indexOf(tag);
const prevTag = tagIdx >= 0 ? (allTags[tagIdx + 1] || '') : (allTags[0] || '');
const endRef = tagIdx >= 0 ? tag : 'HEAD';
const range = prevTag ? `${prevTag}..${endRef}` : endRef;
const compareUrl = prevTag
  ? `https://github.com/${repo}/compare/${prevTag}...${tag}`
  : `https://github.com/${repo}/commits/${tag}`;

// Parse non-merge commits in range
const rawCommits = run(
  'git',
  ['log', range, '--no-merges', '--pretty=format:%h%x1f%s%x1f%aN%x1f%b%x1e'],
  true
);

const commits = rawCommits
  .split('\x1e')
  .map((rec) => rec.trim())
  .filter(Boolean)
  .map((rec) => {
    const [hash, subject = '', author = '', body = ''] = rec.split('\x1f');
    return { hash: hash.trim(), subject: subject.trim(), author: author.trim(), body: body.trim() };
  });

// Categorize commits cleanly for readable release notes
const buckets = {
  app: [],
  website: [],
  other: [],
};

for (const c of commits) {
  const s = c.subject;
  if (/^release v\d/i.test(s) && commits.length > 1) continue;
  if (/\b(website|readme|seo|dark mode|comparison|mobile ui|android mobile|bluephoneelite|docs?)\b/i.test(s)) {
    buckets.website.push(c);
  } else if (/\b(fix|keypad|bluetooth|hfp|pbap|siri|audio|mic|call|hud|ui|arm64|build|settings|contacts)\b/i.test(s)) {
    buckets.app.push(c);
  } else {
    buckets.other.push(c);
  }
}

function formatBucket(list) {
  return list.map((c) => `- ${c.subject} (\`${c.hash}\`)`).join('\n');
}

const changeSections = [];
if (buckets.app.length) {
  changeSections.push(`### App Fixes & Improvements\n${formatBucket(buckets.app)}`);
}
if (buckets.website.length) {
  changeSections.push(`### Website & Documentation\n${formatBucket(buckets.website)}`);
}
if (buckets.other.length) {
  changeSections.push(`### Other Changes\n${formatBucket(buckets.other)}`);
}
if (!changeSections.length) {
  changeSections.push('- Maintenance and packaging updates.');
}

// Resolve contributor GitHub handles via `gh api` compare + Co-authored-by trailers
const handleSet = new Set();
const nameSet = new Set();

if (prevTag) {
  const ghOut = run(
    'gh',
    ['api', `repos/${repo}/compare/${prevTag}...${tag}`, '--jq', '[.commits[] | .author.login // empty] | unique | .[]'],
    true
  );
  for (const login of ghOut.split('\n').map((s) => s.trim()).filter(Boolean)) {
    handleSet.add(`@${login}`);
  }
}

// Extract Co-authored-by trailers and issue/proposal @handle credits
for (const c of commits) {
  if (c.author) nameSet.add(c.author);
  const coMatches = c.body.matchAll(/^Co-authored-by:\s*(.+?)\s*<([^>]+)>/gim);
  for (const m of coMatches) {
    const email = m[2] || '';
    const noreply = email.match(/^(?:\d+\+)?([^@]+)@users\.noreply\.github\.com$/i);
    if (noreply) handleSet.add(`@${noreply[1]}`);
    else if (m[1]) nameSet.add(m[1].trim());
  }
  const creditMatches = c.body.matchAll(/\b(?:proposed|reported|suggested)\s+by\s+@([A-Za-z0-9-]+)/gi);
  for (const m of creditMatches) {
    if (m[1]) handleSet.add(`@${m[1]}`);
  }
}

const contributorLines = handleSet.size
  ? Array.from(handleSet).sort().map((h) => `- ${h}`).join('\n')
  : Array.from(nameSet).sort().map((n) => `- ${n}`).join('\n');

const checksums = fs.existsSync('build/checksums.txt')
  ? fs.readFileSync('build/checksums.txt', 'utf8').trim()
  : '';

const checksumBlock = checksums
  ? `\n\`\`\`text\n${checksums}\n\`\`\`\n`
  : '\nVerify the DMG hash against `checksums.txt` attached below.\n';

const md = [
  `## What's Changed in ${tag}`,
  '',
  changeSections.join('\n\n'),
  '',
  '## Contributors',
  'Thanks to everyone who contributed to this release:',
  contributorLines || '- @igotlinux',
  '',
  '---',
  '',
  '### Install (Apple Silicon Macs, macOS 13+)',
  '**Homebrew Cask (Recommended):**',
  '```bash',
  'brew install --cask igotlinux/tap/phoneheadset',
  '```',
  '*(Already installed via Homebrew? Run `brew upgrade --cask igotlinux/tap/phoneheadset`.)*',
  '',
  '**Manual DMG:**',
  `1. Download **PhoneHeadset-${version}-macOS.dmg** below and verify its SHA-256 checksum.`,
  '2. Drag **PhoneHeadset.app** into **Applications** and allow it once in **System Settings → Privacy & Security → Open Anyway** (ad-hoc signed, not Apple-notarized).',
  checksumBlock.trimEnd(),
  '',
  `Optional one-line installer (inspect [\`web/public/install.sh\`](https://github.com/${repo}/blob/main/web/public/install.sh) first):`,
  '```bash',
  'curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash',
  '```',
  '',
  '### Quick Notes',
  '- **Apple Silicon Macs (M1–M4):** Native `arm64` build targeting macOS 13+.',
  '- **Bluetooth pause:** While Headset Mode is ON, macOS system Bluetooth pauses for other devices (AirPods, Bluetooth mouse) and turns back on automatically when you disconnect or quit.',
  '',
  `**Full Changelog:** ${compareUrl}`,
  '',
].join('\n');

if (outPath) {
  fs.writeFileSync(outPath, md, 'utf8');
  console.log(`Wrote release notes to ${outPath}`);
} else {
  process.stdout.write(md);
}
