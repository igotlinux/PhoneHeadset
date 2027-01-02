// Usage:
//   node tools/teasers/teasers.mjs             # record all scenes
//   node tools/teasers/teasers.mjs hero        # record selected scenes
import { spawn, spawnSync } from "node:child_process";
import { mkdirSync, rmSync, statSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = fileURLToPath(new URL(".", import.meta.url));
const ROOT = join(HERE, "..", "..");
const MEDIA = join(ROOT, "media");
const OUT = join(HERE, "out");
const FFMPEG = process.env.FFMPEG || "ffmpeg";

const SCENES = {
  hero: { poster: 5.2, gifw: 900, fps: 15, colors: 160, max: 14 },
  dialer: { poster: 5.2, gifw: 880, fps: 15, colors: 160, max: 13 },
  settings: { poster: 3.6, gifw: 880, fps: 15, colors: 160, max: 11 },
};

const wanted = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(SCENES);
for (const s of wanted) {
  if (!SCENES[s]) throw new Error(`unknown scene "${s}" (${Object.keys(SCENES).join(", ")})`);
}

const run = (cmd, args, opts = {}) => {
  const r = spawnSync(cmd, args, { stdio: "inherit", ...opts });
  if (r.status !== 0) throw new Error(`${cmd} failed`);
};
const ff = (args, cwd) => run(FFMPEG, ["-hide_banner", "-loglevel", "error", "-y", ...args], { cwd });
const fmtSize = (p) => `${(statSync(p).size / 1024).toFixed(0)} KB`;

mkdirSync(MEDIA, { recursive: true });
mkdirSync(OUT, { recursive: true });

const server = spawn(process.execPath, [join(HERE, "serve.mjs")], { stdio: "ignore" });
await new Promise((r) => setTimeout(r, 700));

try {
  for (const scene of wanted) {
    const c = SCENES[scene];
    const frames = join(OUT, "frames", scene);
    rmSync(frames, { recursive: true, force: true });
    console.log(`\n● recording ${scene}`);
    run(process.execPath, [join(HERE, "record.mjs"), scene, frames, String(c.max ?? 16), "4"]);
    run(process.execPath, [join(HERE, "retime.mjs"), frames]);

    const mp4 = join(MEDIA, `${scene}.mp4`);
    const gif = join(MEDIA, `${scene}.gif`);
    const poster = join(MEDIA, `${scene}-poster.png`);
    const sheet = join(OUT, `${scene}-sheet.jpg`);

    // 1. Web-ready 30 FPS H.264 MP4 (1280x800 super-sampled from 1600x1000)
    ff([
      "-f", "concat", "-safe", "0", "-i", "concat.txt",
      "-vf", "fps=30,scale=1280:-2:flags=lanczos,format=yuv420p",
      "-c:v", "libx264", "-preset", "slow", "-crf", "20",
      "-movflags", "+faststart", "-an", mp4,
    ], frames);

    // 2. High-quality 2-pass palette GIF
    ff([
      "-f", "concat", "-safe", "0", "-i", "concat.txt",
      "-vf", `fps=${c.fps},scale=${c.gifw}:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff:max_colors=${c.colors ?? 160}[p];[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle`,
      gif,
    ], frames);

    // 3. Poster PNG
    ff(["-ss", String(c.poster), "-i", mp4, "-frames:v", "1", poster]);

    // 4. 4x4 Contact sheet for visual QA
    ff([
      "-f", "concat", "-safe", "0", "-i", "concat.txt",
      "-vf", "fps=1.1,scale=480:-1,tile=4x4", "-frames:v", "1", sheet,
    ], frames);

    console.log(
      `✓ ${scene}: media/${scene}.mp4 (${fmtSize(mp4)}), .gif (${fmtSize(gif)}), -poster.png (${fmtSize(poster)}) | QA: tools/teasers/out/${scene}-sheet.jpg`,
    );
  }
} finally {
  server.kill();
}
