import React from 'react';
import { ArrowLeft, ArrowUpRight } from 'lucide-react';
import { TROUBLESHOOTING_SECTIONS, BUG_REPORT_URL, COMPAT_REPORT_URL } from '../data/content.js';
import CopyButton from '../components/CopyButton.jsx';

export default function TroubleshootingPage({ onBack }) {
  const logCmd = 'tail -n 100 ~/Library/Logs/PhoneHeadset.log';

  return (
    <main id="main-content" className="subpage">
      <div className="subpage-inner">
        <button type="button" className="back-link" onClick={onBack}>
          <ArrowLeft size={14} aria-hidden="true" />
          <span>Back to Phone Headset</span>
        </button>

        <div className="section-kicker">Support &amp; Diagnostics</div>
        <h1 className="subpage-title">Troubleshooting</h1>
        <p className="section-desc">
          Common setup issues for pairing, Bluetooth PBAP contact sync, call audio routing, restoring macOS Bluetooth, and reading local logs.
        </p>

        <div className="code-bar" style={{ marginBottom: '32px' }}>
          <code>{logCmd}</code>
          <CopyButton text={logCmd} ariaLabel="Copy log tail command" />
        </div>

        <div className="troubleshoot-grid">
          {TROUBLESHOOTING_SECTIONS.map((sec) => (
            <section className="troubleshoot-card" key={sec.id} id={sec.id}>
              <h2>{sec.title}</h2>
              <ol>
                {sec.steps.map((step) => (
                  <li key={step}>{step}</li>
                ))}
              </ol>
            </section>
          ))}
        </div>

        <div className="subpage-cta">
          <div>
            <h2>Still stuck or found a bug?</h2>
            <p>Attach your Mac model, macOS version, phone model, and a redacted excerpt from ~/Library/Logs/PhoneHeadset.log.</p>
          </div>
          <div className="subpage-cta-actions">
            <a className="btn-primary" href={BUG_REPORT_URL} target="_blank" rel="noreferrer">
              <span>Report a Bug</span>
              <ArrowUpRight size={13} aria-hidden="true" />
            </a>
            <a className="btn-outline" href={COMPAT_REPORT_URL} target="_blank" rel="noreferrer">
              <span>Report a Device Result</span>
              <ArrowUpRight size={13} aria-hidden="true" />
            </a>
          </div>
        </div>
      </div>
    </main>
  );
}
