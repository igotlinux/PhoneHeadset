import React, { useState } from 'react';
import { motion, AnimatePresence } from 'motion/react';
import {
  Plus,
  X,
  Download,
  ArrowUpRight,
  Music,
  Phone,
  Users,
  Wifi,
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
    q: 'Can I answer Android phone calls on my MacBook?',
    a: 'Yes. Phone Headset pops up a floating incoming call banner in the top-right corner of your MacBook with the caller’s name from your synced Android contacts, plays a built-in Mac ringtone, lets you Answer or Decline with one click, and streams the caller’s voice straight to your Mac speakers.',
  },
  {
    q: 'Does Phone Headset work wirelessly without a USB cable?',
    a: 'Yes. After a quick one-time setup, Phone Headset automatically discovers your Android phone on the same Wi-Fi network so you can unplug the cable and stream music, sync contacts, dial numbers, and manage calls wirelessly.',
  },
  {
    q: 'Can I use my MacBook microphone for Android cellular calls?',
    a: 'You hear the caller clearly on your MacBook speakers while your Android earpiece automatically lowers to minimum, and you speak into your Android phone’s microphone nearby. Both macOS and unrooted Android restrict injecting an external Mac microphone into cellular calls over Wi-Fi or built-in Bluetooth.',
  },
  {
    q: 'Is Phone Headset free and private?',
    a: 'Yes. Phone Headset is 100% free, open source (MIT License), and runs completely locally between your MacBook and Android phone over your own Wi-Fi or USB connection—no accounts and no cloud servers.',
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

  const copyBrew = () => {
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
              <span>macOS 13+</span>
              <span>Android 11+</span>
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
                <span>Free &amp; open-source Mac app for Android</span>
              </motion.div>

              <motion.h1
                className="footer-heading"
                initial={{ y: 20, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 0.8, ease: EASE }}
              >
                <div>One Mac, Every</div>
                <div>Call. Wirelessly.</div>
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
                <button className="copy-btn" onClick={copyBrew} aria-label="Copy one-line install command">
                  {copied ? <Check size={12} /> : <Copy size={12} />}
                  <span>{copied ? 'Copied' : 'Copy'}</span>
                </button>
              </motion.div>
            </div>

            <div className="footer-tags">
              <button className="tag-button" onClick={() => scrollTo('features')}>Wi-Fi Audio</button>
              <button className="tag-button" onClick={() => scrollTo('screenshots')}>Contacts &amp; Calls</button>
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
            No browser tabs, no cloud accounts, and no cables after setup. Keep working on your Mac while your phone stays on your desk.
          </p>

          <div className="features-grid">
            <div className="feature-card">
              <div className="feature-icon"><Music size={16} /></div>
              <h3>Music and calls switch automatically</h3>
              <p>
                Keep both switches turned on. Your phone's Spotify, YouTube, and Reels play through your Mac speakers. When a call arrives, it switches to the caller's voice—and resumes your music when you hang up.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Phone size={16} /></div>
              <h3>Floating call banner with Apple ringtones</h3>
              <p>
                Incoming calls pop up cleanly in the top-right corner of your Mac with the caller's real name, native Mac ringtones (Reflection, Opening, Marimba), and one-click Answer or Decline.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Users size={16} /></div>
              <h3>Contacts, Recents, and Keypad</h3>
              <p>
                Search all your Android contacts, redial recent or missed calls, or dial any number from the built-in keypad—without ever picking up your phone.
              </p>
            </div>

            <div className="feature-card">
              <div className="feature-icon"><Wifi size={16} /></div>
              <h3>Wireless discovery and real Siri voice calling</h3>
              <p>
                Automatically discovers nearby Android phones on your Wi-Fi, and ships with a ready-to-import Apple Shortcut so you can say "Hey Siri, Call on Phone"—with phonetic name matching and Siri asking "Which one?" when multiple contacts match.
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
              <img src="./screenshots/contacts.png" alt="PhoneHeadset Contacts tab" />
              <div className="shot-label"><strong>Contacts</strong> — Instant search with one-click calling</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/keypad.png" alt="PhoneHeadset Keypad tab" />
              <div className="shot-label"><strong>Keypad</strong> — Full dial pad with live contact matching</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/audio.png" alt="PhoneHeadset Audio and Discovered Devices tab" />
              <div className="shot-label"><strong>Audio &amp; Devices</strong> — Independent switches, ringtones, and Wi-Fi discovery</div>
            </div>
          </div>

          <div className="hud-row">
            <div className="shot-card">
              <img src="./screenshots/incoming-call.png" alt="Floating incoming call popup on Mac" />
              <div className="shot-label"><strong>Incoming Call HUD</strong> — Answer, decline, or hover top-left to dismiss</div>
            </div>
            <div className="shot-card">
              <img src="./screenshots/active-call.png" alt="Floating active call HUD on Mac" />
              <div className="shot-label"><strong>Active Call HUD</strong> — Live call timer and one-click hang up</div>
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
            Works on Apple Silicon (M1–M4) and Intel Macs running macOS 13 or newer.
          </p>

          <div className="steps-grid">
            <div className="step-card">
              <div className="step-badge">1</div>
              <h3>One-line install</h3>
              <p>
                Open Terminal on your Mac and paste this single command—it installs PhoneHeadset into Applications, sets up scrcpy &amp; adb, downloads the Siri Shortcut, and launches the app:
              </p>
              <div className="code-bar">
                <code>curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash</code>
                <button className="copy-btn" onClick={copyBrew}>
                  {copied ? <Check size={12} /> : <Copy size={12} />}
                  <span>{copied ? 'Copied' : 'Copy'}</span>
                </button>
              </div>
            </div>

            <div className="step-card">
              <div className="step-badge">2</div>
              <h3>Enable debugging on Android</h3>
              <p>
                On your phone, open Settings → About phone and tap Build number 7 times. Then go to System → Developer options and turn on USB debugging (or Wireless debugging).
              </p>
            </div>

            <div className="step-card">
              <div className="step-badge">3</div>
              <h3>Connect wirelessly &amp; add Siri</h3>
              <p>
                Plug in your phone once, tap Allow, click USB → Wi-Fi in the Audio tab, and unplug. Want Siri voice dialing? Download the signed Shortcut below, double-click to add, and enable "Allow Running Scripts" in Shortcuts → Settings → Advanced.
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
                <strong>Phone calls use your Android's microphone:</strong> You hear callers clearly on your Mac speakers (while the phone earpiece automatically lowers to minimum), and you speak into your phone nearby. Both macOS and unrooted Android restrict routing a Mac microphone into cellular calls without extra hardware.
              </li>
              <li>
                <strong>Use on trusted Wi-Fi networks only:</strong> Wireless mode uses Android ADB over your local Wi-Fi. Prefer Android's built-in encrypted Wireless Debugging and avoid leaving debugging open on public Wi-Fi.
              </li>
              <li>
                <strong>First-launch macOS Gatekeeper notice:</strong> Because this is a free, ad-hoc signed open-source app, macOS may ask for confirmation on first open—right-click PhoneHeadset.app and choose Open.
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
            Inspect the architecture, audio pipeline, Siri URL scheme, and build commands.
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
                    <h4>Audio Pipeline</h4>
                    <p>Headless <code>scrcpy</code> audio transport (<code>--no-video --no-window --no-control</code>) over Wi-Fi or USB ADB:</p>
                    <ul>
                      <li><strong>Media:</strong> <code>--audio-source=playback</code> captures Opus media audio and silences phone playback.</li>
                      <li><strong>Calls:</strong> Auto-switches to <code>--audio-source=voice-call-downlink</code> on call events, lowers Android <code>STREAM_VOICE_CALL</code> to 1, and restores volume on hangup.</li>
                      <li><strong>Buffering:</strong> 120 ms on Wi-Fi, 60 ms on USB.</li>
                    </ul>
                  </div>

                  <div className="tech-card">
                    <h4>Discovery, Contacts &amp; Call State</h4>
                    <ul>
                      <li><strong>Discovery:</strong> Combines <code>adb devices -l</code> and <code>adb mdns services</code> (<code>_adb._tcp</code> / <code>_adb-tls-connect._tcp</code>).</li>
                      <li><strong>Call state:</strong> Remote-filtered <code>dumpsys telephony.registry</code> + <code>dumpsys telecom</code> (~150 ms per poll).</li>
                      <li><strong>Directory:</strong> Local <code>content://com.android.contacts/data/phones</code> and <code>content://call_log/calls</code> queries. Zero cloud traffic.</li>
                    </ul>
                  </div>

                  <div className="tech-card">
                    <h4>Siri &amp; Apple Shortcuts Engine</h4>
                    <p>Registered under <code>phoneheadset://</code> plus a fast headless <code>--match</code> CLI for native Siri voice disambiguation:</p>
                    <ul>
                      <li><code>PhoneHeadset --match "Drew"</code> — on-device phonetic + recents-weighted contact matcher (returns 0, 1, or 2–5 names so real Siri asks "Which one?").</li>
                      <li><code>phoneheadset://call?q=Name&amp;exact=1</code> — dials exact chosen contact or fuzzy-matches by name/number.</li>
                      <li><code>phoneheadset://answer</code> / <code>phoneheadset://hangup</code> — answers or ends calls.</li>
                      <li><code>phoneheadset://media?on=1</code> — toggles media streaming.</li>
                    </ul>
                  </div>

                  <div className="tech-card">
                    <h4>Why Not Built-In Bluetooth Audio?</h4>
                    <ul>
                      <li>Modern macOS rejects phone-initiated Bluetooth HFP SCO audio links with <code>kIOReturnUnsupported (-536870201)</code> and provides no A2DP Sink role to apps.</li>
                      <li>Unrooted Android blocks external microphone injection into cellular baseband uplink over USB/Wi-Fi.</li>
                      <li>Zero-dependency Swift/SwiftUI binary compiled directly with <code>swiftc</code> (Universal <code>arm64</code> + <code>x86_64</code>).</li>
                    </ul>
                  </div>
                </div>

                <pre className="tech-pre">
                  <code>{`git clone ${REPO_URL}.git
cd PhoneHeadset

# Native build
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
