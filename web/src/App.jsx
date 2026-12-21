import React, { useState } from 'react';
import { motion, AnimatePresence } from 'motion/react';
import {
  Plus,
  X,
  Download,
  ArrowUpRight,
  Mic,
  Phone,
  Users,
  ShieldCheck,
  ChevronDown,
  Copy,
  Check,
  Minus,
  AlertTriangle,
} from 'lucide-react';

const EASE = [0.16, 1, 0.3, 1];
const REPO_URL = 'https://github.com/igotlinux/PhoneHeadset';
const RELEASE_URL = `${REPO_URL}/releases/latest`;
const VIDEO_URL = 'https://meez.design/web/media/ext/a9e8d581015638ec.mp4';

const COMPARISON_ROWS = [
  {
    feature: 'Speak through MacBook mic on Android cellular calls',
    ours: 'Full-duplex + AEC',
    others: 'Not supported',
    scrcpy: 'Not supported',
  },
  {
    feature: 'Use wired headphones or USB mic plugged into Mac',
    ours: 'Yes',
    others: 'No',
    scrcpy: 'Speaker only',
  },
  {
    feature: 'Hear caller on Mac speakers (zero phone double-audio)',
    ours: 'Native HFP',
    others: 'No',
    scrcpy: 'Workaround only',
  },
  {
    feature: 'Sync full Contacts & Recents without USB debugging',
    ours: 'Bluetooth PBAP',
    others: 'App + Wi-Fi',
    scrcpy: 'Blocked on MIUI/HyperOS',
  },
  {
    feature: 'Zero USB dongle, zero root, zero SIP disable',
    ours: 'Built-in BT chip',
    others: 'Yes',
    scrcpy: 'Requires ADB',
  },
  {
    feature: 'Dial Android contacts hands-free with "Hey Siri" on Mac',
    ours: 'Real Siri Voice',
    others: 'No',
    scrcpy: 'No',
  },
  {
    feature: '6-digit mutual Bluetooth pairing confirmation',
    ours: 'MITM-protected',
    others: 'Local Wi-Fi',
    scrcpy: 'Open TCP ADB',
  },
];

const FAQS = [
  {
    q: 'Can I actually use my MacBook microphone for Android phone calls?',
    a: 'Yes. Most Mac apps for Android can only show call alerts or mirror speaker audio one-way, leaving you stuck talking into your phone. Phone Headset runs a real Bluetooth Hands-Free (HFP) stack directly on your Apple Silicon MacBook’s built-in Bluetooth chip with CoreAudio VoiceProcessingIO echo cancellation—so callers hear your MacBook mic (or any wired headset plugged into your Mac) clearly on real cellular calls.',
  },
  {
    q: 'Why can’t other Android-to-Mac tools use the MacBook mic on calls?',
    a: 'Apple blocks third-party macOS apps from opening phone call audio (Bluetooth HFP SCO) through the system Bluetooth daemon, and unrooted Android does not allow injecting an external mic over USB or Wi-Fi. Phone Headset solves this in clean userspace by temporarily driving your MacBook’s built-in Bluetooth controller directly via Skywalk and BTstack—with zero USB dongles, zero root, and zero SIP changes.',
  },
  {
    q: 'Do I need a USB cable, Developer Options, or Wi-Fi setup?',
    a: 'No. Version 2 works 100% over standard Bluetooth. Click Connect in the menu bar, pair PhoneHeadset in your phone’s normal Bluetooth settings, and confirm the 6-digit code on both screens. Contacts, recent calls, caller ID, keypad, and full-duplex call audio work across Nothing, Samsung, Pixel, OnePlus, and Xiaomi/Redmi.',
  },
  {
    q: 'Is it secure against nearby Bluetooth devices trying to connect?',
    a: 'Yes. Pairing requires MITM-protected 6-digit Numeric Comparison on both your Mac and Android. Once paired to your phone, Phone Headset stays hidden (non-discoverable) and automatically blocks unsolicited pairing or connection requests.',
  },
  {
    q: 'Why does macOS Bluetooth pause while Phone Headset is connected?',
    a: 'Direct userspace access to the built-in Bluetooth controller requires temporarily pausing macOS system Bluetooth while Headset Mode is active. Switching Headset Mode off or quitting restores macOS Bluetooth immediately.',
  },
  {
    q: 'Is Phone Headset free and private?',
    a: 'Yes. Phone Headset is 100% free, open source (MIT License), and runs completely locally between your MacBook and phone over Bluetooth—zero accounts, zero cloud servers, and zero Homebrew dependencies.',
  },
];

