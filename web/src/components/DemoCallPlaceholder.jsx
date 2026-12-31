import React from 'react';
import { Play } from 'lucide-react';

/**
 * Renders the app walkthrough video when `src` is provided (lazy-loaded with poster),
 * or falls back cleanly to a minimal placeholder.
 */
export default function DemoCallPlaceholder({
  src = null,
  poster = null,
  caption = 'Interface walkthrough captured from Phone Headset on macOS. An unedited live microphone call recording will be added once captured.',
}) {
  if (src) {
    return (
      <figure className="demo-media-frame">
        <video
          src={src}
          poster={poster || undefined}
          controls
          playsInline
          preload="none"
          aria-label="Phone Headset macOS interface walkthrough showing Bluetooth pairing, PBAP contacts, incoming call HUD, active call HUD, and keypad"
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
