import React, { useState, useEffect, lazy, Suspense } from 'react';
import { motion, AnimatePresence, MotionConfig } from 'motion/react';
import {
  Plus,
  X,
  Download,
  ArrowUpRight,
  Mic,
  Phone,
  Users,
  Shield,
  ChevronDown,
  AlertTriangle,
  Sun,
  Moon,
  Lock,
  Trash2,
  Eye,
  FileCode2,
} from 'lucide-react';
import releasesData from './data/releases.json';
import {
  REPO_URL,
  SECURITY_URL,
  INSTALL_SCRIPT_SRC_URL,
  INSTALL_SCRIPT_URL,
  COMPAT_REPORT_URL,
  HERO_VIDEO_URL,
  HERO_REQUIREMENTS,
  BEFORE_YOU_INSTALL,
  TESTED_DEVICES,
  KNOWN_LIMITATIONS,
  PERMISSIONS_ITEMS,
  PRIVACY_ITEMS,
  UNINSTALL_STEPS,
  FAQ_ITEMS,
} from './data/content.js';
import CopyButton from './components/CopyButton.jsx';
import DemoCallPlaceholder from './components/DemoCallPlaceholder.jsx';
import ComparisonSection from './components/ComparisonSection.jsx';

const TroubleshootingPage = lazy(() => import('./pages/TroubleshootingPage.jsx'));
const ChangelogPage = lazy(() => import('./pages/ChangelogPage.jsx'));
const LicensingPage = lazy(() => import('./pages/LicensingPage.jsx'));

const EASE = [0.16, 1, 0.3, 1];
const SUBPAGES = new Set(['troubleshooting', 'changelog', 'licensing']);

