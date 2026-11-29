// Render super-set-ad.html to MP4, frame by frame (deterministic).
// Usage:
//   node render.js                       -> frames piped to ffmpeg, out/super-set-ad-silent.mp4
//   node render.js --stills 1.2,9.8,...  -> PNG stills in out/stills/ for checking
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const fs = require('fs');
const path = require('path');

const FPS = 30;
const W = 1920, H = 1080;
const here = __dirname;
const out = path.join(here, 'out');
fs.mkdirSync(out, { recursive: true });

(async () => {
  const args = process.argv.slice(2);
  const stillsArg = args.indexOf('--stills');
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  await page.addInitScript(() => { window.__RENDER__ = true; });
  await page.goto('file://' + path.join(here, 'super-set-ad.html'));
  await page.evaluate(() => document.fonts.ready);
  const duration = await page.evaluate(() => window.DURATION);

  if (stillsArg >= 0) {
    const times = args[stillsArg + 1].split(',').map(Number);
    fs.mkdirSync(path.join(out, 'stills'), { recursive: true });
    for (const t of times) {
      await page.evaluate(t => window.renderAt(t), t);
      await page.screenshot({ path: path.join(out, 'stills', `t${t.toFixed(2)}.png`) });
    }
    await browser.close();
    return;
  }

  const total = Math.round(duration * FPS);
  const ff = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(FPS),
    '-c:v', 'png', '-i', '-', '-c:v', 'libx264', '-preset', 'slow', '-crf', '18',
    '-pix_fmt', 'yuv420p', '-movflags', '+faststart', path.join(out, 'super-set-ad-silent.mp4')],
    { stdio: ['pipe', 'inherit', 'inherit'] });
  for (let f = 0; f < total; f++) {
    await page.evaluate(t => window.renderAt(t), f / FPS);
    const buf = await page.screenshot({ type: 'png' });
    if (!ff.stdin.write(buf)) await new Promise(r => ff.stdin.once('drain', r));
    if (f % 90 === 0) process.stdout.write(`frame ${f}/${total}\n`);
  }
  ff.stdin.end();
  await new Promise(r => ff.on('close', r));
  await browser.close();
  console.log('done', total, 'frames');
})();
