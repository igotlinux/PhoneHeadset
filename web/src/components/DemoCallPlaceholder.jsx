import React from 'react';
import { Play } from 'lucide-react';

/**
 * Renders the app walkthrough video when `src` is provided (lazy-loaded with poster),
 * or falls back cleanly to a minimal placeholder.
 */
export default function DemoCallPlaceholder({
  src = null,
  poster = null,
  caption = 'Interface demo showing Phone Headset v2.0.4 on macOS. An unedited live-camera call recording will be added once captured.',
}) {
  const prefersReducedMotion =
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  if (src) {
    return (
      <figure className="demo-media-frame">
        <video
          src={src}
          poster={poster || undefined}
          controls
          autoPlay={!prefersReducedMotion}
          muted
          loop
          playsInline
          preload="metadata"
          aria-label="Phone Headset v2.0.4 product demo showing an incoming Android call answered on macOS with two-way Mac mic and speaker audio over Bluetooth HFP"
        />
        {caption && <figcaption className="demo-caption">{caption}</figcaption>}
      </figure>
    );
  }

  return (
    <div className="demo-placeholder" role="region" aria-label="Demo video placeholder">
      <div className="demo-placeholder-icon" aria-hidden="true">
        <Play size={20} />
      </div>
      <div className="demo-placeholder-badge">Recording pending</div>
      <h3>App demo video</h3>
      <p>
        Walkthrough showing incoming Android call controls, Bluetooth PBAP contact sync, and Mac microphone routing.
      </p>
    </div>
  );
}
