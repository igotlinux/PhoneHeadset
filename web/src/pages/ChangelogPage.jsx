import React from 'react';
import { ArrowLeft, ArrowUpRight, Download } from 'lucide-react';
import releasesData from '../data/releases.json';
import { REPO_URL } from '../data/content.js';
import CopyButton from '../components/CopyButton.jsx';

function formatDate(iso) {
  if (!iso) return 'Unknown date';
  const d = new Date(iso);
  return d.toLocaleDateString('en-US', { year: 'numeric', month: 'short', day: 'numeric', timeZone: 'UTC' });
}

function formatBytes(bytes) {
  if (!bytes) return '';
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export default function ChangelogPage({ onBack }) {
  const releases = releasesData.releases || [];

  return (
    <main id="main-content" className="subpage">
      <div className="subpage-inner">
        <button type="button" className="back-link" onClick={onBack}>
          <ArrowLeft size={14} aria-hidden="true" />
          <span>Back to Phone Headset</span>
        </button>

        <div className="section-kicker">GitHub Releases</div>
        <h1 className="subpage-title">Changelog</h1>
        <p className="section-desc">
          Generated from published GitHub Releases. Stable builds and pre-release builds are marked separately.
        </p>

        <div className="changelog-list">
          {releases.map((rel, idx) => (
            <article className="changelog-card" key={rel.tag}>
              <div className="changelog-head">
                <div className="changelog-title-group">
                  <h2>{rel.name}</h2>
                  <span className={`release-pill ${rel.prerelease ? 'release-pill-pre' : 'release-pill-stable'}`}>
                    {rel.prerelease ? 'Pre-release' : idx === 0 ? 'Latest Stable' : 'Stable'}
                  </span>
                </div>
                <time className="changelog-date" dateTime={rel.publishedAt}>
                  {formatDate(rel.publishedAt)}
                </time>
              </div>

              {rel.dmgUrl && (
                <div className="changelog-downloads">
                  <a className="btn-primary btn-sm" href={rel.dmgUrl}>
                    <Download size={13} aria-hidden="true" />
                    <span>
                      {rel.dmgName || `Download ${rel.tag} DMG`}
                      {rel.dmgSize ? ` (${formatBytes(rel.dmgSize)})` : ''}
                    </span>
                  </a>
                  <a className="btn-outline btn-sm" href={rel.url} target="_blank" rel="noreferrer">
                    <span>View on GitHub</span>
                    <ArrowUpRight size={13} aria-hidden="true" />
                  </a>
                </div>
              )}

              {rel.dmgSha256 && (
                <div className="checksum-row">
                  <div className="checksum-head">
                    <span className="checksum-label">DMG SHA-256</span>
                    <CopyButton text={rel.dmgSha256} ariaLabel={`Copy SHA-256 checksum for ${rel.dmgName}`} />
                  </div>
                  <code className="checksum-code">{rel.dmgSha256}</code>
                </div>
              )}

              {rel.body && (
                <pre className="changelog-notes">{rel.body}</pre>
              )}
            </article>
          ))}
        </div>

        <p className="subpage-footnote">
          Source:{' '}
          <a className="inline-link" href={`${REPO_URL}/releases`} target="_blank" rel="noreferrer">
            github.com/igotlinux/PhoneHeadset/releases
          </a>
        </p>
      </div>
    </main>
  );
}
