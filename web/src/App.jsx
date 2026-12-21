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
const REPORT_URL = `${REPO_URL}/issues/new?template=compatibility-report.md`;
const VIDEO_URL = 'https://meez.design/web/media/ext/a9e8d581015638ec.mp4';

const COMPARISON_ROWS = [
  {
    tool: 'Phone Headset',
    highlight: true,
    macMic: 'Yes — full-duplex HFP + AEC',
    contacts: 'Bluetooth PBAP (no phone app)',
    siri: 'Built-in Shortcut',
    tradeoff: 'Pauses macOS system BT while ON; Apple Silicon Skywalk only',
  },
  {
    tool: 'HandsFree 2',
    highlight: false,
    macMic: 'Broken on modern macOS',
    contacts: 'Legacy Bluetooth',
    siri: 'No',
    tradeoff: 'Paid app; Apple IOBluetoothHandsFreeDevice returns kIOReturnUnsupported (-536870201) for phone SCO',
  },
  {
    tool: 'Call Connector / Connecton',
    highlight: false,
    macMic: 'Broken / unreliable on modern macOS',
    contacts: 'Legacy Bluetooth',
    siri: 'No',
    tradeoff: 'Paid/subscription; relies on the same restricted macOS system BT HFP stack',
  },
  {
    tool: 'HFPilot (GitHub)',
    highlight: false,
    macMic: 'Yes — Skywalk + BTstack',
    contacts: 'No',
    siri: 'No',
    tradeoff: 'Built as an AI voice-agent / MCP tool, not a human Phone app; same BT pause trade-off',
  },
  {
    tool: 'KDE Connect / AirDroid',
    highlight: false,
    macMic: 'No (notifications & control only)',
    contacts: 'Android app + Wi-Fi',
    siri: 'No',
    tradeoff: 'Keeps macOS BT on, but unrooted Android blocks Mac mic injection over Wi-Fi',
  },
  {
    tool: 'scrcpy Audio',
    highlight: false,
    macMic: 'No (speaker downlink only)',
    contacts: 'No',
    siri: 'No',
    tradeoff: 'One-way speaker audio only; requires USB or Wi-Fi ADB debugging',
  },
];

const TESTED_MACS = [
  {
    target: 'MacBook Air M4 (Mac16,13) · macOS 26.3',
    detail: 'Broadcom BCM_4388C2 (PCIe Skywalk)',
    status: 'Verified',
    verified: true,
    notes: 'Full-duplex mSBC 16 kHz & CVSD 8 kHz (tx=8027 / rx=8054, 0 errors), PBAP sync, AEC, Siri.',
  },
  {
    target: 'Apple M1 / M2 / M3 Macs',
    detail: 'Broadcom BCM_4387 / BCM_4388 (PCIe Skywalk)',
    status: 'Unverified',
    verified: false,
    notes: 'Same Skywalk IPC architecture; awaiting independent community test reports.',
  },
  {
    target: 'macOS 13 Ventura / 14 Sonoma / 15 Sequoia',
    detail: 'Apple Silicon',
    status: 'Unverified',
    verified: false,
    notes: 'Compiled targeting macOS 13.0+; runtime Skywalk behavior not yet verified on older releases.',
  },
  {
    target: 'Intel Macs',
    detail: 'USB Bluetooth controller',
    status: 'Unsupported',
    verified: false,
    notes: 'Skywalk AppleConvergedIPCRTIInterface pipes are Apple Silicon PCIe only.',
  },
];

const TESTED_PHONES = [
  {
    target: 'Nothing Phone (1) (Android)',
    detail: 'HFP 1.7 + PBAP 1.2',
    status: 'Verified',
    verified: true,
    notes: '466 contacts & 60 recent calls synced over Bluetooth; full-duplex calls & hangup verified.',
  },
  {
    target: 'Google Pixel / Samsung Galaxy / OnePlus',
    detail: 'Android (Stock / One UI / OxygenOS)',
    status: 'Unverified',
    verified: false,
    notes: 'Uses standard Bluetooth HFP + PBAP; testers welcome to submit a report.',
  },
  {
    target: 'Xiaomi / Redmi / Poco',
    detail: 'MIUI / HyperOS',
    status: 'Unverified',
    verified: false,
    notes: 'Standard Bluetooth PBAP avoids ADB OEM restrictions; awaiting test confirmation.',
  },
];

