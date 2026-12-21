#!/usr/bin/env node
// Fetches GitHub Releases + SHA-256 checksums for the web site (Changelog & DMG Install card).
// Falls back cleanly to existing web/src/data/releases.json if offline or rate-limited.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const OUT_PATH = path.resolve(__dirname, '../src/data/releases.json');
const REPO = 'igotlinux/PhoneHeadset';

const headers = {
  Accept: 'application/vnd.github+json',
  'User-Agent': 'PhoneHeadset-Site-Builder',
};
if (process.env.GITHUB_TOKEN) {
  headers.Authorization = `Bearer ${process.env.GITHUB_TOKEN}`;
}

async function fetchText(url) {
  const res = await fetch(url, { headers });
  if (!res.ok) throw new Error(`HTTP ${res.status} for ${url}`);
  return res.text();
}

async function fetchJson(url) {
  const res = await fetch(url, { headers });
  if (!res.ok) throw new Error(`HTTP ${res.status} for ${url}`);
  return res.json();
}

function parseChecksums(text) {
  const map = {};
  for (const line of text.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    const m = trimmed.match(/^([a-fA-F0-9]{64})\s+(.+)$/);
    if (m) map[m[2].trim()] = m[1].toLowerCase();
  }
  return map;
}

async function main() {
  try {
    const rawReleases = await fetchJson(`https://api.github.com/repos/${REPO}/releases?per_page=20`);
    if (!Array.isArray(rawReleases) || rawReleases.length === 0) {
      throw new Error('No releases returned');
    }

    const releases = [];
    for (const rel of rawReleases) {
      if (rel.draft) continue;
      const assets = Array.isArray(rel.assets) ? rel.assets : [];
      const dmg = assets.find((a) => a.name.endsWith('.dmg'));
      const zip = assets.find((a) => a.name.endsWith('.zip'));
      const checksumAsset = assets.find((a) => a.name === 'checksums.txt');

      let dmgSha256 = '';
      let zipSha256 = '';
      if (dmg?.digest?.startsWith('sha256:')) dmgSha256 = dmg.digest.slice(7);
      if (zip?.digest?.startsWith('sha256:')) zipSha256 = zip.digest.slice(7);

      if ((!dmgSha256 || !zipSha256) && checksumAsset?.browser_download_url && releases.length < 3) {
        try {
          const text = await fetchText(checksumAsset.browser_download_url);
          const parsed = parseChecksums(text);
          if (dmg && parsed[dmg.name]) dmgSha256 = parsed[dmg.name];
          if (zip && parsed[zip.name]) zipSha256 = parsed[zip.name];
        } catch {
          // Optional checksum fetch fallback
        }
      }

      releases.push({
        tag: rel.tag_name,
        version: rel.tag_name.replace(/^v/, ''),
        name: rel.name || rel.tag_name,
        publishedAt: rel.published_at,
        prerelease: Boolean(rel.prerelease || /-(alpha|beta|rc)/i.test(rel.tag_name)),
        url: rel.html_url,
        body: (rel.body || '').trim(),
        dmgName: dmg?.name || '',
        dmgUrl: dmg?.browser_download_url || rel.html_url,
        dmgSize: dmg?.size || 0,
        dmgSha256,
        zipName: zip?.name || '',
        zipUrl: zip?.browser_download_url || '',
        zipSha256,
        checksumsUrl: checksumAsset?.browser_download_url || '',
      });
    }

    const latestStable = releases.find((r) => !r.prerelease) || releases[0];
    const payload = {
      generatedAt: new Date().toISOString(),
      latest: latestStable,
      releases,
    };

    fs.mkdirSync(path.dirname(OUT_PATH), { recursive: true });
    fs.writeFileSync(OUT_PATH, JSON.stringify(payload, null, 2) + '\n', 'utf8');
    console.log(`Wrote ${releases.length} releases to ${OUT_PATH} (latest: ${latestStable.tag})`);
  } catch (err) {
    if (fs.existsSync(OUT_PATH)) {
      console.warn(`Warning: could not refresh GitHub releases (${err.message}); keeping existing ${OUT_PATH}`);
      return;
    }
    console.error(`Error fetching releases and no cached ${OUT_PATH} exists: ${err.message}`);
    process.exit(1);
  }
}

main();
