import React, { useState, useEffect, lazy, Suspense } from 'react';
import { motion, AnimatePresence, MotionConfig } from 'motion/react';
import {
  Plus,
  X,
  Download,
  ArrowUpRight,
  ChevronDown,
  Sun,
  Moon,
  ShieldCheck,
} from 'lucide-react';
import releasesData from './data/releases.json';
import {
  REPO_URL,
  SECURITY_URL,
  INSTALL_SCRIPT_SRC_URL,
  INSTALL_SCRIPT_URL,
  COMPAT_REPORT_URL,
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
import ComparisonSection from './components/ComparisonSection.jsx';

const HERO_DEMOS = [
  {
    id: 'incoming',
    label: 'Incoming Call',
    src: './demo-walkthrough.mp4',
    poster: './demo-poster.webp',
    caption: 'Android rings → answer on the macOS top-right HUD → live call & hang up.',
  },
  {
    id: 'dialer',
    label: 'Dial & Contacts',
    src: './demo-dialer.mp4',
    poster: './demo-dialer-poster.webp',
    caption: 'Search Bluetooth-synced contacts, paste in Keypad, and dial Android from Mac.',
  },
  {
    id: 'settings',
    label: 'Settings & BT Restore',
    src: './demo-settings.mp4',
    poster: './demo-settings-poster.webp',
    caption: 'Sync contacts via PBAP and restore macOS Bluetooth automatically when done.',
  },
];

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
  const [installTab, setInstallTab] = useState('brew');
  const [showFullNotices, setShowFullNotices] = useState(false);
  const [showChecksum, setShowChecksum] = useState(false);
  const [trustTab, setTrustTab] = useState('security');
  const [openFaq, setOpenFaq] = useState(0);
  const [heroDemoId, setHeroDemoId] = useState('incoming');
  const [prefersReducedMotion, setPrefersReducedMotion] = useState(false);

  const [theme, setTheme] = useState(() => {
    try {
      const saved = window.localStorage.getItem('ph-theme-v2');
      if (saved === 'light' || saved === 'dark') return saved;
    } catch {}
    return 'light';
  });

  const latest = releasesData.latest || {
    tag: 'v2.0.4',
    version: '2.0.4',
    publishedAt: '',
    prerelease: false,
    dmgName: 'PhoneHeadset-2.0.4-macOS.dmg',
    dmgUrl: `${REPO_URL}/releases/latest`,
    dmgSize: 0,
    dmgSha256: 'See checksums.txt in GitHub Releases',
    checksumsUrl: `${REPO_URL}/releases/latest`,
  };

  const brewCmd = 'brew install --cask igotlinux/tap/phoneheadset';
  const curlCmd = `curl -fsSL ${INSTALL_SCRIPT_URL} | bash`;
  const verifyCmd = latest.dmgName ? `shasum -a 256 ~/Downloads/${latest.dmgName}` : 'shasum -a 256 PhoneHeadset.dmg';
  const buildCmd = `git clone ${REPO_URL}.git && cd PhoneHeadset && ./build.sh --install`;
  const cleanupCmd = 'rm -rf ~/Library/Logs/PhoneHeadset.log ~/Library/Caches/PhoneHeadset "$HOME/Library/Application Support/PhoneHeadset"';

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    try {
      window.localStorage.setItem('ph-theme-v2', theme);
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

  useEffect(() => {
    if (!menuOpen) return;
    const onKey = (e) => {
      if (e.key === 'Escape') setMenuOpen(false);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [menuOpen]);

  useEffect(() => {
    if (!window.matchMedia) return;
    const mq = window.matchMedia('(prefers-reduced-motion: reduce)');
    setPrefersReducedMotion(mq.matches);
    const onChange = (e) => setPrefersReducedMotion(e.matches);
    mq.addEventListener?.('change', onChange);
    return () => mq.removeEventListener?.('change', onChange);
  }, []);

  const activeHeroDemo = HERO_DEMOS.find((d) => d.id === heroDemoId) || HERO_DEMOS[0];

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

  const openTrustTab = (tabId) => {
    setTrustTab(tabId);
    scrollToSection('trust');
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
        transition={{ duration: 0.8, ease: EASE }}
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
            <svg width="36" height="36" viewBox="0 0 40 40" fill="none" aria-hidden="true">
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
            className="nav-right-pill"
            onClick={() => openTrustTab('architecture')}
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

          <button
            type="button"
            className="theme-toggle-btn"
            onClick={toggleTheme}
            aria-label={theme === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
            title={theme === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
          >
            {theme === 'dark' ? <Sun size={14} aria-hidden="true" /> : <Moon size={14} aria-hidden="true" />}
          </button>
        </div>
      </motion.nav>

      {/* === MENU OVERLAY === */}
      <AnimatePresence>
        {menuOpen && (
          <>
            <motion.div
              className="menu-backdrop"
              aria-hidden="true"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.16 }}
              onClick={() => setMenuOpen(false)}
            />
            <motion.div
              id="site-nav-menu"
              className="menu-overlay"
              role="menu"
              initial={{ opacity: 0, y: -10, scale: 0.98 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: -8, scale: 0.98 }}
              transition={{ duration: 0.2, ease: EASE }}
            >
              <a className="menu-link" href="#install" onClick={(e) => { e.preventDefault(); scrollToSection('install'); }}>
                <span>Install &amp; Setup</span>
                <ArrowUpRight size={14} aria-hidden="true" />
              </a>
              <a className="menu-link" href="#screenshots" onClick={(e) => { e.preventDefault(); scrollToSection('screenshots'); }}>
                <span>Walkthrough &amp; UI</span>
                <ArrowUpRight size={14} aria-hidden="true" />
              </a>
              <a className="menu-link" href="#compare" onClick={(e) => { e.preventDefault(); scrollToSection('compare'); }}>
                <span>How It Compares</span>
                <ArrowUpRight size={14} aria-hidden="true" />
              </a>
              <a className="menu-link" href="#tested" onClick={(e) => { e.preventDefault(); scrollToSection('tested'); }}>
                <span>Tested Devices</span>
                <ArrowUpRight size={14} aria-hidden="true" />
              </a>
              <a className="menu-link" href="#trust" onClick={(e) => { e.preventDefault(); openTrustTab('security'); }}>
                <span>Security, Privacy &amp; Uninstall</span>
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
          </>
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
          {/* === PRODUCT-FIRST HERO === */}
          <header className="hero-page" id="top">
            <div className="hero-inner">
              <motion.div
                className="hero-copy"
                initial={{ y: 16, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.65, ease: EASE }}
              >
                <div className="footer-subtitle">
                  <span className="dot" aria-hidden="true" />
                  <span>
                    Free &amp; open-source macOS app ·{' '}
                    <button
                      type="button"
                      className="subtitle-version-link"
                      onClick={() => goPage('changelog')}
                    >
                      {latest.tag} ({formatReleaseDate(latest.publishedAt)}, {latest.prerelease ? 'Pre-release' : 'Stable'})
                    </button>
                  </span>
                </div>

                <h1 className="hero-heading">
                  Talk on Android
                  <br />
                  With Your Mac Mic.
                </h1>

                <p className="hero-lead">
                  Two-way cellular call audio through your MacBook’s microphone and speakers over Bluetooth HFP, with CoreAudio echo cancellation, PBAP contacts sync, and optional Siri dialing — no Android app, Wi-Fi, or cloud account required.
                </p>

                <ul className="req-line hero-reqs" aria-label="System requirements and trade-offs">
                  {HERO_REQUIREMENTS.map((req) => (
                    <li key={req.label}>{req.label}</li>
                  ))}
                </ul>

                <div className="hero-brew-bar" aria-label="Quick Homebrew install">
                  <code>{brewCmd}</code>
                  <CopyButton text={brewCmd} ariaLabel="Copy Homebrew install command" />
                </div>

                <div className="footer-buttons hero-actions">
                  <button type="button" className="btn-primary" onClick={() => scrollToSection('install')}>
                    <Download size={14} aria-hidden="true" />
                    <span>Install for Mac</span>
                  </button>
                  <button type="button" className="btn-outline" onClick={() => scrollToSection('compare')}>
                    Compare
                  </button>
                  <a className="btn-outline" href={REPO_URL} target="_blank" rel="noreferrer">
                    <span>GitHub</span>
                    <ArrowUpRight size={14} aria-hidden="true" />
                  </a>
                </div>
              </motion.div>

              <motion.div
                className="hero-showcase"
                initial={{ y: 18, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                transition={{ duration: 0.75, delay: 0.12, ease: EASE }}
              >
                <div className="hero-media-frame">
                  <video
                    key={activeHeroDemo.id}
                    src={activeHeroDemo.src}
                    poster={activeHeroDemo.poster}
                    autoPlay={!prefersReducedMotion}
                    muted
                    loop
                    playsInline
                    controls
                    preload="metadata"
                    aria-label={`Phone Headset ${activeHeroDemo.label} demo: ${activeHeroDemo.caption}`}
                  />
                </div>

                <div className="hero-demo-bar">
                  <div className="hero-demo-tabs" role="tablist" aria-label="Switch demo scenes">
                    {HERO_DEMOS.map((demo) => (
                      <button
                        key={demo.id}
                        type="button"
                        role="tab"
                        aria-selected={heroDemoId === demo.id}
                        className={`hero-demo-tab ${heroDemoId === demo.id ? 'is-active' : ''}`}
                        onClick={() => setHeroDemoId(demo.id)}
                      >
                        {demo.label}
                      </button>
                    ))}
                  </div>
                  <p className="hero-demo-caption">
                    {activeHeroDemo.caption} <span>Interface demo ({latest.tag}) from compiled macOS SwiftUI views.</span>
                  </p>
                </div>
              </motion.div>
            </div>
          </header>

          <main id="main-content">
            {/* === SECTION 1: QUICK HEADS-UP (ABOVE DOWNLOAD) + EASY INSTALL & 3-STEP SETUP === */}
            <section className="section section-tinted" id="install" aria-labelledby="install-heading">
              <div className="section-inner">
                <div className="section-header-split">
                  <div>
                    <div className="section-kicker">Install · {latest.tag}</div>
                    <h2 className="section-title" id="install-heading">Install in under a minute.</h2>
                  </div>
                  <div className="seg-tabs" role="tablist" aria-label="Installation methods">
                    <button
                      type="button"
                      role="tab"
                      aria-selected={installTab === 'brew'}
                      className={`seg-tab ${installTab === 'brew' ? 'is-active' : ''}`}
                      onClick={() => setInstallTab('brew')}
                    >
                      Homebrew
                    </button>
                    <button
                      type="button"
                      role="tab"
                      aria-selected={installTab === 'dmg'}
                      className={`seg-tab ${installTab === 'dmg' ? 'is-active' : ''}`}
                      onClick={() => setInstallTab('dmg')}
                    >
                      DMG
                    </button>
                    <button
                      type="button"
                      role="tab"
                      aria-selected={installTab === 'script'}
                      className={`seg-tab ${installTab === 'script' ? 'is-active' : ''}`}
                      onClick={() => setInstallTab('script')}
                    >
                      1-Line Install
                    </button>
                    <button
                      type="button"
                      role="tab"
                      aria-selected={installTab === 'source'}
                      className={`seg-tab ${installTab === 'source' ? 'is-active' : ''}`}
                      onClick={() => setInstallTab('source')}
                    >
                      Source
                    </button>
                  </div>
                </div>

                {/* Compact, calm "Before you install" note strictly ABOVE the download button */}
                <div className="before-strip" id="before-install" role="region" aria-label="Before you install">
                  <div className="before-strip-top">
                    <p>
                      <strong>Before you install:</strong> Built for <strong>Apple Silicon Macs</strong> (macOS 13+). Headset Mode temporarily pauses other Mac Bluetooth devices (AirPods, Bluetooth mouse) and restores Bluetooth when you disconnect or quit. Builds are ad-hoc signed (right-click &rarr; Open once) and not for emergency calls.
                    </p>
                    <button
                      type="button"
                      className="text-toggle-btn"
                      aria-expanded={showFullNotices}
                      onClick={() => setShowFullNotices((v) => !v)}
                    >
                      <span>{showFullNotices ? 'Hide details' : 'Full notices'}</span>
                      <ChevronDown size={14} aria-hidden="true" className={`faq-chevron ${showFullNotices ? 'is-open' : ''}`} />
                    </button>
                  </div>

                  {showFullNotices && (
                    <dl className="editorial-list" style={{ marginTop: '14px' }}>
                      {BEFORE_YOU_INSTALL.map((item, idx) => (
                        <div className="editorial-row" key={item.title}>
                          <dt>
                            <span className="row-index">0{idx + 1}</span>
                            <span>{item.title}</span>
                          </dt>
                          <dd>{item.body}</dd>
                        </div>
                      ))}
                    </dl>
                  )}
                </div>

                {installTab === 'brew' && (
                  <div className="install-panel" role="tabpanel">
                    <h3>Recommended: Homebrew Cask</h3>
                    <p className="panel-body">
                      Installs <code>PhoneHeadset.app</code> ({latest.tag}) into <code>/Applications</code> with SHA-256 verification and easy upgrades via <code>brew upgrade --cask igotlinux/tap/phoneheadset</code>.{' '}
                      <a
                        className="inline-link"
                        href="https://github.com/igotlinux/homebrew-tap/blob/main/Casks/phoneheadset.rb"
                        target="_blank"
                        rel="noreferrer"
                      >
                        Inspect cask formula
                      </a>
                    </p>
                    <div className="code-bar">
                      <code>{brewCmd}</code>
                      <CopyButton text={brewCmd} ariaLabel="Copy Homebrew install command" />
                    </div>
                  </div>
                )}

                {installTab === 'dmg' && (
                  <div className="install-panel" role="tabpanel">
                    <div className="install-primary-top">
                      <div>
                        <h3>{latest.dmgName || `PhoneHeadset-${latest.version}-macOS.dmg`}</h3>
                        <p className="install-meta">
                          {latest.tag} · {formatReleaseDate(latest.publishedAt)}
                          {latest.dmgSize ? ` · ${formatMB(latest.dmgSize)}` : ''} · Native Apple Silicon · Drag to Applications, then right-click &rarr; Open once
                        </p>
                      </div>
                      <a className="btn-primary" href={latest.dmgUrl}>
                        <Download size={14} aria-hidden="true" />
                        <span>Download DMG</span>
                      </a>
                    </div>

                    <div className="checksum-disclosure">
                      <button
                        type="button"
                        className="text-toggle-btn"
                        aria-expanded={showChecksum}
                        onClick={() => setShowChecksum((v) => !v)}
                      >
                        <ShieldCheck size={14} aria-hidden="true" />
                        <span>{showChecksum ? 'Hide SHA-256 checksum' : 'Verify SHA-256 checksum'}</span>
                        <ChevronDown size={14} aria-hidden="true" className={`faq-chevron ${showChecksum ? 'is-open' : ''}`} />
                      </button>

                      {showChecksum && (
                        <div className="checksum-block" style={{ marginTop: '12px' }}>
                          <div className="checksum-row">
                            <div className="checksum-head">
                              <span className="checksum-label">SHA-256</span>
                              <CopyButton text={latest.dmgSha256 || ''} ariaLabel="Copy DMG SHA-256 checksum" />
                            </div>
                            <code className="checksum-code">{latest.dmgSha256 || 'See checksums.txt in GitHub Releases'}</code>
                          </div>
                          <div className="checksum-row">
                            <div className="checksum-head">
                              <span className="checksum-label">Verify</span>
                              <CopyButton text={verifyCmd} ariaLabel="Copy shasum verification command" />
                            </div>
                            <code className="checksum-code">{verifyCmd}</code>
                          </div>
                        </div>
                      )}
                    </div>
                  </div>
                )}

                {installTab === 'script' && (
                  <div className="install-panel" role="tabpanel">
                    <h3>Fastest setup: 1-line Terminal installer</h3>
                    <p className="panel-body">
                      Downloads the latest release, verifies its SHA-256 checksum, installs to <code>/Applications</code>, clears Gatekeeper quarantine, launches Phone Headset, and optionally adds the Siri Shortcut.{' '}
                      <a className="inline-link" href={INSTALL_SCRIPT_SRC_URL} target="_blank" rel="noreferrer">
                        Inspect install.sh source
                      </a>
                    </p>
                    <div className="code-bar">
                      <code>{curlCmd}</code>
                      <CopyButton text={curlCmd} ariaLabel="Copy optional one-line install script command" />
                    </div>
                  </div>
                )}

                {installTab === 'source' && (
                  <div className="install-panel" role="tabpanel">
                    <h3>Build locally from source</h3>
                    <p className="panel-body">
                      Requires Xcode Command Line Tools (<code>xcode-select --install</code>) and <code>cmake</code>. Compiles Swift directly with <code>swiftc</code> and builds the bundled BTstack helper.
                    </p>
                    <div className="code-bar">
                      <code>{buildCmd}</code>
                      <CopyButton text={buildCmd} ariaLabel="Copy build from source command" />
                    </div>
                  </div>
                )}

                {/* Crisp 3-step setup guide */}
                <ol className="setup-steps-row setup-steps-3">
                  <li>
                    <span className="step-num">1</span>
                    <div>
                      <strong>Open &amp; click Connect</strong>
                      <p>Allow Microphone &amp; Bluetooth permissions, then click Connect in your Mac’s menu bar.</p>
                    </div>
                  </li>
                  <li>
                    <span className="step-num">2</span>
                    <div>
                      <strong>Pair on Android</strong>
                      <p>Tap <strong>PhoneHeadset</strong> in Android Bluetooth settings, confirm the 6-digit code, and allow Contact sharing.</p>
                    </div>
                  </li>
                  <li>
                    <span className="step-num">3</span>
                    <div>
                      <strong>Call from your Mac</strong>
                      <p>
                        Dial from Contacts or Keypad—or add{' '}
                        <a className="inline-link" href="./Call-on-Phone.shortcut" download="Call on Phone.shortcut">
                          Call-on-Phone.shortcut
                        </a>{' '}
                        for &ldquo;Hey Siri&rdquo; dialing.
                      </p>
                    </div>
                  </li>
                </ol>
              </div>
            </section>

            {/* === SECTION 2: INTERFACE SCREENSHOTS === */}
            <section className="section" id="screenshots" aria-labelledby="screenshots-heading">
              <div className="section-inner">
                <div className="section-header-split">
                  <div>
                    <div className="section-kicker">Interface · {latest.tag}</div>
                    <h2 className="section-title" id="screenshots-heading">Clean native macOS interface.</h2>
                  </div>
                  <p className="section-desc">
                    Bluetooth HFP call audio with CoreAudio echo cancellation, PBAP contacts &amp; recents, floating call banners, away-timeout Bluetooth restore, and keypad DTMF — no Android app required.
                  </p>
                </div>

                <div className="shots-grid">
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/contacts-400.webp 400w, ./screenshots/contacts.webp 768w"
                        sizes="(max-width: 767px) 92vw, 31vw"
                      />
                      <img
                        src="./screenshots/contacts.png"
                        alt="Phone Headset Contacts tab showing a searchable list of Bluetooth-synced contacts with one-click call buttons"
                        width="768"
                        height="1080"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Contacts</strong> — Searchable PBAP directory</figcaption>
                  </figure>
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/keypad-400.webp 400w, ./screenshots/keypad.webp 768w"
                        sizes="(max-width: 767px) 92vw, 31vw"
                      />
                      <img
                        src="./screenshots/keypad.png"
                        alt="Phone Headset Keypad tab showing number entry with clipboard paste button, contact match, and 0 through 9 dial tiles"
                        width="768"
                        height="1080"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Keypad</strong> — Paste numbers &amp; send DTMF</figcaption>
                  </figure>
                  <figure className="shot-card">
                    <picture>
                      <source
                        type="image/webp"
                        srcSet="./screenshots/bluetooth-400.webp 400w, ./screenshots/bluetooth.webp 768w"
                        sizes="(max-width: 767px) 92vw, 31vw"
                      />
                      <img
                        src="./screenshots/bluetooth.png"
                        alt="Phone Headset Settings tab showing Bluetooth Headset toggle, paired phone status, Pair New, Sync Contacts, ringtone picker, and Siri setup"
                        width="768"
                        height="1080"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Settings</strong> — Pairing, sync, ringtones &amp; Siri</figcaption>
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
                        width="766"
                        height="178"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Incoming Call HUD</strong> — Answer, decline, or dock</figcaption>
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
                        width="766"
                        height="178"
                        loading="lazy"
                        decoding="async"
                      />
                    </picture>
                    <figcaption className="shot-label"><strong>Active Call HUD</strong> — Live duration &amp; hang up</figcaption>
                  </figure>
                </div>
              </div>
            </section>

            {/* === SECTION 3: HOW IT COMPARES (comparison.json) === */}
            <ComparisonSection />

            {/* === SECTION 4: TESTED DEVICES & KNOWN LIMITATIONS === */}
            <section className="section section-tinted" id="tested" aria-labelledby="tested-heading">
              <div className="section-inner">
                <div className="section-header-split">
                  <div>
                    <div className="section-kicker">Compatibility</div>
                    <h2 className="section-title" id="tested-heading">Tested devices.</h2>
                  </div>
                  <p className="section-desc">
                    Wideband speech (mSBC 16 kHz) is used when the phone supports it; otherwise calls negotiate CVSD 8 kHz. Help expand verified device coverage.
                  </p>
                </div>

                <div className="compare-wrap" tabIndex={0} role="region" aria-label="Tested devices compatibility table">
                  <table className="compare-table">
                    <thead>
                      <tr>
                        <th scope="col">Phone Model</th>
                        <th scope="col">Android</th>
                        <th scope="col">macOS</th>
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

            {/* === SECTION 5: TRUST CENTER (TABBED) + FAQ === */}
            <section className="section" id="trust" aria-labelledby="trust-heading">
              <div className="section-inner">
                <div className="section-header-split">
                  <div>
                    <div className="section-kicker">Transparency</div>
                    <h2 className="section-title" id="trust-heading">Security, privacy &amp; details.</h2>
                  </div>
                  <div className="seg-tabs" role="tablist" aria-label="Security, permissions, privacy, limitations, uninstall, and technical details">
                    {[
                      { id: 'security', label: 'Security' },
                      { id: 'permissions', label: 'Permissions' },
                      { id: 'privacy', label: 'Privacy' },
                      { id: 'limitations', label: 'Limits' },
                      { id: 'uninstall', label: 'Uninstall' },
                      { id: 'architecture', label: 'Internals' },
                    ].map((t) => (
                      <button
                        key={t.id}
                        type="button"
                        role="tab"
                        aria-selected={trustTab === t.id}
                        className={`seg-tab ${trustTab === t.id ? 'is-active' : ''}`}
                        onClick={() => setTrustTab(t.id)}
                      >
                        {t.label}
                      </button>
                    ))}
                  </div>
                </div>

                {trustTab === 'security' && (
                  <div className="trust-panel" id="security" role="tabpanel">
                    <p className="panel-lead">
                      Phone Headset is an independent open-source project and has <strong>not been independently audited</strong>.
                    </p>
                    <div className="two-col-editorial">
                      <div>
                        <h3 className="col-eyebrow">What pairing is designed to do</h3>
                        <ul className="clean-bullet-list">
                          <li>Uses Bluetooth SSP 6-digit numeric comparison so you confirm matching codes on both screens before bonding.</li>
                          <li>Stays non-discoverable after pairing unless you manually open a timed pairing window (Pair New).</li>
                          <li>Rejects legacy weak PIN-code pairing requests.</li>
                          <li>Publishes SHA-256 checksums for every release DMG.</li>
                        </ul>
                      </div>
                      <div>
                        <h3 className="col-eyebrow">What it does not guarantee</h3>
                        <ul className="clean-bullet-list">
                          <li>Not independently security-audited.</li>
                          <li>Ad-hoc signed, not Apple-notarized (no Apple malware scan or Developer ID signature).</li>
                          <li>Relies on undocumented macOS Skywalk interfaces and bundled C code (BTstack).</li>
                          <li>Local caches sit in user Library folders protected by macOS account permissions / FileVault rather than a separate app passphrase.</li>
                        </ul>
                      </div>
                    </div>
                    <div className="trust-footer-link">
                      <a className="btn-outline btn-sm" href={SECURITY_URL} target="_blank" rel="noreferrer">
                        <span>Read SECURITY.md &amp; Private Reporting</span>
                        <ArrowUpRight size={13} aria-hidden="true" />
                      </a>
                    </div>
                  </div>
                )}

                {trustTab === 'permissions' && (
                  <div className="trust-panel" id="permissions" role="tabpanel">
                    <dl className="editorial-list">
                      {PERMISSIONS_ITEMS.map((item) => (
                        <div className="editorial-row" key={item.name}>
                          <dt>{item.name}</dt>
                          <dd>{item.why}</dd>
                        </div>
                      ))}
                    </dl>
                  </div>
                )}

                {trustTab === 'privacy' && (
                  <div className="trust-panel" id="privacy" role="tabpanel">
                    <dl className="editorial-list">
                      {PRIVACY_ITEMS.map((item) => (
                        <div className="editorial-row" key={item.title}>
                          <dt>{item.title}</dt>
                          <dd>{item.body}</dd>
                        </div>
                      ))}
                    </dl>
                  </div>
                )}

                {trustTab === 'limitations' && (
                  <div className="trust-panel" id="limitations" role="tabpanel">
                    <dl className="editorial-list">
                      {KNOWN_LIMITATIONS.map((lim) => (
                        <div className="editorial-row" key={lim.title}>
                          <dt>{lim.title}</dt>
                          <dd>{lim.body}</dd>
                        </div>
                      ))}
                    </dl>
                  </div>
                )}

                {trustTab === 'uninstall' && (
                  <div className="trust-panel" id="uninstall" role="tabpanel">
                    <ol className="numbered-list">
                      {UNINSTALL_STEPS.map((step) => (
                        <li key={step}>{step}</li>
                      ))}
                    </ol>
                    <div className="code-bar" style={{ marginTop: '18px' }}>
                      <code>{cleanupCmd}</code>
                      <CopyButton text={cleanupCmd} ariaLabel="Copy cleanup command for logs and cached files" />
                    </div>
                  </div>
                )}

                {trustTab === 'architecture' && (
                  <div className="trust-panel" id="technical" role="tabpanel">
                    <dl className="editorial-list">
                      <div className="editorial-row">
                        <dt>Skywalk HCI Transport</dt>
                        <dd>
                          Resolves <code>hci</code>, <code>acl</code>, and <code>sco</code> <code>IOSkywalkNexusUUID</code> channels under <code>AppleConvergedIPCRTIInterface</code> via IOKit + <code>os_channel_*</code> once macOS Bluetooth pauses, using RX-paced SCO flow control.
                        </dd>
                      </div>
                      <div className="editorial-row">
                        <dt>HFP + CoreAudio AEC</dt>
                        <dd>
                          Bundles BlueKitchen BTstack (personal / non-commercial license; see Licensing page) implementing HFP 1.7 (mSBC 16 kHz wideband / CVSD 8 kHz), bridged to CoreAudio <code>VoiceProcessingIO</code> for acoustic echo cancellation.
                        </dd>
                      </div>
                      <div className="editorial-row">
                        <dt>PBAP Contacts &amp; Recents</dt>
                        <dd>
                          Pulls <code>telecom/pb.vcf</code> and <code>telecom/cch.vcf</code> over GOEP L2CAP ERTM (RFCOMM fallback) and parses vCard 2.1/3.0 locally in Swift.
                        </dd>
                      </div>
                      <div className="editorial-row">
                        <dt>Siri Shortcut CLI &amp; URL Scheme</dt>
                        <dd>
                          Exposes <code>PhoneHeadset --match &quot;Name&quot;</code> for phonetic cache lookup plus <code>phoneheadset://call?q=Name&amp;exact=1</code>, <code>phoneheadset://answer</code>, and <code>phoneheadset://hangup</code>.
                        </dd>
                      </div>
                    </dl>
                  </div>
                )}
              </div>
            </section>

            {/* === FAQ === */}
            <section className="section section-tinted" id="faq" aria-labelledby="faq-heading">
              <div className="section-inner">
                <div className="section-kicker">Questions</div>
                <h2 className="section-title" id="faq-heading">Frequently asked questions.</h2>

                <div className="faq-accordion">
                  {FAQ_ITEMS.map((item, idx) => {
                    const isOpen = openFaq === idx;
                    return (
                      <div className="faq-item" key={item.q}>
                        <button
                          type="button"
                          className="faq-trigger"
                          aria-expanded={isOpen}
                          onClick={() => setOpenFaq(isOpen ? -1 : idx)}
                        >
                          <span>{item.q}</span>
                          <ChevronDown
                            size={16}
                            aria-hidden="true"
                            className={`faq-chevron ${isOpen ? 'is-open' : ''}`}
                          />
                        </button>
                        {isOpen && (
                          <div className="faq-answer">
                            <p>{item.a}</p>
                          </div>
                        )}
                      </div>
                    );
                  })}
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
