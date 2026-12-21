import React from 'react';
import { Play } from 'lucide-react';

/**
 * Placeholder component for a real-call demo video or GIF.
 * When a recorded file (e.g. ./demo-call.mp4) is supplied, pass src="./demo-call.mp4" to render
 * a lazy-loaded native video player automatically.
 */
export default function DemoCallPlaceholder({ src = null, poster = null }) {
  if (src) {
    return (
      <div className="demo-media-frame">
        <video
          src={src}
          poster={poster || undefined}
          controls
          playsInline
          preload="none"
          aria-label="Recorded demonstration of answering an Android phone call using a MacBook microphone and speakers"
        />
      </div>
    );
  }

  return (
    <div className="demo-placeholder" role="region" aria-label="Real call demo video placeholder">
      <div className="demo-placeholder-icon" aria-hidden="true">
        <Play size={20} />
      </div>
      <div className="demo-placeholder-badge">Recording pending</div>
      <h3>Real call demo video / GIF</h3>
      <p>
        Placeholder awaiting an unedited side-by-side recording from the maintainer showing an incoming Android call answered on a MacBook, voice captured through the Mac microphone, and hangup.
      </p>
      <div className="demo-checklist">
        <span>1. Incoming call alert on Mac</span>
        <span>2. Answer &amp; speak into Mac mic</span>
        <span>3. Remote party hears voice &amp; End call</span>
      </div>
    </div>
  );
}