function parseRoute() {
  const raw = window.location.hash.replace(/^#\/?/, '').trim();
  if (SUBPAGES.has(raw)) return raw;
  return 'home';
}

function formatReleaseDate(iso) {
  if (!iso) return 'Unavailable';
  const d = new Date(iso);
  return d.toLocaleDateString('en-US', { year: 'numeric', month: 'short', day: 'numeric', timeZone: 'UTC' });
}

function formatMB(bytes) {
  if (!bytes) return '';
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export default function App() {
  const [route, setRoute] = useState(parseRoute);
  const [menuOpen, setMenuOpen] = useState(false);
  const [techOpen, setTechOpen] = useState(false);
  const [videoReady, setVideoReady] = useState(false);
  const [theme, setTheme] = useState(() => {
    try {
      const saved = window.localStorage.getItem('ph-theme');
      if (saved === 'light' || saved === 'dark') return saved;
    } catch {}
    return window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  });

  const latest = releasesData.latest || {
    tag: 'v2.0.2',
    version: '2.0.2',
    publishedAt: '',
    prerelease: false,
    dmgName: 'PhoneHeadset-2.0.2-macOS.dmg',
    dmgUrl: `${REPO_URL}/releases/latest`,
    dmgSize: 0,
    dmgSha256: 'See checksums.txt in GitHub Releases',
    checksumsUrl: `${REPO_URL}/releases/latest`,
  };

  const curlCmd = `curl -fsSL ${INSTALL_SCRIPT_URL} | bash`;
  const verifyCmd = latest.dmgName ? `shasum -a 256 ~/Downloads/${latest.dmgName}` : 'shasum -a 256 PhoneHeadset.dmg';

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    try {
      window.localStorage.setItem('ph-theme', theme);
    } catch {}
  }, [theme]);

  useEffect(() => {
    const onHashChange = () => {
      const next = parseRoute();
      setRoute(next);
      if (next !== 'home') window.scrollTo({ top: 0, behavior: 'auto' });
    };
    window.addEventListener('hashchange', onHashChange);
    return () => window.removeEventListener('hashchange', onHashChange);
  }, []);

  // Lazy-load background hero video after initial paint (respects reduced motion and Data Saver)
  useEffect(() => {
    if (route !== 'home') return;
    const reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const saveData = Boolean(navigator.connection && navigator.connection.saveData);
    if (reduced || saveData) return;
    let cancelled = false;
    const enable = () => {
      if (!cancelled) setVideoReady(true);
    };
    if ('requestIdleCallback' in window) {
      const id = window.requestIdleCallback(enable, { timeout: 1200 });
      return () => {
        cancelled = true;
        window.cancelIdleCallback(id);
      };
    }
    const timer = window.setTimeout(enable, 600);
    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [route]);

  const goPage = (page) => {
    setMenuOpen(false);
    if (page === 'home') {
      window.location.hash = '#top';
      setRoute('home');
      window.scrollTo({ top: 0, behavior: 'smooth' });
    } else {
      window.location.hash = `#/${page}`;
      setRoute(page);
      window.scrollTo({ top: 0, behavior: 'auto' });
    }
  };

  const scrollToSection = (id) => {
    setMenuOpen(false);
    if (route !== 'home') {
      setRoute('home');
      window.location.hash = `#${id}`;
      window.setTimeout(() => {
        const el = document.getElementById(id);
        if (el) el.scrollIntoView({ behavior: 'smooth' });
      }, 60);
      return;
    }
    const el = document.getElementById(id);
    if (el) el.scrollIntoView({ behavior: 'smooth' });
  };

  const openTechDetails = () => {
    setMenuOpen(false);
    setTechOpen(true);
    scrollToSection('technical');
  };

  const toggleTheme = () => setTheme((t) => (t === 'dark' ? 'light' : 'dark'));

  return (
    <MotionConfig reducedMotion="user">
      <a className="skip-link" href="#main-content">
        Skip to main content
      </a>

      {/* === FIXED NAVBAR === */}
      <motion.nav
        className="nav-bar"
        aria-label="Primary navigation"
        initial={{ y: -16, opacity: 0 }}
        animate={{ y: 0, opacity: 1 }}
        transition={{ duration: 0.7, ease: EASE }}
      >
        <div className="nav-left">
          <a
            className="nav-logo"
            href="#top"
            onClick={(e) => {
              e.preventDefault();
              goPage('home');
            }}
          >
            <svg width="32" height="32" viewBox="0 0 40 40" fill="none" aria-hidden="true">
              <rect x="7" y="19" width="15" height="5.5" rx="2.75" transform="rotate(-35 7 19)" fill="currentColor" />
              <rect x="17.5" y="24" width="15" height="5.5" rx="2.75" transform="rotate(-35 17.5 24)" fill="currentColor" />
            </svg>
            <span className="nav-logo-text">PhoneHeadset</span>
          </a>

          <button
            type="button"
            className="nav-menu-btn"
            onClick={() => setMenuOpen((v) => !v)}
            aria-expanded={menuOpen}
            aria-controls="site-nav-menu"
          >
            <span className="nav-menu-icon" aria-hidden="true">
              {menuOpen ? <X size={12} strokeWidth={3} /> : <Plus size={12} strokeWidth={3} />}
            </span>
            <span className="nav-menu-label">{menuOpen ? 'Close' : 'Menu'}</span>
            <span className="sr-only"> navigation</span>
          </button>

          <div className="nav-tags" aria-label="Platform highlights">
            <span>Apple Silicon</span>
            <span>Mac Mic + Siri</span>
          </div>
        </div>

        <div className="nav-right">
          <button
            type="button"
            className="theme-toggle-btn"
            onClick={toggleTheme}
            aria-label={theme === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
            title={theme === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
          >
            {theme === 'dark' ? <Sun size={14} aria-hidden="true" /> : <Moon size={14} aria-hidden="true" />}
          </button>

          <button
            type="button"
            className="nav-right-pill"
            onClick={openTechDetails}
          >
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

      {/* === MENU OVERLAY === */}
      <AnimatePresence>
        {menuOpen && (
          <motion.div
            id="site-nav-menu"
            className="menu-overlay"
            role="menu"
            initial={{ opacity: 0, y: -10, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: -8, scale: 0.98 }}
            transition={{ duration: 0.2, ease: EASE }}
          >
            <a className="menu-link" href="#before-install" onClick={(e) => { e.preventDefault(); scrollToSection('before-install'); }}>
              <span>Before You Install</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <a className="menu-link" href="#install" onClick={(e) => { e.preventDefault(); scrollToSection('install'); }}>
              <span>Download &amp; Verify</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <a className="menu-link" href="#compare" onClick={(e) => { e.preventDefault(); scrollToSection('compare'); }}>
              <span>Alternatives Comparison</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <a className="menu-link" href="#tested" onClick={(e) => { e.preventDefault(); scrollToSection('tested'); }}>
              <span>Tested Devices</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <a className="menu-link" href="#security" onClick={(e) => { e.preventDefault(); scrollToSection('security'); }}>
              <span>Security &amp; Privacy</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <div className="menu-divider" role="separator" />
            <a className="menu-link" href="#/troubleshooting" onClick={(e) => { e.preventDefault(); goPage('troubleshooting'); }}>
              <span>Troubleshooting</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <a className="menu-link" href="#/changelog" onClick={(e) => { e.preventDefault(); goPage('changelog'); }}>
              <span>Changelog ({latest.tag})</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <a className="menu-link" href="#/licensing" onClick={(e) => { e.preventDefault(); goPage('licensing'); }}>
              <span>Licensing &amp; Credits</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
            <a className="menu-link" href={REPO_URL} target="_blank" rel="noreferrer">
              <span>GitHub Repository</span>
              <ArrowUpRight size={14} aria-hidden="true" />
            </a>
          </motion.div>
        )}
      </AnimatePresence>

      {route === 'troubleshooting' ? (
        <Suspense fallback={<main id="main-content" className="subpage"><div className="subpage-inner"><p>Loading troubleshooting…</p></div></main>}>
          <TroubleshootingPage onBack={() => goPage('home')} />
        </Suspense>
      ) : route === 'changelog' ? (
        <Suspense fallback={<main id="main-content" className="subpage"><div className="subpage-inner"><p>Loading changelog…</p></div></main>}>
          <ChangelogPage onBack={() => goPage('home')} />
        </Suspense>
      ) : route === 'licensing' ? (
        <Suspense fallback={<main id="main-content" className="subpage"><div className="subpage-inner"><p>Loading licensing…</p></div></main>}>
          <LicensingPage onBack={() => goPage('home')} />
        </Suspense>
      ) : (
        <>
          {/* === FULL-SCREEN HERO === */}
          <header className="page" id="top">
            <div className="video-container" aria-hidden="true">
              {videoReady && (
                <motion.div
                  className="video-wrapper"
                  initial={{ opacity: 0, scale: 1.04 }}
                  animate={{ opacity: 1, scale: 1 }}
                  transition={{ duration: 1.4, ease: EASE }}
                >
                  <video
                    src={HERO_VIDEO_URL}
                    autoPlay
                    muted
                    loop
                    playsInline
                    preload="none"
                  />
                </motion.div>
              )}
            </div>

            <div className="spacer" />

            <div className="bottom-footer">
              <motion.div
                className="footer-inner"
                initial={{ y: 18, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.8, delay: 0.25, ease: EASE }}
              >
                <div className="footer-left">
                  <div className="hero-meta-row">
                    <div className="footer-subtitle">
                      <span className="dot" aria-hidden="true" />
                      <span>Open-source Mac menu-bar headset for Android calls &amp; &ldquo;Hey Siri&rdquo; dialing</span>
                    </div>
                    <button
                      type="button"
                      className="version-badge"
                      onClick={() => goPage('changelog')}
                    >
                      <span>{latest.tag}</span>
                      <span aria-hidden="true">·</span>
                      <span>{formatReleaseDate(latest.publishedAt)}</span>
                      <span aria-hidden="true">·</span>
                      <span>{latest.prerelease ? 'Pre-release' : 'Stable'}</span>
                      <span className="sr-only"> — View changelog</span>
                    </button>
                  </div>

                  <h1 className="footer-heading">
                    <div>Talk on Android</div>
                    <div>With Your Mac Mic.</div>
                  </h1>

                  {/* Task A1: Requirements strip directly under hero headline */}
                  <ul className="req-strip" aria-label="System requirements and trade-offs">
                    {HERO_REQUIREMENTS.map((req) => (
                      <li className="req-pill" key={req.label}>
                        <span>{req.label}</span>
                      </li>
                    ))}
                  </ul>

                  <div className="footer-buttons">
                    <button type="button" className="btn-primary" onClick={() => scrollToSection('before-install')}>
                      <Download size={14} aria-hidden="true" />
                      <span>Get Phone Headset</span>
                    </button>
                    <button type="button" className="btn-outline" onClick={() => scrollToSection('compare')}>
                      Compare Alternatives
                    </button>
                  </div>
                </div>

                <div className="footer-tags">
                  <button type="button" className="tag-button" onClick={() => scrollToSection('tested')}>
                    Tested Devices
                  </button>
                  <button type="button" className="tag-button" onClick={() => goPage('troubleshooting')}>
                    Troubleshooting
                  </button>
                  <button type="button" className="tag-button" onClick={() => goPage('changelog')}>
                    Changelog
                  </button>
                </div>
              </motion.div>
            </div>
          </header>

          <main id="main-content">
            {/* === TASK B7: BEFORE YOU INSTALL (ABOVE INSTALL SECTION) === */}
            <section className="section" id="before-install" aria-labelledby="before-install-heading">
              <div className="section-inner">
                <div className="section-kicker">Read First</div>
                <h2 className="section-title" id="before-install-heading">Before you install.</h2>
                <p className="section-desc">
                  Phone Headset makes real trade-offs to route Android cellular voice through your Mac’s microphone. Read these requirements and risks before downloading.
                </p>

                <div className="before-grid">
                  {BEFORE_YOU_INSTALL.map((item) => (
                    <div className="before-card" key={item.title}>
                      <div className="before-head">
                        <AlertTriangle size={15} aria-hidden="true" />
                        <h3>{item.title}</h3>
                      </div>
                      <p>{item.body}</p>
                    </div>
                  ))}
                </div>
              </div>
            </section>

            {/* === TASK B8: INSTALL (DMG + SHA-256 FIRST; CURL|BASH OPTIONAL) === */}
            <section className="section" id="install" aria-labelledby="install-heading">
              <div className="section-inner">
                <div className="section-kicker">Download · {latest.tag}</div>
                <h2 className="section-title" id="install-heading">Install on Apple Silicon Mac.</h2>
                <p className="section-desc">
                  Download the DMG directly and verify its SHA-256 checksum, use the optional installer script, or build from source.
                </p>

                <div className="install-primary-card">
                  <div className="install-primary-top">
                    <div>
                      <div className="install-label">Recommended · Manual DMG</div>
                      <h3>{latest.dmgName || `PhoneHeadset-${latest.version}-macOS.dmg`}</h3>
                      <p className="install-meta">
                        {latest.tag} · Published {formatReleaseDate(latest.publishedAt)}
                        {latest.dmgSize ? ` · ${formatMB(latest.dmgSize)}` : ''} · Ad-hoc signed (right-click &rarr; Open on first launch)
                      </p>
                    </div>
                    <a className="btn-primary" href={latest.dmgUrl}>
                      <Download size={14} aria-hidden="true" />
                      <span>Download DMG</span>
                    </a>
                  </div>

                  <div className="checksum-block">
                    <div className="checksum-row">
                      <span className="checksum-label">SHA-256</span>
                      <code className="checksum-code">{latest.dmgSha256 || 'See checksums.txt in GitHub Releases'}</code>
                      <CopyButton
                        text={latest.dmgSha256 || ''}
                        ariaLabel="Copy DMG SHA-256 checksum"
                      />
                    </div>
                    <div className="checksum-row">
                      <span className="checksum-label">Verify</span>
                      <code className="checksum-code">{verifyCmd}</code>
                      <CopyButton text={verifyCmd} ariaLabel="Copy shasum verification command" />
                    </div>
                  </div>
                </div>

                <div className="install-secondary-grid">
                  <div className="step-card">
                    <div className="install-label">Optional · Installer Script</div>
                    <h3>One-line Terminal install</h3>
                    <p>
                      Prefer inspecting scripts before running?{' '}
                      <a className="inline-link" href={INSTALL_SCRIPT_SRC_URL} target="_blank" rel="noreferrer">
                        Read install.sh source
                      </a>
                      . In plain language, it checks the latest GitHub release tag, downloads the release ZIP, copies <code>PhoneHeadset.app</code> to <code>/Applications</code>, removes macOS’s quarantine flag, launches the app, and asks interactively whether to download and open the optional Siri Shortcut.
                    </p>
                    <div className="code-bar">
                      <code>{curlCmd}</code>
                      <CopyButton text={curlCmd} ariaLabel="Copy optional one-line install script command" />
                    </div>
                  </div>

                  <div className="step-card">
                    <div className="install-label">Optional · Build From Source</div>
                    <h3>Compile locally with Xcode CLT + cmake</h3>
                    <p>
                      Clone the repository and run <code>./build.sh --install</code>. Requires Apple Xcode Command Line Tools (<code>xcode-select --install</code>) and <code>cmake</code>. The script compiles Swift directly with <code>swiftc</code> and builds the bundled BTstack helper.
                    </p>
                    <div className="code-bar">
                      <code>git clone {REPO_URL}.git &amp;&amp; cd PhoneHeadset &amp;&amp; ./build.sh --install</code>
                      <CopyButton
                        text={`git clone ${REPO_URL}.git && cd PhoneHeadset && ./build.sh --install`}
                        ariaLabel="Copy build from source command"
                      />
                    </div>
                  </div>
                </div>

                <div className="setup-flow">
                  <h3>After installing</h3>
                  <ol className="numbered-list">
                    <li>Open <strong>Phone Headset</strong> and allow Microphone and Bluetooth permissions when prompted.</li>
                    <li>Click <strong>Connect</strong> in the menu bar, then select <strong>PhoneHeadset</strong> in your Android phone’s Bluetooth settings.</li>
                    <li>Confirm the matching <strong>6-digit numeric code</strong> on both screens, then allow <strong>Contact sharing</strong> on your phone to sync contacts and recent calls via PBAP.</li>
                    <li>
                      Optional voice dialing: open <strong>Settings &rarr; Setup Siri Shortcut</strong> inside the app (or download{' '}
                      <a className="inline-link" href="./Call-on-Phone.shortcut" download="Call on Phone.shortcut">
                        Call-on-Phone.shortcut
                      </a>
                      ) and enable <strong>Shortcuts &rarr; Settings &rarr; Advanced &rarr; Allow Running Scripts</strong>.
                    </li>
                  </ol>
                </div>
              </div>
            </section>

            {/* === TASK C12: DEMO VIDEO PLACEHOLDER === */}
            <section className="section" id="demo" aria-labelledby="demo-heading">
              <div className="section-inner">
                <div className="section-kicker">Live Proof</div>
                <h2 className="section-title" id="demo-heading">Real call demonstration.</h2>
                <p className="section-desc">
                  A short recording of an actual cellular call answered on a MacBook using the Mac microphone and speakers.
                </p>
                <DemoCallPlaceholder src={null} />
              </div>
            </section>

            {/* === TASK A2 & A4: FEATURES & HOW BLUETOOTH WORKS === */}
            <section className="section" id="features" aria-labelledby="features-heading">
              <div className="section-inner">
                <div className="section-kicker">How It Works</div>
                <h2 className="section-title" id="features-heading">Built for Apple Silicon, using standard HFP &amp; PBAP protocols.</h2>
                <p className="section-desc">
                  Older Bluetooth calling apps for Mac were built for Intel Macs. Phone Headset is a free, open-source option built for Apple Silicon: it uses standard Bluetooth HFP and PBAP protocols through its own userspace Bluetooth stack (BTstack over Skywalk), which is why macOS system Bluetooth pauses while connected.
                </p>

                <div className="features-grid">
                  <div className="feature-card">
                    <div className="feature-icon" aria-hidden="true"><Mic size={16} /></div>
                    <h3>Mac mic, wired headphones &amp; echo cancellation</h3>
                    <p>
                      Bridges Bluetooth HFP call audio to macOS CoreAudio <code>VoiceProcessingIO</code> (acoustic echo cancellation). Supports voice-grade audio—wideband mSBC 16 kHz when the phone supports it, or CVSD 8 kHz otherwise—using your MacBook’s mic/speakers or wired headphones.
                    </p>
                  </div>

                  <div className="feature-card">
                    <div className="feature-icon" aria-hidden="true"><Phone size={16} /></div>
                    <h3>Menu-bar Phone UI &amp; floating call HUD</h3>
                    <p>
                      Floating incoming and active call banner with built-in macOS ringtones, first-click Answer/Decline/Hang Up, and a top-left close button that moves call controls into the menu panel without ending the call. Adaptive layout for 13&Prime; to 16&Prime; screens.
                    </p>
                  </div>

                  <div className="feature-card">
                    <div className="feature-icon" aria-hidden="true"><Users size={16} /></div>
                    <h3>Bluetooth PBAP contacts, recents &amp; DTMF keypad</h3>
                    <p>
                      Pulls contacts and recent call history over standard Bluetooth PBAP without installing an Android companion app. Includes clipboard paste in the dialer, live in-call DTMF tones, and a Settings button to clear locally cached contacts.
                    </p>
                  </div>

                  <div className="feature-card">
                    <div className="feature-icon" aria-hidden="true"><Shield size={16} /></div>
                    <h3>6-digit pairing &amp; optional &ldquo;Hey Siri&rdquo; Shortcut</h3>
                    <p>
                      Uses 6-digit numeric comparison pairing and stays non-discoverable after pairing. Bundles an optional &ldquo;Call on Phone&rdquo; Siri Shortcut (requires enabling &ldquo;Allow Running Scripts&rdquo; in Apple Shortcuts) for phonetic contact lookup.
                    </p>
                  </div>
                </div>
              </div>
            </section>

            {/* === COMPARISON SECTION (DATA-DRIVEN FROM comparison.json) === */}
            <ComparisonSection />

            {/* === TASK A6 & C18: TESTED DEVICES TABLE + REPORT CTA === */}
            <section className="section" id="tested" aria-labelledby="tested-heading">
              <div className="section-inner">
                <div className="section-kicker">Compatibility</div>
                <h2 className="section-title" id="tested-heading">Tested devices.</h2>
                <p className="section-desc">
                  Wideband speech (mSBC 16 kHz) is used when the phone supports it; otherwise calls negotiate narrowband CVSD 8 kHz. Unverified entries below have not yet been confirmed by independent test reports.
                </p>

                <div className="compare-wrap" tabIndex={0} role="region" aria-label="Tested devices compatibility table">
                  <table className="compare-table">
                    <thead>
                      <tr>
                        <th scope="col">Phone Model</th>
                        <th scope="col">Android Version</th>
                        <th scope="col">macOS Version</th>
                        <th scope="col">Mac Model</th>
                        <th scope="col">Result</th>
                        <th scope="col">Wideband (mSBC)</th>
                      </tr>
                    </thead>
                    <tbody>
                      {TESTED_DEVICES.map((d) => (
                        <tr key={d.phoneModel}>
                          <th scope="row" className="compare-feature">{d.phoneModel}</th>
                          <td>{d.androidVersion}</td>
                          <td>{d.macosVersion}</td>
                          <td>{d.macModel}</td>
                          <td>{d.result}</td>
                          <td>{d.wideband}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>

                <div className="cta-bar">
                  <p>Tested Phone Headset on your Apple Silicon Mac and Android phone?</p>
                  <a className="btn-primary" href={COMPAT_REPORT_URL} target="_blank" rel="noreferrer">
                    <span>Report a Device Result</span>
                    <ArrowUpRight size={13} aria-hidden="true" />
                  </a>
                </div>
              </div>
            </section>

            {/* === TASK C13: KNOWN LIMITATIONS === */}
            <section className="section" id="limitations" aria-labelledby="limitations-heading">
              <div className="section-inner">
                <div className="section-kicker">Scope &amp; Constraints</div>
                <h2 className="section-title" id="limitations-heading">Known limitations.</h2>
                <div className="features-grid">
                  {KNOWN_LIMITATIONS.map((lim) => (
                    <div className="feature-card" key={lim.title}>
                      <h3>{lim.title}</h3>
                      <p>{lim.body}</p>
                    </div>
                  ))}
                </div>
              </div>
            </section>

            {/* === TASK A5: ACCURATE SECURITY SECTION === */}
            <section className="section" id="security" aria-labelledby="security-heading">
              <div className="section-inner">
                <div className="section-kicker">Security Model</div>
                <h2 className="section-title" id="security-heading">Security: what pairing does and does not guarantee.</h2>
                <p className="section-desc">
                  Phone Headset is an independent open-source project and has <strong>not been independently audited</strong>. Review the scope below before deciding if it fits your threat model.
                </p>

                <div className="security-grid">
                  <div className="feature-card">
                    <div className="feature-icon" aria-hidden="true"><Lock size={16} /></div>
                    <h3>What pairing is designed to do</h3>
                    <ul className="plain-list">
                      <li>Uses Bluetooth SSP 6-digit numeric comparison so you can confirm both devices show the same code before bonding.</li>
                      <li>Stays non-discoverable after a phone is paired, unless you manually open a timed pairing window (Pair New).</li>
                      <li>Rejects legacy weak PIN-code pairing requests.</li>
                      <li>Publishes SHA-256 checksums for release DMGs so you can verify download integrity.</li>
                    </ul>
                  </div>

                  <div className="feature-card">
                    <div className="feature-icon" aria-hidden="true"><AlertTriangle size={16} /></div>
                    <h3>What it does not guarantee</h3>
                    <ul className="plain-list">
                      <li>Not independently security-audited.</li>
                      <li>Ad-hoc signed, not Apple-notarized (no Apple malware scan or Developer ID signature).</li>
                      <li>Relies on undocumented macOS Skywalk interfaces and a bundled C Bluetooth stack (BTstack).</li>
                      <li>Local caches (contacts, call history, link keys, logs) sit in your macOS user Library folders protected by standard macOS account/FileVault encryption rather than a separate app passphrase.</li>
                    </ul>
                  </div>
                </div>

                <div className="cta-bar">
                  <p>Found a security issue? Report it privately instead of opening a public issue.</p>
                  <a className="btn-outline" href={SECURITY_URL} target="_blank" rel="noreferrer">
                    <span>Read SECURITY.md</span>
                    <ArrowUpRight size={13} aria-hidden="true" />
                  </a>
                </div>
              </div>
            </section>

            {/* === TASK B9: PERMISSIONS EXPLAINED === */}
            <section className="section" id="permissions" aria-labelledby="permissions-heading">
              <div className="section-inner">
                <div className="section-kicker">Transparency</div>
                <h2 className="section-title" id="permissions-heading">Permissions explained.</h2>
                <p className="section-desc">
                  Every permission Phone Headset asks for—and why it is requested.
                </p>

                <div className="stack-list">
                  {PERMISSIONS_ITEMS.map((item) => (
                    <div className="stack-card" key={item.name}>
                      <h3>{item.name}</h3>
                      <p>{item.why}</p>
                    </div>
                  ))}
                </div>
              </div>
            </section>

            {/* === TASK B10: PRIVACY SECTION === */}
            <section className="section" id="privacy" aria-labelledby="privacy-heading">
              <div className="section-inner">
                <div className="section-kicker">Local-First Design</div>
                <h2 className="section-title" id="privacy-heading">Privacy &amp; local data.</h2>
                <div className="features-grid">
                  {PRIVACY_ITEMS.map((item) => (
                    <div className="feature-card" key={item.title}>
                      <div className="feature-icon" aria-hidden="true"><Eye size={16} /></div>
                      <h3>{item.title}</h3>
                      <p>{item.body}</p>
                    </div>
                  ))}
                </div>
              </div>
            </section>

            {/* === TASK B11: UNINSTALL SECTION === */}
            <section className="section" id="uninstall" aria-labelledby="uninstall-heading">
              <div className="section-inner">
                <div className="section-kicker">Clean Removal</div>
                <h2 className="section-title" id="uninstall-heading">How to uninstall completely.</h2>
                <div className="uninstall-card">
                  <div className="before-head" style={{ marginBottom: '12px' }}>
                    <Trash2 size={16} aria-hidden="true" />
                    <h3>Remove the app, pairing, logs, and optional Shortcut</h3>
                  </div>
                  <ol className="numbered-list">
                    {UNINSTALL_STEPS.map((step) => (
                      <li key={step}>{step}</li>
                    ))}
                  </ol>
                  <div className="code-bar" style={{ marginTop: '16px' }}>
                    <code>rm -rf ~/Library/Logs/PhoneHeadset.log ~/Library/Caches/PhoneHeadset &quot;~/Library/Application Support/PhoneHeadset&quot;</code>
                    <CopyButton
                      text='rm -rf ~/Library/Logs/PhoneHeadset.log ~/Library/Caches/PhoneHeadset "$HOME/Library/Application Support/PhoneHeadset"'
                      ariaLabel="Copy cleanup command for logs and cached files"
                    />
                  </div>
                </div>
              </div>
            </section>

            {/* === SCREENSHOTS (LAZY-LOADED, ACCESSIBLE ALT TEXT) === */}
            <section className="section" id="screenshots" aria-labelledby="screenshots-heading">
              <div className="section-inner">
                <div className="section-kicker">Interface</div>
                <h2 className="section-title" id="screenshots-heading">Native SwiftUI menu-bar interface.</h2>
                <p className="section-desc">
                  Anchored below the menu bar with Contacts, Recents, Keypad, Settings, and a floating call banner.
                </p>

                <div className="shots-grid">
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/contacts-400.webp 400w, ./screenshots/contacts.webp 720w"
                        sizes="(max-width: 767px) 92vw, 31vw"
                      />
                      <img
                        src="./screenshots/contacts.png"
                        alt="Phone Headset Contacts tab showing a searchable list of Bluetooth-synced contacts with one-click call buttons"
                        width="720"
                        height="976"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Contacts</strong> — Searchable Bluetooth PBAP contacts</figcaption>
                  </figure>
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/keypad-400.webp 400w, ./screenshots/keypad.webp 720w"
                        sizes="(max-width: 767px) 92vw, 31vw"
                      />
                      <img
                        src="./screenshots/keypad.png"
                        alt="Phone Headset Keypad tab showing number entry with clipboard paste button, contact match, and 0 through 9 dial tiles"
                        width="720"
                        height="976"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Keypad</strong> — Dial pad with clipboard paste &amp; DTMF</figcaption>
                  </figure>
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/bluetooth-400.webp 400w, ./screenshots/bluetooth.webp 720w"
                        sizes="(max-width: 767px) 92vw, 31vw"
                      />
                      <img
                        src="./screenshots/bluetooth.png"
                        alt="Phone Headset Settings tab showing Bluetooth Headset toggle, paired phone status, Pair New, Sync Contacts, ringtone picker, and Siri setup"
                        width="720"
                        height="976"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Settings</strong> — Bluetooth pairing, sync, ringtones &amp; Siri</figcaption>
                  </figure>
                </div>

                <div className="hud-row">
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/incoming-call-480.webp 480w, ./screenshots/incoming-call.webp 726w"
                        sizes="(max-width: 767px) 92vw, 46vw"
                      />
                      <img
                        src="./screenshots/incoming-call.png"
                        alt="Floating macOS incoming call banner displaying caller name, phone number, Decline button, and Answer button"
                        width="726"
                        height="170"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Incoming Call HUD</strong> — Answer, decline, or dock into menu panel</figcaption>
                  </figure>
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/active-call-480.webp 480w, ./screenshots/active-call.webp 726w"
                        sizes="(max-width: 767px) 92vw, 46vw"
                      />
                      <img
                        src="./screenshots/active-call.png"
                        alt="Floating macOS active call banner showing call duration timer, Mac mic and speaker active indicator, and End button"
                        width="726"
                        height="170"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Active Call HUD</strong> — Live call duration and End control</figcaption>
                  </figure>
                </div>
              </div>
            </section>

            {/* === TECHNICAL DETAILS (COLLAPSIBLE) === */}
            <section className="section" id="technical" aria-labelledby="technical-heading">
              <div className="section-inner">
                <div className="section-kicker">Architecture</div>
                <h2 className="section-title" id="technical-heading">Technical details &amp; source build.</h2>
                <p className="section-desc">
                  Inspect how the userspace Bluetooth stack, Skywalk transport, PBAP parser, and CoreAudio bridge work.
                </p>

                <button
                  type="button"
                  className="btn-outline"
                  onClick={() => setTechOpen((v) => !v)}
                  aria-expanded={techOpen}
                  aria-controls="tech-details-panel"
                >
                  <FileCode2 size={14} aria-hidden="true" />
                  <span>{techOpen ? 'Hide Technical Details' : 'Show Technical Details'}</span>
                  <ChevronDown
                    size={15}
                    aria-hidden="true"
                    style={{
                      transform: techOpen ? 'rotate(180deg)' : 'rotate(0deg)',
                      transition: 'transform 0.2s ease',
                    }}
                  />
                </button>

                <AnimatePresence>
                  {techOpen && (
                    <motion.div
                      id="tech-details-panel"
                      className="tech-panel"
                      initial={{ opacity: 0, y: 12 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: 8 }}
                      transition={{ duration: 0.25, ease: EASE }}
                    >
                      <div className="tech-grid">
                        <div className="tech-card">
                          <h4>Skywalk HCI Transport</h4>
                          <p>When macOS Bluetooth is powered off, Apple Silicon Broadcom Skywalk IPC channels become accessible to userspace processes:</p>
                          <ul>
                            <li>Resolves <code>hci</code>, <code>acl</code>, and <code>sco</code> <code>IOSkywalkNexusUUID</code> channels under <code>AppleConvergedIPCRTIInterface</code> via IOKit + <code>os_channel_*</code>.</li>
                            <li>Uses implicit RX-paced SCO flow control by masking <code>Write_Synchronous_Flow_Control_Enable</code> so Broadcom SCO transmit stays paced to the incoming air clock.</li>
                          </ul>
                        </div>

                        <div className="tech-card">
                          <h4>HFP Hands-Free + CoreAudio AEC</h4>
                          <ul>
                            <li>Bundles BlueKitchen <strong>BTstack</strong> (personal / non-commercial license; see Licensing page) implementing HFP 1.7 Hands-Free (mSBC 16 kHz wideband when supported, CVSD 8 kHz fallback).</li>
                            <li>Bridges PCM audio to macOS <code>kAudioUnitSubType_VoiceProcessingIO</code> for acoustic echo cancellation.</li>
                            <li>Enforces <code>SSP_IO_CAPABILITY_DISPLAY_YES_NO</code> 6-digit numeric comparison pairing.</li>
                          </ul>
                        </div>

                        <div className="tech-card">
                          <h4>Bluetooth PBAP Contacts &amp; Recents</h4>
                          <ul>
                            <li>Uses BTstack’s PBAP Client over GOEP L2CAP ERTM (with RFCOMM fallback) to pull <code>telecom/pb.vcf</code> and <code>telecom/cch.vcf</code>.</li>
                            <li>Parses vCard 2.1/3.0 locally in Swift (line unfolding, UTF-8 <code>QUOTED-PRINTABLE</code>, and call timestamps).</li>
                          </ul>
                        </div>

                        <div className="tech-card">
                          <h4>Siri Shortcut Integration</h4>
                          <p>Registers the <code>phoneheadset://</code> URL scheme and a headless <code>--match</code> CLI reading the local cache:</p>
                          <ul>
                            <li><code>PhoneHeadset --match &quot;Name&quot;</code> — on-device phonetic contact matcher used by the optional Shortcut.</li>
                            <li><code>phoneheadset://call?q=Name&amp;exact=1</code>, <code>phoneheadset://answer</code>, <code>phoneheadset://hangup</code>.</li>
                          </ul>
                        </div>
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>
            </section>

            {/* === TASK C16: EXPANDED FAQ === */}
            <section className="section" id="faq" aria-labelledby="faq-heading">
              <div className="section-inner">
                <div className="section-kicker">Questions</div>
                <h2 className="section-title" id="faq-heading">Frequently asked questions.</h2>
                <div className="faq-grid">
                  {FAQ_ITEMS.map((item) => (
                    <div className="faq-card" key={item.q}>
                      <h3>{item.q}</h3>
                      <p>{item.a}</p>
                    </div>
                  ))}
                </div>
              </div>
            </section>
          </main>
        </>
      )}

      {/* === FOOTER === */}
      <footer className="site-footer">
        <div className="site-footer-inner">
          <div className="site-footer-brand">
            <span>Phone Headset — MIT app source · BTstack bundled (personal / non-commercial)</span>
            <span className="site-footer-tm">
              Siri, Apple, Android, and Bluetooth are trademarks of their respective owners; not affiliated or endorsed.
            </span>
          </div>
          <nav className="site-footer-links" aria-label="Footer navigation">
            <a href="#/troubleshooting" onClick={(e) => { e.preventDefault(); goPage('troubleshooting'); }}>Troubleshooting</a>
            <a href="#/changelog" onClick={(e) => { e.preventDefault(); goPage('changelog'); }}>Changelog</a>
            <a href="#/licensing" onClick={(e) => { e.preventDefault(); goPage('licensing'); }}>Licensing</a>
            <a href={SECURITY_URL} target="_blank" rel="noreferrer">Security</a>
            <a href={COMPAT_REPORT_URL} target="_blank" rel="noreferrer">Report Device</a>
            <a href={REPO_URL} target="_blank" rel="noreferrer">GitHub</a>
          </nav>
        </div>
      </footer>
    </MotionConfig>
  );
}
