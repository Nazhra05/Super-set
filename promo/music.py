"""Synthesize the soundtrack + SFX for super-set-ad.html (numpy only).

Timings mirror the timeline in super-set-ad.html. Output: out/soundtrack.wav (48 kHz stereo).
"""
import os, wave
import numpy as np

SR = 48000
DUR = 38.0
N = int(SR * DUR)
rng = np.random.default_rng(7)
L = np.zeros(N); R = np.zeros(N)

def idx(t): return int(round(t * SR))

def add(sig, t, gain=1.0, pan=0.0):
    i = idx(t)
    if i >= N: return
    sig = sig[: N - i]
    lg, rg = np.sqrt((1 - pan) / 2) * 1.414, np.sqrt((1 + pan) / 2) * 1.414
    L[i:i + len(sig)] += sig * gain * lg
    R[i:i + len(sig)] += sig * gain * rg

def fft_filter(x, lo=None, hi=None):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); m = np.ones_like(f)
    if lo: m *= 1 / (1 + (lo / np.maximum(f, 1)) ** 4)
    if hi: m *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * m, len(x))

def env(n, a, d_tau):
    t = np.arange(n) / SR
    return np.minimum(t / max(a, 1e-4), 1) * np.exp(-t / d_tau)

def mtof(m): return 440 * 2 ** ((m - 69) / 12)

# ---------------- music ----------------
BPM = 120; BEAT = 60 / BPM
DROP = 8.6          # beat grid starts at the logo reveal
BEAT_END = 35.85    # beat stops for the end card
# chord progression (Am - F - C - G), 4 beats each, aligned to the drop grid
CHORDS = [[57, 60, 64, 69], [53, 57, 60, 65], [55, 60, 64, 67], [55, 59, 62, 67]]
ROOTS = [45, 41, 48, 43]

def chord_at(t):
    k = int(np.floor((t - DROP) / (4 * BEAT))) % 4
    return k

def pad_note(freq, dur, bright=1.0):
    n = int(dur * SR); t = np.arange(n) / SR
    s = np.zeros(n)
    for h, a in [(1, 1), (2, .35 * bright), (3, .18 * bright), (4, .08 * bright)]:
        for det in (-0.12, 0.12):
            s += a * np.sin(2 * np.pi * freq * h * (1 + det / 100 * h) * t + rng.uniform(0, 6.28))
    e = np.minimum(t / 0.5, 1) * np.minimum((dur - t) / 0.6, 1)
    return s * np.clip(e, 0, 1) / 6

# pad: starts at 0, chord changes every 2 s, aligned to the drop grid (grid extends backwards)
pad_L = np.zeros(N); pad_R = np.zeros(N)
t0 = DROP - 4 * 4 * BEAT * 2  # extend grid backwards
c = 0; t = t0
while t < DUR:
    k = int(round((t - DROP) / (4 * BEAT))) % 4
    start = max(t, 0); end = min(t + 4 * BEAT + 0.6, DUR)
    if end > 0 and end - start > 0.3:
        bright = 0.5 if start < DROP else 1.0
        for j, m in enumerate(CHORDS[k]):
            s = pad_note(mtof(m), end - start, bright)
            i = idx(start); s = s[: N - i]
            pan = (j - 1.5) * 0.35
            pad_L[i:i + len(s)] += s * (1 - pan) * 0.5
            pad_R[i:i + len(s)] += s * (1 + pan) * 0.5
    t += 4 * BEAT
pad_L = fft_filter(pad_L, hi=2600); pad_R = fft_filter(pad_R, hi=2600)

# sidechain envelope from kicks
duck = np.ones(N)
kick_times = [DROP + i * BEAT for i in range(int((BEAT_END - DROP) / BEAT) + 1) if DROP + i * BEAT < BEAT_END]
for kt in kick_times:
    i = idx(kt); n = idx(0.32)
    tt = np.arange(n) / SR
    d = 1 - 0.55 * np.exp(-tt / 0.09)
    duck[i:i + n] = np.minimum(duck[i:i + n], d[: N - i])
# pad volume automation: quiet intro, tense dip during the "problem" scene, full after the drop
tt = np.arange(N) / SR
pad_gain = np.interp(tt, [0, 1, 4.2, 7.6, 8.55, 8.6, 35.8, 38], [0, .45, .35, .25, .1, .7, .7, 0])
L += pad_L * pad_gain * duck; R += pad_R * pad_gain * duck

# kick
def kick():
    n = idx(0.35); t = np.arange(n) / SR
    f = 45 + 110 * np.exp(-t / 0.035)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t / 0.13) + 0.15 * rng.standard_normal(n) * np.exp(-t / 0.004)
K = kick()
for kt in kick_times: add(K, kt, 0.85)

# hats (offbeats) & clap (beats 2 and 4 after the platforms scene)
hat_src = fft_filter(rng.standard_normal(idx(0.08)), lo=7000)
H = hat_src * env(len(hat_src), 0.001, 0.018)
clap_src = fft_filter(rng.standard_normal(idx(0.25)), lo=900, hi=6000)
C = clap_src * env(len(clap_src), 0.002, 0.06)
for i, kt in enumerate(kick_times):
    add(H, kt + BEAT / 2, 0.22, pan=0.3 if i % 2 else -0.3)
    if kt >= 12.4 and i % 2 == 1: add(C, kt, 0.35)

# bass: root eighth notes after the drop
def bass_note(freq, dur):
    n = idx(dur); t = np.arange(n) / SR
    s = np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(2 * np.pi * freq * 2 * t)
    return s * np.minimum(t / 0.01, 1) * np.exp(-t / 0.18)