export default function App() {
  const [menuOpen, setMenuOpen] = useState(false);
  const [techOpen, setTechOpen] = useState(false);
  const [copied, setCopied] = useState(false);

  const scrollTo = (id) => {
    setMenuOpen(false);
    const el = document.getElementById(id);
    if (el) el.scrollIntoView({ behavior: 'smooth' });
  };

  const openTechDetails = () => {
    setMenuOpen(false);
    setTechOpen(true);
    setTimeout(() => scrollTo('technical'), 60);
  };

  const copyInstall = () => {
    navigator.clipboard.writeText('curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash');
    setCopied(true);
    setTimeout(() => setCopied(false), 1800);
  };

  return (
    <>
      {/* === FULL-SCREEN HERO === */}
      <div className="page" id="top">
        {/* Fixed Navbar */}
        <motion.nav
          className="nav-bar"
          initial={{ y: -16, opacity: 0 }}
          animate={{ y: 0, opacity: 1 }}
          transition={{ duration: 0.8, ease: EASE }}
        >
          <div className="nav-left">
            <a className="nav-logo" href="#top">
              <svg width="36" height="36" viewBox="0 0 40 40" fill="none" aria-hidden="true">
                <rect x="7" y="19" width="15" height="5.5" rx="2.75" transform="rotate(-35 7 19)" fill="#000" />
                <rect x="17.5" y="24" width="15" height="5.5" rx="2.75" transform="rotate(-35 17.5 24)" fill="#000" />
              </svg>
              <span className="nav-logo-text">PhoneHeadset</span>
            </a>

            <button
              className="nav-menu-btn"
              onClick={() => setMenuOpen((v) => !v)}
              aria-expanded={menuOpen}
              aria-label="Toggle navigation menu"
            >
              <div className="nav-menu-icon">
                {menuOpen ? <X size={12} strokeWidth={3} /> : <Plus size={12} strokeWidth={3} />}
              </div>
              <span className="nav-menu-label">{menuOpen ? 'Close' : 'Menu'}</span>
            </button>

            <div className="nav-tags">
              <span>Real Mac Mic</span>
              <span>Hey Siri Calling</span>
            </div>
          </div>

          <div className="nav-right">
            <button className="nav-right-pill" onClick={openTechDetails}>
              <span className="nav-right-icon" aria-hidden="true">
                <svg width="13" height="13" viewBox="0 0 24 24" fill="none">
                  <circle cx="12" cy="5" r="2.2" fill="currentColor" />
                  <circle cx="12" cy="19" r="2.2" fill="currentColor" />
                  <circle cx="5" cy="12" r="2.2" fill="currentColor" />
                  <circle cx="19" cy="12" r="2.2" fill="currentColor" />
                  <path d="M12 7.5v9M7.5 12h9" stroke="currentColor" strokeWidth="1.5" opacity="0.6" />
                </svg>
              </span>
              <span className="nav-right-label">Tech Details</span>
            </button>
          </div>
        </motion.nav>

        {/* Dropdown Menu */}
        <AnimatePresence>
          {menuOpen && (
            <motion.div
              className="menu-overlay"
              initial={{ opacity: 0, y: -10, scale: 0.98 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: -8, scale: 0.98 }}
              transition={{ duration: 0.22, ease: EASE }}
            >
              <a className="menu-link" href="#features" onClick={(e) => { e.preventDefault(); scrollTo('features'); }}>
                <span>Features</span>
                <ArrowUpRight size={14} />
              </a>
              <a className="menu-link" href="#compare" onClick={(e) => { e.preventDefault(); scrollTo('compare'); }}>
                <span>Why Real Mac Mic</span>
                <ArrowUpRight size={14} />
              </a>
              <a className="menu-link" href="#screenshots" onClick={(e) => { e.preventDefault(); scrollTo('screenshots'); }}>
                <span>Screenshots</span>
                <ArrowUpRight size={14} />
              </a>
              <a className="menu-link" href="#setup" onClick={(e) => { e.preventDefault(); scrollTo('setup'); }}>
                <span>3-Step Setup</span>
                <ArrowUpRight size={14} />
              </a>
              <a className="menu-link" href="#technical" onClick={(e) => { e.preventDefault(); openTechDetails(); }}>
                <span>Technical Details</span>
                <ArrowUpRight size={14} />
              </a>
              <a className="menu-link" href={REPO_URL} target="_blank" rel="noreferrer">
                <span>GitHub Repository</span>
                <ArrowUpRight size={14} />
              </a>
            </motion.div>
          )}
        </AnimatePresence>

        {/* Full-Screen Background Video */}
        <div className="video-container">
          <motion.div
            className="video-wrapper"
            initial={{ opacity: 0, scale: 1.05 }}
            animate={{ opacity: 1, scale: 1 }}
            transition={{ duration: 1.8, ease: EASE }}
          >
            <video src={VIDEO_URL} autoPlay muted loop playsInline />
          </motion.div>
        </div>

        <main className="spacer" />

        {/* Hero Footer Pinned to Bottom */}
        <footer className="bottom-footer">
          <motion.div
            className="footer-inner"
            initial={{ y: 20, opacity: 0 }}
            animate={{ y: 0, opacity: 1 }}
            transition={{ duration: 1.0, delay: 0.5, ease: EASE }}
          >
            <div className="footer-left">
              <motion.div
                className="footer-subtitle"
                initial={{ y: 16, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 0.6, ease: EASE }}
              >
                <div className="dot" />
                <span>Real MacBook mic, speakers &amp; "Hey Siri" calling for Android — pure Bluetooth</span>
              </motion.div>

              <motion.h1
                className="footer-heading"
                initial={{ y: 20, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 0.8, ease: EASE }}
              >
                <div>Talk on Android</div>
                <div>With Your Mac Mic.</div>
              </motion.h1>

              <motion.div
                className="footer-buttons"
                initial={{ y: 16, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 1.0, ease: EASE }}
              >
                <a className="btn-primary" href={RELEASE_URL}>
                  <Download size={14} />
                  <span>Download for Mac</span>
                </a>
                <button className="btn-outline" onClick={() => scrollTo('compare')}>
                  Why It's Different
                </button>
              </motion.div>

              <motion.div
                className="hero-install-bar"
                initial={{ y: 16, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 1.15, ease: EASE }}
              >
                <code>curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash</code>
                <button className="copy-btn" onClick={copyInstall} aria-label="Copy one-line install command">
                  {copied ? <Check size={12} /> : <Copy size={12} />}
                  <span>{copied ? 'Copied' : 'Copy'}</span>
                </button>
              </motion.div>
            </div>

            <div className="footer-tags">
              <button className="tag-button" onClick={() => scrollTo('compare')}>Mac Mic + Wired Headset</button>
              <button className="tag-button" onClick={() => scrollTo('setup')}>Hey Siri for Android</button>
              <button className="tag-button" onClick={() => scrollTo('screenshots')}>Bluetooth Contacts</button>
            </div>
          </motion.div>
        </footer>
      </div>

      {/* === FEATURES (NON-TECH FRIENDLY) === */}
      <section className="section" id="features">
        <div className="section-inner">
          <div className="section-kicker">Full-Duplex Bluetooth Calls</div>
          <h2 className="section-title">Answer and actually speak from your MacBook.</h2>
          <p className="section-desc">
            Other Mac-to-Android utilities stop at call notifications or one-way speaker audio. Phone Headset turns your MacBook into a genuine Bluetooth headset so your Mac mic—or any wired headphones plugged into your Mac—works on real cellular calls.
          </p>

          <div className="features-grid">
            <div className="feature-card">
              <div className="feature-icon"><Mic size={16} /></div>
              <h3>Real MacBook mic &amp; wired headphone support</h3>
              <p>
                Full-duplex Bluetooth Hands-Free (HFP) audio with Apple VoiceProcessingIO acoustic echo cancellation. Speak naturally through your MacBook microphone, a desktop USB mic, or wired headphones—no USB Bluetooth dongle, no root, and no SIP changes.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Phone size={16} /></div>
              <h3>Floating call HUD with Apple ringtones</h3>
              <p>
                Incoming calls pop up cleanly at the top-right corner of your Mac with the caller's name, native Mac ringtones (Reflection, Opening, Marimba), one-click Answer or Decline, or click top-left X to dock call controls into the menu panel without hanging up.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Users size={16} /></div>
              <h3>Bluetooth Contacts, Recents &amp; Paste-Ready Keypad</h3>
              <p>
                Syncs your full phonebook and recent call history directly over Bluetooth PBAP—working across Samsung, Pixel, Nothing, OnePlus, and Xiaomi/Redmi without USB debugging. Paste numbers with Cmd+V or the Paste button, and tap live DTMF tones during calls.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><ShieldCheck size={16} /></div>
              <h3>6-digit mutual pairing security &amp; Siri voice dialing</h3>
              <p>
                Requires MITM-protected 6-digit code confirmation on both Mac and Android, stays hidden once paired, and blocks unknown devices. Pair with the included Apple Shortcut to say "Hey Siri, Call on Phone" with on-device phonetic contact matching.
              </p>
            </div>
          </div>
        </div>
      </section>

      {/* === COMPARISON: WHY PHONE HEADSET IS DIFFERENT === */}
      <section className="section" id="compare">
        <div className="section-inner">
          <div className="section-kicker">The Missing Piece</div>
          <h2 className="section-title">Most tools can pick up a call. Almost none let you use your Mac's mic.</h2>
          <p className="section-desc">
            macOS restricts phone HFP audio on the system Bluetooth stack and unrooted Android blocks ADB mic injection. Phone Headset runs a clean userspace Bluetooth stack on your Mac's own chip so two-way cellular voice actually works.
          </p>

          <div className="compare-wrap">
            <table className="compare-table">
              <thead>
                <tr>
                  <th>Capability</th>
                  <th className="compare-ours-col">Phone Headset</th>
                  <th>KDE Connect / AirDroid</th>
                  <th>scrcpy Audio</th>
                </tr>
              </thead>
              <tbody>
                {COMPARISON_ROWS.map((row) => (
                  <tr key={row.feature}>
                    <td className="compare-feature">{row.feature}</td>
                    <td className="compare-ours">
                      <span className="compare-pill">
                        <Check size={12} strokeWidth={2.5} />
                        <span>{row.ours}</span>
                      </span>
                    </td>
                    <td className="compare-muted">
                      <span className="compare-muted-inline">
                        <Minus size={12} />
                        <span>{row.others}</span>
                      </span>
                    </td>
                    <td className="compare-muted">
                      <span className="compare-muted-inline">
                        <Minus size={12} />
                        <span>{row.scrcpy}</span>
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      </section>

      {/* === REAL APP SCREENSHOTS === */}
      <section className="section" id="screenshots">
        <div className="section-inner">
          <div className="section-kicker">Interface</div>
          <h2 className="section-title">Native SwiftUI, designed for macOS.</h2>
          <p className="section-desc">
            Anchored cleanly below the menu bar (even on notched MacBooks) with zero clutter and instant response.
          </p>

          <div className="shots-grid">
            <div className="shot-card">
              <img src="./screenshots/contacts.png" alt="PhoneHeadset Bluetooth-synced Contacts tab" />
              <div className="shot-label"><strong>Contacts</strong> — Bluetooth PBAP sync with instant search and one-click calling</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/keypad.png" alt="PhoneHeadset Keypad tab with clipboard paste" />
              <div className="shot-label"><strong>Keypad</strong> — Full dial pad with clipboard paste, live contact matching, and in-call DTMF</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/bluetooth.png" alt="PhoneHeadset Settings tab with 6-digit Bluetooth security" />
              <div className="shot-label"><strong>Settings</strong> — 6-digit mutual Bluetooth pairing security, PBAP sync, ringtones, and tools</div>
            </div>
          </div>

          <div className="hud-row">
            <div className="shot-card">
              <img src="./screenshots/incoming-call.png" alt="Floating incoming call popup on Mac" />
              <div className="shot-label"><strong>Incoming Call HUD</strong> — Answer, decline, or hover top-left X to dock into panel</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/active-call.png" alt="Floating active call HUD with Mac mic active" />
              <div className="shot-label"><strong>Active Call HUD</strong> — Live timer with Mac mic &amp; speaker active</div>
            </div>
          </div>
        </div>
      </section>

      {/* === SIMPLE 3-STEP SETUP === */}
      <section className="section" id="setup">
        <div className="section-inner">
          <div className="section-kicker">Getting Started</div>
          <h2 className="section-title">Set up in three simple steps.</h2>
          <p className="section-desc">
            Zero Homebrew tools, zero cables, and zero Developer Options. Self-contained macOS app.
          </p>

          <div className="steps-grid">
            <div className="step-card">
              <div className="step-badge">1</div>
              <h3>One-line install</h3>
              <p>
                Open Terminal on your Mac and paste this single command—it downloads PhoneHeadset.app into Applications, launches it, and optionally adds the Siri Shortcut:
              </p>
              <div className="code-bar">
                <code>curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash</code>
                <button className="copy-btn" onClick={copyInstall}>
                  {copied ? <Check size={12} /> : <Copy size={12} />}
                  <span>{copied ? 'Copied' : 'Copy'}</span>
                </button>
              </div>
            </div>

            <div className="step-card">
              <div className="step-badge">2</div>
              <h3>Pair with 6-digit confirmation</h3>
              <p>
                Grant Microphone &amp; Bluetooth access on launch, click Connect in the menu bar, select "PhoneHeadset" in Android Bluetooth settings, confirm the matching 6-digit code on both screens, and allow Contact Sharing.
              </p>
            </div>

            <div className="step-card">
              <div className="step-badge">3</div>
              <h3>Talk using your Mac mic or Siri</h3>
              <p>
                Your contacts and recent calls sync automatically over Bluetooth. Want hands-free voice dialing? Add the signed Siri Shortcut below and enable "Allow Running Scripts" once in Shortcuts → Settings → Advanced.
              </p>
              <div style={{ marginTop: '10px' }}>
                <a className="btn-primary" href="./Call-on-Phone.shortcut" download="Call on Phone.shortcut">
                  <Download size={13} />
                  <span>Download Siri Shortcut</span>
                </a>
              </div>
            </div>
          </div>

          <div className="warning-box">
            <div className="warning-head">
              <AlertTriangle size={16} />
              <span>Important notices before using</span>
            </div>
            <ul>
              <li>
                <strong>Pauses macOS Bluetooth while connected:</strong> Because macOS blocks third-party apps from opening Bluetooth HFP call audio through the system daemon, Phone Headset temporarily takes direct userspace control of your MacBook's built-in Bluetooth chip (Apple Silicon Macs with Broadcom Skywalk) while connected. Turning off Headset Mode or quitting restores macOS Bluetooth immediately.
              </li>
              <li>
                <strong>Wired headset &amp; USB mic support:</strong> Because macOS Bluetooth is paused while Headset Mode is active, use your MacBook's built-in mic and speakers—or plug in any wired 3.5 mm / USB-C headset or USB microphone—for crystal-clear calls.
              </li>
              <li>
                <strong>First-launch macOS Gatekeeper notice:</strong> If you download the DMG manually instead of using the one-line installer, right-click PhoneHeadset.app and choose Open on first launch.
              </li>
            </ul>
          </div>
        </div>
      </section>

      {/* === TECHNICAL DETAILS (TOGGLEABLE) === */}
      <section className="section" id="technical">
        <div className="section-inner">
          <div className="section-kicker">Under The Hood</div>
          <h2 className="section-title">Technical details &amp; source build.</h2>
          <p className="section-desc">
            Inspect the userspace Bluetooth stack, Skywalk transport, PBAP parser, mutual SSP security, and build commands.
          </p>

          <button className="btn-outline" onClick={() => setTechOpen((v) => !v)}>
            <span>{techOpen ? 'Hide Technical Details' : 'Show Technical Details'}</span>
            <ChevronDown
              size={15}
              style={{
                transform: techOpen ? 'rotate(180deg)' : 'rotate(0deg)',
                transition: 'transform 0.2s ease',
              }}
            />
          </button>

          <AnimatePresence>
            {techOpen && (
              <motion.div
                className="tech-panel"
                initial={{ opacity: 0, y: 12 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: 8 }}
                transition={{ duration: 0.25, ease: EASE }}
              >
                <div className="tech-grid">
                  <div className="tech-card">
                    <h4>Clean-Room Skywalk HCI Transport</h4>
                    <p>When macOS Bluetooth is powered down, the Broadcom controller's Skywalk IPC pipes become available to normal userspace processes (no root, no kext, no SIP disabled):</p>
                    <ul>
                      <li>Resolves <code>hci</code>, <code>acl</code>, and <code>sco</code> <code>IOSkywalkNexusUUID</code> channels under <code>AppleConvergedIPCRTIInterface</code> via IOKit + <code>os_channel_*</code>.</li>
                      <li>Masks <code>Write_Synchronous_Flow_Control_Enable</code> so BTstack uses implicit RX-paced SCO flow control (matching Broadcom's <code>sco_num=1</code> air clock 1-for-1).</li>
                    </ul>
                  </div>

                  <div className="tech-card">
                    <h4>HFP Hands-Free + CoreAudio AEC + SSP Security</h4>
                    <ul>
                      <li>Powered by open-source <strong>BTstack (BSD-3-Clause)</strong> implementing HFP 1.7 Hands-Free (mSBC 16 kHz wideband &amp; CVSD 8 kHz + packet loss concealment).</li>
                      <li>Full-duplex macOS <code>kAudioUnitSubType_VoiceProcessingIO</code> bridge with hardware-accelerated Acoustic Echo Cancellation, automatic gain control, and lock-free ring buffers.</li>
                      <li>Enforces <code>SSP_IO_CAPABILITY_DISPLAY_YES_NO</code> MITM-protected 6-digit Numeric Comparison, rejects legacy PIN pairing, and stays non-discoverable once bonded.</li>
                    </ul>
                  </div>

                  <div className="tech-card">
                    <h4>Bluetooth PBAP Contacts &amp; Recents</h4>
                    <ul>
                      <li>Built-in BTstack <strong>PBAP Client</strong> over GOEP L2CAP ERTM (with automatic RFCOMM fallback) plus PBAP PCE SDP registration.</li>
                      <li>Pulls <code>telecom/pb.vcf</code> (contacts) and <code>telecom/cch.vcf</code> (call history) with property masking (excluding photos for fast transfers).</li>
                      <li>Native Swift vCard 2.1/3.0 parser with RFC line unfolding, UTF-8 <code>QUOTED-PRINTABLE</code> decoding, and <code>X-IRMC-CALL-DATETIME</code> timestamps.</li>
                    </ul>
                  </div>

                  <div className="tech-card">
                    <h4>Siri &amp; Apple Shortcuts Engine</h4>
                    <p>Registered under <code>phoneheadset://</code> plus a fast headless <code>--match</code> CLI reading the Bluetooth-synced local cache:</p>
                    <ul>
                      <li><code>PhoneHeadset --match "Drew"</code> — on-device phonetic + recents-weighted contact matcher (&lt;15 ms) so real Siri asks "Which one?" on ambiguous names.</li>
                      <li><code>phoneheadset://call?q=Name&amp;exact=1</code> — dials exact chosen contact or fuzzy-matches by name/number over HFP.</li>
                      <li><code>phoneheadset://answer</code> / <code>phoneheadset://hangup</code> — answers or ends calls hands-free.</li>
                    </ul>
                  </div>
                </div>

                <pre className="tech-pre">
                  <code>{`git clone ${REPO_URL}.git
cd PhoneHeadset

# Native build (auto-fetches BTstack BSD-3-Clause, requires cmake)
./build.sh

# Universal Binary (Apple Silicon + Intel) + DMG & ZIP
./build.sh --universal --dmg

# Build and install directly to /Applications
./build.sh --install`}</code>
                </pre>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </section>

      {/* === FAQ (MATCHES STRUCTURED DATA) === */}
      <section className="section" id="faq">
        <div className="section-inner">
          <div className="section-kicker">Questions</div>
          <h2 className="section-title">Using your MacBook mic for Android calls — FAQ.</h2>
          <div className="faq-grid">
            {FAQS.map((item) => (
              <div className="faq-card" key={item.q}>
                <h3>{item.q}</h3>
                <p>{item.a}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* === FOOTER === */}
      <footer className="site-footer">
        <div className="site-footer-inner">
          <span>PhoneHeadset — MIT License — Built for macOS &amp; Android</span>
          <div className="site-footer-links">
            <a href={REPO_URL} target="_blank" rel="noreferrer">GitHub</a>
            <a href={`${REPO_URL}/releases`} target="_blank" rel="noreferrer">Releases</a>
            <a href={`${REPO_URL}/issues`} target="_blank" rel="noreferrer">Issues</a>
          </div>
        </div>
      </footer>
    </>
  );
}
