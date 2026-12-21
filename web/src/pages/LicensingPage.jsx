import React from 'react';
import { ArrowLeft, ArrowUpRight } from 'lucide-react';
import { MIT_LICENSE_TEXT, BTSTACK_LICENSE_TEXT, LICENSE_URL } from '../data/content.js';

export default function LicensingPage({ onBack }) {
  return (
    <main id="main-content" className="subpage">
      <div className="subpage-inner">
        <button type="button" className="back-link" onClick={onBack}>
          <ArrowLeft size={14} aria-hidden="true" />
          <span>Back to Phone Headset</span>
        </button>

        <div className="section-kicker">Open-Source Licenses &amp; Attributions</div>
        <h1 className="subpage-title">Licensing &amp; Credits</h1>
        <p className="section-desc">
          Phone Headset’s own Swift and C source code is licensed under the MIT License. Compiled releases bundle BlueKitchen BTstack, which includes a personal / non-commercial use clause (Clause 4).
        </p>

        <div className="notice-box" role="note" style={{ marginBottom: '28px' }}>
          <strong>Important licensing note (MIT app source + bundled BTstack):</strong>
          <p>
            Phone Headset’s own Swift and C source files in this repository are licensed under the MIT License. Prebuilt releases (and local builds linking <code>third_party/btstack</code>) bundle BlueKitchen BTstack, whose Clause 4 restricts redistribution, use, and modification to personal, non-commercial benefit unless a commercial license is obtained from BlueKitchen GmbH (<code>contact@bluekitchen-gmbh.com</code>).
          </p>
        </div>

        <section className="license-block">
          <div className="license-head">
            <h2>Phone Headset Application Source — MIT License</h2>
            <a className="inline-link" href={LICENSE_URL} target="_blank" rel="noreferrer">
              View LICENSE on GitHub <ArrowUpRight size={13} aria-hidden="true" />
            </a>
          </div>
          <pre className="license-pre">{MIT_LICENSE_TEXT}</pre>
        </section>

        <section className="license-block">
          <div className="license-head">
            <h2>BlueKitchen BTstack (Bundled Bluetooth Stack) — Verbatim License</h2>
            <a className="inline-link" href="https://github.com/bluekitchen/btstack/blob/master/LICENSE" target="_blank" rel="noreferrer">
              Upstream BTstack LICENSE <ArrowUpRight size={13} aria-hidden="true" />
            </a>
          </div>
          <pre className="license-pre">{BTSTACK_LICENSE_TEXT}</pre>
        </section>

        <section className="license-block">
          <h2>Trademark Disclaimer</h2>
          <div className="trademark-box">
            <p>
              Siri, Apple, macOS, MacBook, AirPods, iPhone, Android, and Bluetooth are trademarks of their respective owners. This project is not affiliated with, sponsored by, or endorsed by Apple Inc., Google LLC, or the Bluetooth SIG.
            </p>
          </div>
        </section>
      </div>
    </main>
  );
}
