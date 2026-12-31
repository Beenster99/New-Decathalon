#!/usr/bin/env python3
"""Makes the sounds in audio/own/ from plain arithmetic: our own work, free to share, and in git. Needs numpy and ffmpeg."""
import pathlib, subprocess, numpy as np
OUT = pathlib.Path(__file__).parent / "own"
RATE = 44100
rng = np.random.default_rng(1984)


def seconds(n): return np.arange(int(n * RATE)) / RATE
def tone(hz, long, fade): t = seconds(long); return np.sin(2 * np.pi * hz * t) * np.exp(-t / fade) * np.minimum(1, t / 0.002)


def band(noise, low, high):
    """Keeps only what lies between two pitches, with soft edges."""
    f = np.fft.rfftfreq(len(noise), 1 / RATE) + 1e-6
    return np.fft.irfft(np.fft.rfft(noise) / np.sqrt((1 + (low / f) ** 6) * (1 + (f / high) ** 6)), len(noise))


def save(name, s, peak=0.5):
    s = s / np.abs(s).max() * peak
    pcm = (s * 32767).astype("<i2")
    channels = 1 if s.ndim == 1 else 2
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", str(channels), "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", OUT / f"{name}.ogg"], input=pcm.tobytes(), check=True)
    print(f"{name}: {len(s) / RATE:.2f} s")


def whoosh():
    """Air past the ear: noise whose pitch rises and falls with the speed of the arm."""
    t = seconds(0.5)
    speed = np.exp(-((t - 0.2) / 0.085) ** 2)
    noise = rng.normal(size=len(t))
    layers = [band(noise, c / 1.5, c * 1.5) * np.exp(-((np.log2(300 + 1500 * speed) - np.log2(c)) / 0.6) ** 2) for c in [300, 450, 700, 1000, 1500, 2100]]
    return sum(layers) * speed


def claps():
    """Eight beats of a stand clapping together, 112 a minute, made to loop. Everybody is a little early or late."""
    beat = 60 / 112
    long = int(8 * beat * RATE)
    out = np.zeros((long, 2))
    kinds = [band(rng.normal(size=2600), c / 1.6, c * 1.6) * np.exp(-np.arange(2600) / rng.uniform(250, 600)) for c in rng.uniform(700, 2300, 40)]
    for person in range(260):
        far, side, habit = rng.uniform(0.15, 1) ** 1.5, rng.uniform(0, 1), rng.normal(0, 0.018)
        for b in range(8):
            at = int((b * beat + habit + rng.normal(0, 0.014)) * RATE)
            where = np.arange(at, at + 2600) % long
            clap = kinds[rng.integers(40)] * far * rng.uniform(0.6, 1)
            out[where, 0] += clap * np.cos(side * np.pi / 2)
            out[where, 1] += clap * np.sin(side * np.pi / 2)
    # The bowl of the stadium answers, round the loop, so that there is no seam.
    dry = out.copy()
    for late, loss in [(0.061, 0.35), (0.113, 0.28), (0.19, 0.2), (0.31, 0.12)]:
        out += np.roll(dry[:, ::-1], int(late * RATE), axis=0) * loss
    return out


def gun():
    t = seconds(0.9)
    crack = rng.normal(size=len(t)) * np.exp(-t / 0.012) + 0.25 * band(rng.normal(size=len(t)), 200, 2500) * np.exp(-t / 0.16) * 3
    return crack + 0.6 * np.sin(2 * np.pi * 90 * t) * np.exp(-t / 0.03)


def step(which):
    """A shoe on a rubber track: a short soft pat with a little grit, gone in under a tenth of a second, so that the fastest
    runner's steps never run into each other. The left foot is a shade lower than the right, and no two pats are alike."""
    dice = np.random.default_rng(400 + which)
    t = seconds(0.11)
    low = 150 * (1.0 if which % 2 else 1.12) * dice.uniform(0.95, 1.05)
    pat = band(dice.normal(size=len(t)), low, low * 5) * np.exp(-t / 0.013)
    grit = band(dice.normal(size=len(t)), 1500, 5500) * np.exp(-((t - 0.012) / 0.012) ** 2)
    pat, grit = pat / np.sqrt((pat ** 2).sum()), grit / np.sqrt((grit ** 2).sum())
    return (pat + dice.uniform(0.28, 0.42) * grit) * np.minimum(1, t / 0.0015) * np.minimum(1, (0.11 - t) / 0.02)


def rain():
    """Eight seconds of steady rain on a roof and a track, made to loop."""
    long = 8 * RATE
    out = np.stack([band(rng.normal(size=long), 900, 7000) + 0.8 * band(rng.normal(size=long), 150, 700) for _ in range(2)], 1) * 0.5
    for _ in range(2600):   # single drops
        hz, n, side = rng.uniform(1500, 6000), int(rng.uniform(60, 400)), rng.uniform(0, np.pi / 2)
        drop = np.sin(2 * np.pi * hz * np.arange(n) / RATE) * np.exp(-np.arange(n) / (n / 4)) * rng.uniform(0.1, 0.9) ** 2
        where = np.arange(n) + rng.integers(long)
        out[where % long] += drop[:, None] * [np.cos(side), np.sin(side)]
    return out


OUT.mkdir(exist_ok=True)
save("rain", rain(), 0.3)
save("ui_move", tone(1150, 0.05, 0.010), 0.16)
save("ui_choose", np.concatenate([tone(660, 0.055, 0.03), tone(990, 0.16, 0.045)]), 0.3)
save("ui_back", np.concatenate([tone(660, 0.055, 0.03), tone(440, 0.14, 0.04)]), 0.25)
save("throw", whoosh(), 0.45)
save("crowd_clap", claps(), 0.4)
save("gun", gun(), 0.85)
for i in range(1, 9):
    save(f"foot_{i}", step(i), 0.4)
