#!/usr/bin/env node
// CI check: fails if README.md or /web copy contains banned absolute phrases outside quoted text.
// Banned phrases: "no other tool", "none", "zero", "100%", "crystal-clear"

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');

const BANNED = [
  { label: 'no other tool', re: /\bno other tool\b/gi },
  { label: 'none', re: /\bnone\b/gi },
  { label: 'zero', re: /\bzero\b/gi },
  { label: '100%', re: /100%/gi },
  { label: 'crystal-clear', re: /\bcrystal[- ]clear\b/gi },
];

const TARGET_FILES = [
  'README.md',
  'SECURITY.md',
  'web/index.html',
  'web/public/install.sh',
  'web/src/App.jsx',
];

// Also automatically include any additional .jsx/.js data/page modules in web/src (excluding generated releases.json)
function walkJsx(dir) {
  const out = [];
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      out.push(...walkJsx(full));
    } else if (/\.(jsx?|md|html)$/.test(entry.name)) {
      out.push(path.relative(ROOT, full));
    }
  }
  return out;
}

const files = Array.from(new Set([...TARGET_FILES, ...walkJsx(path.join(ROOT, 'web/src'))]));

/**
 * Strips quoted text ("...", '...', `...` inline quotes in prose) and fenced code blocks / HTML/JSX non-prose attributes
 * so legitimate quoted mentions (e.g. citing a phrase) or CSS/SVG attributes (fill="none", width="100%") are not flagged.
 */
function sanitizeLineForProseCheck(line, ext) {
  let s = line;
  if (ext === '.jsx' || ext === '.js' || ext === '.html') {
    // Ignore SVG/CSS/JSX/HTML non-prose attributes like fill="none", preload="none", width="100%", textDecoration: 'none'
    s = s.replace(/\b(?:fill|stroke|preload|display|border|outline|textDecoration|pointerEvents|userSelect|listStyle|width|height|maxWidth|minWidth)\s*[:=]\s*['"`][^'"`]*['"`]/gi, '');
    // Ignore inline style objects like style={{ ... }}
    s = s.replace(/style=\{\{[^}]*\}\}/g, '');
  }
  // Remove explicitly quoted prose snippets ("..." or “...” — only short prose quotes, not JSX string props in data arrays)
  if (ext === '.md') {
    s = s.replace(/“[^”]*”/g, '""');
    s = s.replace(/"[^"\n]*"/g, '""');
    s = s.replace(/`[^`\n]*`/g, '``');
  } else {
    // In JSX/HTML, strip curly quotes “...” and escaped quotes \"...\"
    s = s.replace(/“[^”]*”/g, '""');
    s = s.replace(/\\"[^"\n]*\\"/g, '""');
  }
  return s;
}

let failures = 0;

for (const rel of files) {
  const abs = path.join(ROOT, rel);
  if (!fs.existsSync(abs)) continue;
  const ext = path.extname(rel);
  const content = fs.readFileSync(abs, 'utf8');
  const lines = content.split(/\r?\n/);

  let inFence = false;
  let inBlockComment = false;

  for (let i = 0; i < lines.length; i++) {
    let raw = lines[i];

    // Track markdown fenced code blocks
    if (ext === '.md' && raw.trim().startsWith('```')) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;

    // Skip JS/HTML comments
    if (raw.trim().startsWith('//')) continue;
    if (raw.includes('/*')) inBlockComment = true;
    if (inBlockComment) {
      if (raw.includes('*/')) inBlockComment = false;
      continue;
    }

    const cleaned = sanitizeLineForProseCheck(raw, ext);
    for (const rule of BANNED) {
      rule.re.lastIndex = 0;
      if (rule.re.test(cleaned)) {
        console.error(`[FAIL] ${rel}:${i + 1} contains banned phrase "${rule.label}": ${raw.trim()}`);
        failures++;
      }
    }
  }
}

if (failures > 0) {
  console.error(`\nClaim linter failed with ${failures} violation(s). Replace absolute phrases with bounded, verifiable wording.`);
  process.exit(1);
}

console.log(`Claim linter passed (${files.length} files checked, 0 banned phrases found).`);