const FAQS = [
  {
    q: 'Why does macOS Bluetooth pause while Phone Headset is connected?',
    a: 'Apple blocks third-party macOS apps from opening phone call audio (HFP SCO) through the system Bluetooth daemon—calling IOBluetoothHandsFreeDevice returns kIOReturnUnsupported (-536870201) on modern macOS. Phone Headset works around this in clean userspace by temporarily taking direct control of your MacBook’s built-in Bluetooth controller via Skywalk and BTstack. AirPods and Bluetooth mice/keyboards disconnect while Headset Mode is ON, and macOS Bluetooth restores automatically the moment you switch off or quit.',
  },
  {
    q: 'Can I use wired headphones or a USB mic while connected?',
    a: 'Yes. Because macOS Bluetooth is paused while Headset Mode is active, Phone Headset uses your Mac’s default CoreAudio input/output—so your MacBook’s built-in mic and speakers, wired 3.5 mm or USB-C headphones, and desktop USB microphones all work seamlessly with hardware Acoustic Echo Cancellation.',
  },
  {
    q: 'What about HandsFree 2 or Call Connector?',
    a: 'Older Mac App Store tools like HandsFree 2 and Call Connector / Connecton rely on Apple’s legacy IOBluetooth Hands-Free APIs, which modern macOS rejects for phone SCO audio. Phone Headset is free, open source, and drives the built-in Apple Silicon Broadcom chip directly via BTstack so two-way voice actually works on current macOS.',
  },
  {
    q: 'Do I need a USB cable, Developer Options, or an Android companion app?',
    a: 'No. Everything runs over standard Bluetooth Classic (HFP 1.7 for calls + PBAP 1.2 for contacts and recent calls). Click Connect in the menu bar, pair PhoneHeadset in your phone’s normal Bluetooth settings, confirm the matching 6-digit security code, and allow Contact Sharing.',
  },
  {
    q: 'Is it secure against nearby Bluetooth devices trying to connect?',
    a: 'Yes. Pairing requires MITM-protected 6-digit Numeric Comparison confirmation on both your Mac and Android. Once paired to your phone, Phone Headset stays hidden (non-discoverable) and automatically rejects unsolicited pairing or connection requests.',
  },
  {
    q: 'How does "Hey Siri" calling work for Android contacts?',
    a: 'Open Settings inside Phone Headset and click Setup Siri Shortcut—the signed shortcut is bundled offline inside the app. Once added (and Allow Running Scripts is ticked once in Shortcuts settings), saying "Hey Siri, Call on Phone" matches your Bluetooth-synced contacts phonetically and dials over HFP.',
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
              <a className="menu-link" href="#tradeoff" onClick={(e) => { e.preventDefault(); scrollTo('tradeoff'); }}>
                <span>Before Installing</span>
                <ArrowUpRight size={14} />
              </a>
              <a className="menu-link" href="#compare" onClick={(e) => { e.preventDefault(); scrollTo('compare'); }}>
                <span>Tool Comparison</span>
                <ArrowUpRight size={14} />
              </a>
              <a className="menu-link" href="#tested" onClick={(e) => { e.preventDefault(); scrollTo('tested'); }}>
                <span>Tested-On Matrix</span>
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
                <button className="btn-outline" onClick={() => scrollTo('tradeoff')}>
                  Read Trade-offs First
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

              <motion.p
                className="hero-tradeoff-note"
                initial={{ y: 12, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 1.25, ease: EASE }}
              >
                Apple Silicon only · Temporarily pauses macOS Bluetooth (AirPods/BT mouse) while Headset Mode is ON; restores automatically on off or quit.
              </motion.p>
            </div>

            <div className="footer-tags">
              <button className="tag-button" onClick={() => scrollTo('compare')}>Compare Tools</button>
              <button className="tag-button" onClick={() => scrollTo('tested')}>Tested-On Matrix</button>
              <button className="tag-button" onClick={() => scrollTo('setup')}>Hey Siri for Android</button>
            </div>
          </motion.div>
        </footer>
      </div>

      {/* === UPFRONT BLUETOOTH TAKEOVER WARNING (BEFORE INSTALLING) === */}
      <section className="section section-compact" id="tradeoff">
        <div className="section-inner">
          <div className="upfront-banner">
            <div className="warning-head">
              <AlertTriangle size={18} />
              <span>Read Before Installing — How Built-In Bluetooth Takeover Works</span>
            </div>
            <p className="upfront-lead">
              If you rely on <strong>AirPods, a Magic Mouse, or a Bluetooth keyboard</strong> while on calls, read this first so there are zero surprises:
            </p>
            <ul>
              <li>
                <strong>macOS Bluetooth pauses while Headset Mode is ON:</strong> Because Apple blocks apps from opening phone call audio (HFP SCO) through the system Bluetooth daemon (returning <code>kIOReturnUnsupported</code>), Phone Headset temporarily powers off macOS Bluetooth and takes direct userspace control of your Apple Silicon Mac's built-in Bluetooth chip.
              </li>
              <li>
                <strong>Wireless Mac peripherals disconnect temporarily:</strong> Your MacBook's built-in trackpad, keyboard, mic, speakers, and any <strong>wired 3.5 mm / USB-C headphones or USB mics</strong> work normally during Headset Mode.
              </li>
              <li>
                <strong>Restores automatically:</strong> Switching Headset Mode OFF or quitting Phone Headset immediately turns macOS system Bluetooth back on and reconnects your accessories.
              </li>
            </ul>
          </div>
        </div>
      </section>

      {/* === FEATURES (NON-TECH FRIENDLY) === */}
      <section className="section" id="features">
        <div className="section-inner">
          <div className="section-kicker">Full-Duplex Bluetooth Calls</div>
          <h2 className="section-title">Answer and actually speak from your MacBook.</h2>
          <p className="section-desc">
            Zero USB dongles, zero cables, zero root, zero SIP changes, and zero Android companion app. Everything runs locally over standard Bluetooth HFP + PBAP.
          </p>

          <div className="features-grid">
            <div className="feature-card">
              <div className="feature-icon"><Mic size={16} /></div>
              <h3>Real MacBook mic &amp; wired headphone support</h3>
              <p>
                Full-duplex Bluetooth Hands-Free (HFP 1.7) audio with Apple VoiceProcessingIO acoustic echo cancellation. Speak naturally through your MacBook microphone, a desktop USB mic, or wired headphones—with zero phone double-audio.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Phone size={16} /></div>
              <h3>Floating call HUD with Apple ringtones</h3>
              <p>
                Incoming calls pop up cleanly at the top-right corner of your Mac with the caller's name, native Mac ringtones (Reflection, Opening, Marimba), first-click Answer or Decline, or top-left X to dock call controls into the menu panel without hanging up.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Users size={16} /></div>
              <h3>Bluetooth Contacts, Recents &amp; Paste-Ready Keypad</h3>
              <p>
                Syncs your full phonebook and recent call history directly over Bluetooth PBAP without USB debugging. Paste numbers with Cmd+V or the Paste button, tap live DTMF tones during calls, and wipe cached contacts anytime in Settings.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><ShieldCheck size={16} /></div>
              <h3>6-digit mutual pairing security &amp; "Hey Siri" dialing</h3>
              <p>
                Enforces MITM-protected 6-digit Numeric Comparison on both Mac and Android, stays hidden once paired, and blocks unknown devices. Bundles the signed Apple Shortcut offline inside Settings so you can say "Hey Siri, Call on Phone" with on-device phonetic contact matching.
              </p>
            </div>
          </div>
        </div>
      </section>

      {/* === HONEST COMPARISON WITH EXISTING TOOLS === */}
      <section className="section" id="compare">
        <div className="section-inner">
          <div className="section-kicker">Honest Comparison</div>
          <h2 className="section-title">How Phone Headset compares to every other option on macOS.</h2>
          <p className="section-desc">
            Legacy Mac App Store apps like HandsFree 2 and Call Connector / Connecton rely on Apple's <code>IOBluetoothHandsFreeDevice</code> API—which fails on modern macOS with <code>kIOReturnUnsupported (-536870201)</code> when opening phone SCO audio. Here is the full picture, including our own trade-offs.
          </p>

          <div className="compare-wrap">
            <table className="compare-table">
              <thead>
                <tr>
                  <th>Tool</th>
                  <th>Mac Mic on Cellular Calls</th>
                  <th>Contacts</th>
                  <th>Hey Siri</th>
                  <th>Trade-off / Status on Modern macOS</th>
                </tr>
              </thead>
              <tbody>
                {COMPARISON_ROWS.map((row) => (
                  <tr key={row.tool} className={row.highlight ? 'compare-row-ours' : ''}>
                    <td className="compare-feature">{row.tool}</td>
                    <td>
                      {row.highlight ? (
                        <span className="compare-pill">
                          <Check size={12} strokeWidth={2.5} />
                          <span>{row.macMic}</span>
                        </span>
                      ) : (
                        <span className="compare-muted">{row.macMic}</span>
                      )}
                    </td>
                    <td className="compare-muted">{row.contacts}</td>
                    <td className="compare-muted">
                      {row.highlight ? (
                        <span className="compare-siri-yes">{row.siri}</span>
                      ) : (
                        <span className="compare-muted-inline"><Minus size={12} /><span>{row.siri}</span></span>
                      )}
                    </td>
                    <td className="compare-muted">{row.tradeoff}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      </section>

      {/* === TESTED-ON MATRIX (TRANSPARENCY & COMMUNITY TESTING) === */}
      <section className="section" id="tested">
        <div className="section-inner">
          <div className="section-kicker">Verified Compatibility</div>
          <h2 className="section-title">Tested-on matrix — what is verified and what needs testers.</h2>
          <p className="section-desc">
            We only mark hardware and OS versions as verified after running real end-to-end calls on them. Everything else is honestly marked unverified—help expand this matrix by submitting a 30-second report.
          </p>

          <div className="matrix-grid">
            <div className="matrix-card">
              <div className="matrix-heading">Mac Models &amp; macOS Versions</div>
              <div className="matrix-list">
                {TESTED_MACS.map((item) => (
                  <div className="matrix-row" key={item.target}>
                    <div className="matrix-row-top">
                      <div>
                        <div className="matrix-target">{item.target}</div>
                        <div className="matrix-detail">{item.detail}</div>
                      </div>
                      <span className={`matrix-badge ${item.verified ? 'matrix-badge-verified' : 'matrix-badge-unverified'}`}>
                        {item.status}
                      </span>
                    </div>
                    <p className="matrix-notes">{item.notes}</p>
                  </div>
                ))}
              </div>
            </div>

            <div className="matrix-card">
              <div className="matrix-heading">Android Phones</div>
              <div className="matrix-list">
                {TESTED_PHONES.map((item) => (
                  <div className="matrix-row" key={item.target}>
                    <div className="matrix-row-top">
                      <div>
                        <div className="matrix-target">{item.target}</div>
                        <div className="matrix-detail">{item.detail}</div>
                      </div>
                      <span className={`matrix-badge ${item.verified ? 'matrix-badge-verified' : 'matrix-badge-unverified'}`}>
                        {item.status}
                      </span>
                    </div>
                    <p className="matrix-notes">{item.notes}</p>
                  </div>
                ))}
              </div>

              <div className="matrix-cta">
                <p>Tested on an M1/M2/M3 Mac, Pixel, Samsung, or Xiaomi?</p>
                <a className="btn-primary" href={REPORT_URL} target="_blank" rel="noreferrer">
                  <span>Submit Compatibility Report</span>
                  <ArrowUpRight size={13} />
                </a>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* === REAL APP SCREENSHOTS === */}
      <section className="section" id="screenshots">
        <div className="section-inner">
          <div className="section-kicker">Interface</div>
          <h2 className="section-title">Native SwiftUI, adaptive from 13" to 16" MacBooks.</h2>
          <p className="section-desc">
            Anchored cleanly below the menu bar with a notch-safe status icon, zero outer shadows, and instant response.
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
              <div className="shot-label"><strong>Settings</strong> — 6-digit mutual Bluetooth pairing security, PBAP sync, Siri setup, and tools</div>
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
                Open Terminal on your Mac and paste this single command—it downloads PhoneHeadset.app into Applications, clears Gatekeeper quarantine, and launches the app:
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
                Your contacts and recent calls sync automatically over Bluetooth. Want hands-free voice dialing? Click Settings → Setup Siri Shortcut inside the app (or download it below) and tick "Allow Running Scripts" once in Shortcuts settings.
              </p>
              <div style={{ marginTop: '10px' }}>
                <a className="btn-primary" href="./Call-on-Phone.shortcut" download="Call on Phone.shortcut">
                  <Download size={13} />
                  <span>Download Siri Shortcut</span>
                </a>
              </div>
            </div>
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
            <a href={REPORT_URL} target="_blank" rel="noreferrer">Report Device</a>
            <a href={`${REPO_URL}/issues`} target="_blank" rel="noreferrer">Issues</a>
          </div>
        </div>
      </footer>
    </>
  );
}
