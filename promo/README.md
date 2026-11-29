# Super-set promo video

A 38-second motion-graphics ad for Super-set (1920×1080, 30 fps, H.264 + AAC).

- `super-set-ad.mp4`: the finished video.
- `super-set-ad.html`: the animation. Open it in a browser to watch a live loop; every frame is a pure function of time (`renderAt(t)`).
- `render.js`: renders the HTML frame by frame with Playwright and pipes the frames to ffmpeg.
- `music.py`: synthesizes the soundtrack and sound effects with numpy, timed to the same timeline.

## Storyboard

| Time | Scene |
|---|---|
| 0–4 s | Hook: an agent says "Done! All tests pass ✓", which gets struck through: "No command run. No proof." |
| 4–8.6 s | The problem: Guessing. Overreaching. "Done" without proof. |
| 8.6–12.5 s | Logo reveal (⊇ mark) and the tagline |
| 12.4–16.5 s | Works with Claude Code, Google Antigravity, OpenAI Codex |
| 16.4–21 s | Four habits: answers not edits, proof, checked tickets, handoff |
| 21–25.3 s | Ticket pipeline: Planner → Designer → Builder → Tester → Reviewer, plus the guard |
| 25.2–29.7 s | Rules earned from real failures (36%, 56–80%) |
| 29.6–33 s | Pick a workflow: app or content |
| 33–38 s | Install commands, then the end card with the repo URL |

## Rebuild

```bash
cd promo
node render.js                 # -> out/super-set-ad-silent.mp4 (needs playwright + ffmpeg)
python3 music.py               # -> out/soundtrack.wav (needs numpy)
ffmpeg -i out/super-set-ad-silent.mp4 -i out/soundtrack.wav -c:v copy -c:a aac -b:a 192k -shortest super-set-ad.mp4
```

To check a few frames without rendering everything: `node render.js --stills 1.5,10,20` (writes to `out/stills/`).