for i in range(int((BEAT_END - DROP) / (BEAT / 2))):
    bt = DROP + i * BEAT / 2
    if bt >= BEAT_END: break
    k = chord_at(bt + 1e-3)
    add(bass_note(mtof(ROOTS[k] - 12 + (12 if i % 4 == 3 else 0)), BEAT / 2), bt, 0.35)

# low drone under the problem scene
n = idx(4.6); t = np.arange(n) / SR
drone = (np.sin(2 * np.pi * 55 * t) + 0.5 * np.sin(2 * np.pi * 55.7 * t) + 0.3 * np.sin(2 * np.pi * 82.4 * t))
drone *= np.minimum(t / 1.0, 1) * np.minimum((4.6 - t) / 0.4, 1)
add(drone, 4.0, 0.22)

# ---------------- SFX ----------------
def whoosh(dur=0.7, up=True):
    n = idx(dur); t = np.arange(n) / SR
    lowb = fft_filter(rng.standard_normal(n), lo=200, hi=1200)
    highb = fft_filter(rng.standard_normal(n), lo=1500, hi=9000)
    k = t / dur if up else 1 - t / dur
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 2
    return (lowb * (1 - k) + highb * k * 0.6) * e

for st in [4.2, 12.4, 16.4, 21.0, 25.2, 29.6, 33.0]:
    add(whoosh(0.7), st - 0.35, 0.32, pan=rng.uniform(-.4, .4))

# riser into the drop
n = idx(1.1); t = np.arange(n) / SR
riser = np.concatenate([fft_filter(rng.standard_normal(idx(0.1)), lo=300 + 7000 * (i / 11) ** 2, hi=1200 + 9000 * (i / 11) ** 2) for i in range(11)])[:n]
riser *= (t / 1.1) ** 2
add(riser, 7.5, 0.45)

# impact at the logo
def impact():
    n = idx(1.6); t = np.arange(n) / SR
    f = 38 + 90 * np.exp(-t / 0.06)
    boom = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.45)
    noise = fft_filter(rng.standard_normal(n), hi=3000) * np.exp(-t / 0.12)
    return boom + 0.35 * noise
add(impact(), DROP, 0.9)

# thuds for the three problem words
def thud():
    n = idx(0.5); t = np.arange(n) / SR
    f = 50 + 70 * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.16) + 0.25 * fft_filter(rng.standard_normal(n), lo=1000, hi=5000) * np.exp(-t / 0.02)
for st in [4.45, 5.25, 6.05]: add(thud(), st + 0.08, 0.7)

# error buzz on the strike-through
n = idx(0.32); t = np.arange(n) / SR
buzz = np.sign(np.sin(2 * np.pi * 110 * t)) * 0.4 + np.sign(np.sin(2 * np.pi * 116.5 * t)) * 0.4
buzz = fft_filter(buzz, hi=1800) * np.minimum(t / 0.005, 1) * np.exp(-t / 0.12)
add(buzz, 2.55, 0.35)

# typing clicks (same schedule as the typed lines)
def click():
    n = idx(0.025); t = np.arange(n) / SR
    return fft_filter(rng.standard_normal(n), lo=1800, hi=8000) * np.exp(-t / 0.004)
for start, chars, cps in [(0.55, 17, 19), (1.75, 22, 34), (3.1, 19, 24), (33.35, 49, 46), (34.55, 52, 48)]:
    for c_ in range(chars):
        add(click(), start + c_ / cps + rng.uniform(0, 0.008), rng.uniform(0.18, 0.3), pan=rng.uniform(-.2, .2))

# chimes for checks / nodes
def bell(m, dur=1.2):
    n = idx(dur); t = np.arange(n) / SR; f = mtof(m)
    s = np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 2.01 * t) * np.exp(-t / 0.2) + 0.2 * np.sin(2 * np.pi * f * 3.02 * t) * np.exp(-t / 0.08)
    return s * np.minimum(t / 0.003, 1) * np.exp(-t / 0.35)
PENT = [81, 84, 86, 88, 91, 93, 96]
chimes = [(13.55, 0), (13.77, 1), (13.99, 2),
          (17.15, 0), (17.95, 1), (18.75, 2), (19.55, 3),
          *[(22.1 + 0.5 * i, i) for i in range(5)],
          (24.25, 5), (27.4, 2), (27.85, 4), (30.1, 1), (30.35, 3), (35.75, 4)]
for ct, k in chimes: add(bell(PENT[k]), ct, 0.13, pan=rng.uniform(-.5, .5))

# end card: final chord + soft impact
end_n = idx(DUR - 35.9); t = np.arange(end_n) / SR
for j, m in enumerate([45, 57, 64, 69, 71, 76]):
    s = sum(a * np.sin(2 * np.pi * mtof(m) * h * t) for h, a in [(1, 1), (2, .3), (3, .1)])
    add(s * np.minimum(t / 0.02, 1) * np.exp(-t / 1.6) * 0.09, 35.9, pan=(j - 2.5) * .25)
add(impact(), 35.9, 0.55)

# ---------------- master ----------------
mix = np.stack([L, R], 1)
mix = fft_filter(mix[:, 0], lo=25)[:, None] * [1, 0] + fft_filter(mix[:, 1], lo=25)[:, None] * [0, 1]
fade = np.interp(np.arange(N) / SR, [0, 0.05, 37.2, 38], [0, 1, 1, 0])
mix *= fade[:, None]
mix = np.tanh(mix / np.max(np.abs(mix)) * 1.6) / np.tanh(1.6) * 0.89  # soft clip + peak ~ -1 dBFS
out = os.path.join(os.path.dirname(__file__), 'out', 'soundtrack.wav')
os.makedirs(os.path.dirname(out), exist_ok=True)
with wave.open(out, 'wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((mix * 32767).astype('<i2').tobytes())
print('wrote', out)
