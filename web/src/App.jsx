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
  Bluetooth,
  ChevronDown,
  Copy,
  Check,
  AlertTriangle,
} from 'lucide-react';

const EASE = [0.16, 1, 0.3, 1];
const REPO_URL = 'https://github.com/igotlinux/PhoneHeadset';
const RELEASE_URL = `${REPO_URL}/releases/latest`;
const VIDEO_URL = 'https://meez.design/web/media/ext/a9e8d581015638ec.mp4';

const FAQS = [
  {
    q: 'Can I use my MacBook microphone and wired headphones for Android phone calls?',
    a: 'Yes. Phone Headset runs a native Bluetooth Hands-Free (HFP) stack directly on your Apple Silicon MacBook’s built-in Bluetooth chip with CoreAudio VoiceProcessingIO acoustic echo cancellation, giving you full-duplex Mac mic (or any wired headset plugged into your Mac) and speaker audio on cellular calls—with no USB dongle, no root, and no SIP changes.',
  },
  {
    q: 'Do I need a USB cable, Developer Options, or Wi-Fi setup?',
    a: 'No. Version 2.0 works 100% over Bluetooth. Just click Connect in the menu bar and pair PhoneHeadset in your phone’s normal Bluetooth settings. Your contacts, recent calls, caller ID, keypad, and full-duplex call audio all work over standard Bluetooth (HFP + PBAP) across Android brands including Nothing, Samsung, Pixel, OnePlus, and Xiaomi/Redmi.',
  },
  {
    q: 'Why does macOS Bluetooth pause while Phone Headset is connected?',
    a: 'Apple blocks standard macOS apps from opening phone call audio (HFP SCO) through the system Bluetooth daemon. Phone Headset temporarily takes clean userspace ownership of your Mac’s built-in Bluetooth controller while connected, and automatically restores macOS system Bluetooth the moment you toggle off or quit.',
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
              <span>Pure Bluetooth</span>
              <span>Mac Mic + Speaker</span>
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
                <span>v2.0 — Pure Bluetooth Mac headset for Android</span>
              </motion.div>

              <motion.h1
                className="footer-heading"
                initial={{ y: 20, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 0.8, ease: EASE }}
              >
                <div>One Mac, Every</div>
                <div>Call. Pure Bluetooth.</div>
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
                <button className="btn-outline" onClick={() => scrollTo('setup')}>
                  How It Works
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
              <button className="tag-button" onClick={() => scrollTo('features')}>Mac Mic &amp; Speaker</button>
              <button className="tag-button" onClick={() => scrollTo('screenshots')}>Bluetooth Contacts</button>
              <button className="tag-button" onClick={() => scrollTo('technical')}>Siri Shortcuts</button>
            </div>
          </motion.div>
        </footer>
      </div>

      {/* === FEATURES (NON-TECH FRIENDLY) === */}
      <section className="section" id="features">
        <div className="section-inner">
          <div className="section-kicker">Everyday Simplicity</div>
          <h2 className="section-title">Your Android phone, right inside your Mac menu bar.</h2>
          <p className="section-desc">
            Zero cables, zero USB debugging, zero Wi-Fi setup, and zero extra hardware. Pair over normal Bluetooth once and take real cellular calls straight from your Mac.
          </p>

          <div className="features-grid">
            <div className="feature-card">
              <div className="feature-icon"><Mic size={16} /></div>
              <h3>Talk with your Mac mic or wired headphones</h3>
              <p>
                Full-duplex Bluetooth Hands-Free audio with Apple VoiceProcessingIO acoustic echo cancellation. Speak through your MacBook microphone or any wired headset plugged into your Mac, and hear callers clearly with zero phone double-audio.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Phone size={16} /></div>
              <h3>Floating call banner with Apple ringtones</h3>
              <p>
                Incoming calls pop up cleanly in the top-right corner of your Mac with the caller's real name, native Mac ringtones (Reflection, Opening, Marimba), one-click Answer or Decline, and a live call timer.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Users size={16} /></div>
              <h3>Contacts, Recents, and live DTMF Keypad</h3>
              <p>
                Syncs your full phonebook and recent call history directly over Bluetooth PBAP—working across Samsung, Pixel, Nothing, OnePlus, and Xiaomi/Redmi without Developer Options. Dial numbers or tap keypad tones during calls.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Bluetooth size={16} /></div>
              <h3>Built-in Bluetooth and real Siri voice dialing</h3>
              <p>
                Runs directly on your MacBook's built-in Bluetooth chip and pairs with a ready-to-import Apple Shortcut so you can say "Hey Siri, Call on Phone"—with phonetic matching and Siri asking "Which one?" when multiple contacts match.
              </p>
            </div>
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
              <img src="./screenshots/keypad.png" alt="PhoneHeadset Keypad tab" />
              <div className="shot-label"><strong>Keypad</strong> — Full dial pad with clipboard paste, live contact matching, and in-call DTMF</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/bluetooth.png" alt="PhoneHeadset Settings tab" />
              <div className="shot-label"><strong>Settings</strong> — 6-digit mutual Bluetooth pairing security, PBAP sync, ringtones, and tools</div>
            </div>
          </div>

          <div className="hud-row">
            <div className="shot-card">
              <img src="./screenshots/incoming-call.png" alt="Floating incoming call popup on Mac" />
              <div className="shot-label"><strong>Incoming Call HUD</strong> — Answer, decline, or hover top-left to dismiss</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/active-call.png" alt="Floating active call HUD on Mac" />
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
              <h3>Pair over normal Bluetooth</h3>
              <p>
                Click the phone icon in your Mac's menu bar and press Connect. On your phone, open Bluetooth settings, pair with "PhoneHeadset", and tap Allow when prompted for Contact Sharing.
              </p>
            </div>

            <div className="step-card">
              <div className="step-badge">3</div>
              <h3>Call from Mac or Siri</h3>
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
                <strong>Wired headset support:</strong> Because macOS Bluetooth is paused while Headset Mode is active, use your MacBook's built-in mic and speakers—or plug in any wired 3.5 mm or USB-C headphones/mic—for crystal-clear calls.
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
            Inspect the userspace Bluetooth stack, Skywalk transport, PBAP parser, and build commands.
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
                    <h4>HFP Hands-Free + CoreAudio AEC</h4>
                    <ul>
                      <li>Powered by open-source <strong>BTstack (BSD-3-Clause)</strong> implementing HFP 1.7 Hands-Free (mSBC 16 kHz wideband &amp; CVSD 8 kHz + packet loss concealment).</li>
                      <li>Full-duplex macOS <code>kAudioUnitSubType_VoiceProcessingIO</code> bridge with hardware-accelerated Acoustic Echo Cancellation, automatic gain control, and lock-free ring buffers.</li>
                      <li>Supports caller ID (<code>+CLIP</code>), call state indicators (<code>+CIEV</code> / <code>+CLCC</code>), dialing, answering, hangup, and live in-call DTMF (<code>AT+VTS</code>).</li>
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
          <h2 className="section-title">Using Android calls on MacBook — FAQ.</h2>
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
