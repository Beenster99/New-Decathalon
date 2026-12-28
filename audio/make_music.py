#!/usr/bin/env python3
"""Writes and plays the game's own music: title, results, day two and podium, each an endless loop. Every note is in this file, composed for
this game, so it is free to share and in git. Needs numpy and ffmpeg."""
import pathlib, subprocess, numpy as np
OUT = pathlib.Path(__file__).parent / "own"
RATE = 44100
rng = np.random.default_rng(10)
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(note): return 440 * 2 ** ((NAMES[note[:-1]] + 12 * int(note[-1]) - 57) / 12)


class Song:
    """Beats go round: what rings on past the end is heard at the start, so the loop has no seam."""
    def __init__(self, bpm, beats):
        self.beat = 60 / bpm
        self.long = int(beats * self.beat * RATE)
        self.dry, self.wet = np.zeros((self.long, 2)), np.zeros((self.long, 2))

    def put(self, at, s, loud, side=0.5, room=0.2):
        where = (int(at * self.beat * RATE) + np.arange(len(s))) % self.long
        both = s[:, None] * [np.cos(side * np.pi / 2), np.sin(side * np.pi / 2)] * loud
        np.add.at(self.dry, where, both)
        np.add.at(self.wet, where, both * room)

    def finish(self, name, peak):
        out = self.dry.copy()
        for late, loss, turn in [(0.029, 0.5, 1), (0.047, 0.45, 0), (0.071, 0.4, 1), (0.113, 0.34, 0), (0.173, 0.27, 1), (0.241, 0.2, 0), (0.337, 0.14, 1), (0.463, 0.09, 0)]:
            echo = np.roll(self.wet, int(late * RATE), axis=0)
            out += (echo[:, ::-1] if turn else echo) * loss
        out = np.tanh(out / np.abs(out).max() * 1.7)      # glue, and a little warmth
        out = out / np.abs(out).max() * peak
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
            "-c:a", "libvorbis", "-q:a", "4", OUT / f"{name}.ogg"], input=(out * 32767).astype("<i2").tobytes(), check=True)
        print(f"{name}: {len(out) / RATE:.1f} s, loudness {20 * np.log10(np.sqrt((out ** 2).mean())):.1f} dB")


def shape(n, attack, release, hold=1.0, fall=0.0):
    t = np.arange(n) / RATE
    end = n / RATE - release
    return np.minimum(1, t / attack) * np.where(t < end, 1, np.exp(-(t - end) / (release / 5))) * (hold + (1 - hold) * np.exp(-t / max(fall, 0.001)))


def saw(f, seconds, bright, attack=0.005, release=0.08, hold=1.0, fall=0.0, voices=3, spread=0.004, sweep=0.0):
    """A bank of slightly detuned saw waves through a filter that opens and closes."""
    n = int((seconds + release) * RATE)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for v in range(voices):
        g = f * (1 + spread * (v - (voices - 1) / 2))
        start = rng.uniform(0, 1)
        for k in range(1, int(min(26, 11000 / g)) + 1):
            cut = bright * (1 + sweep * np.exp(-t / 0.12)) if sweep else bright
            out += np.sin(2 * np.pi * k * (g * t + start)) / k / (1 + (k * g / cut) ** 4) ** 0.5
    return out / voices * shape(n, attack, release, hold, fall)


def noise(n, low, high):
    f = np.fft.rfftfreq(n, 1 / RATE) + 1e-6
    return np.fft.irfft(np.fft.rfft(rng.normal(size=n)) / np.sqrt((1 + (low / f) ** 6) * (1 + (f / high) ** 6)), n)


def kick():
    t = np.arange(int(0.32 * RATE)) / RATE
    return np.sin(2 * np.pi * (48 * t + 9 * (1 - np.exp(-t / 0.028)))) * np.exp(-t / 0.11) + 0.12 * noise(len(t), 1500, 6000) * np.exp(-t / 0.004)


def snare():
    t = np.arange(int(0.28 * RATE)) / RATE
    return 0.7 * noise(len(t), 900, 8500) * np.exp(-t / 0.07) + 0.6 * np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.05)


def hat(long): t = np.arange(int(long * 5 * RATE)) / RATE; return noise(len(t), 7000, 15000) * np.exp(-t / long)


def tom(f): t = np.arange(int(0.4 * RATE)) / RATE; return np.sin(2 * np.pi * (f * t + 3 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.14)


CHORDS = {"D": ["D3", "F#3", "A3", "D4"], "Bm": ["B2", "F#3", "B3", "D4"], "G": ["G2", "D3", "B3", "D4"], "A": ["A2", "E3", "A3", "C#4"],
    "F#m": ["F#2", "C#3", "A3", "C#4"], "Em7": ["E2", "G3", "B3", "D4"], "Gmaj7": ["G2", "F#3", "B3", "D4"], "D/F#": ["F#2", "A3", "D4", "F#4"], "Asus": ["A2", "E3", "B3", "D4"]}

# (note, beats) one bar to a list; "-" is a rest.
TITLE_A = [[("D5", 1.5), ("F#5", .5), ("A5", 1.5), ("G5", .5)], [("F#5", 1), ("D5", 1), ("B4", 2)], [("G4", .5), ("B4", .5), ("D5", 1), ("E5", 1.5), ("D5", .5)], [("C#5", 1), ("E5", 1), ("A4", 2)],
    [("D5", 1.5), ("F#5", .5), ("A5", 1.5), ("B5", .5)], [("C#6", 1), ("A5", 1), ("F#5", 2)], [("B5", .75), ("A5", .75), ("G5", .5), ("E5", 1), ("G5", 1)], [("A5", 3), ("-", 1)]]
TITLE_A_CHORDS = ["D", "Bm", "G", "A", "D", "F#m", "G", "A"]
TITLE_B = [[("F#5", 2), ("E5", 1), ("D5", 1)], [("B4", 3), ("D5", 1)], [("A5", 2), ("F#5", 2)], [("E5", 3), ("-", 1)], [("F#5", 2), ("G5", 1), ("A5", 1)], [("B5", 3), ("A5", 1)], [("G5", 1), ("F#5", 1), ("E5", 1), ("D5", 1)], [("E5", 3.5), ("-", .5)]]
TITLE_B_CHORDS = ["Bm", "G", "D", "A", "Bm", "G", "Em7", "A"]


def sing(song, bars, at, play):
    for b, bar in enumerate(bars):
        beat = at + b * 4
        for note, long in bar:
            if note != "-":
                play(note, beat, long)
            beat += long


def title():
    s = Song(124, 28 * 4)
    k, sn, h, open_h = kick(), snare(), hat(0.02), hat(0.09)
    chords = ["D", "D", "G", "A"] + TITLE_A_CHORDS + TITLE_B_CHORDS + TITLE_A_CHORDS
    for bar, chord in enumerate(chords):
        at = bar * 4
        calm = 12 <= bar < 16                       # the middle opens quietly
        notes = CHORDS[chord]
        for i in range(8):                          # bass, in eighths, with the octave on the off-beats
            f = hz(notes[0]) / (2 if hz(notes[0]) > 100 else 1)
            s.put(at + i / 2, saw(f * (2 if i in (3, 6) else 1), 0.17, 420, hold=0.5, fall=0.08, voices=1, sweep=2.0), 0.0 if calm else 0.42, room=0.03)
        for j, note in enumerate(notes):            # a broad chord under everything
            s.put(at, saw(hz(note), 4 * s.beat - 0.05, 1500 if calm else 1100, attack=0.09, release=0.25, voices=4, spread=0.007), 0.075, [0.15, 0.85, 0.3, 0.7][j], 0.5)
        for i in range(16):                         # a running figure in sixteenths
            note = notes[[1, 2, 3, 2][i % 4]]
            s.put(at + i / 4, saw(hz(note) * 2, 0.07, 2600, hold=0.2, fall=0.05, voices=2), 0.05 if i % 4 else 0.075, 0.25 + 0.5 * (i % 2), 0.5)
        for beat in range(4):
            if not calm:
                s.put(at + beat, k, 0.62, room=0.02)
            if beat % 2 and bar >= 2 and not calm:
                s.put(at + beat, sn, 0.36, room=0.35)
            for e in range(4):
                s.put(at + beat + e / 4, h, 0.05 if e % 2 else 0.09, 0.62, 0.1)
            if not calm and bar >= 4:
                s.put(at + beat + 0.5, open_h, 0.07, 0.4, 0.15)
        if bar in (3, 11, 15, 19, 27):              # drums that lead into the next part
            for i, f in enumerate([190, 190, 150, 150, 115, 95]):
                s.put(at + 2.5 + i / 4, tom(f), 0.4, 0.25 + i * 0.1, 0.4)
    def lead(note, beat, long): s.put(beat, saw(hz(note), long * s.beat * 0.92, 3400, attack=0.012, release=0.14, hold=0.75, fall=0.25, voices=3, sweep=0.8), 0.16, 0.5, 0.55)
    def brass(note, beat, long): s.put(beat, saw(hz(note) / 2, long * s.beat * 0.9, 1700, attack=0.03, release=0.12, voices=3, spread=0.006, sweep=0.6), 0.13, 0.38, 0.5)
    sing(s, TITLE_A, 16, lead)
    sing(s, TITLE_B, 48, lead)
    sing(s, TITLE_B[4:], 64, brass)
    sing(s, TITLE_A, 80, lead)
    sing(s, TITLE_A, 80, brass)
    for bar in (0, 1, 2, 3):                        # stabs before the tune
        for beat in (0, 0.75, 1.5):
            for note in CHORDS[chords[bar]][1:]:
                s.put(bar * 4 + beat, saw(hz(note) * 2, 0.16, 2400, attack=0.008, voices=3, spread=0.006, sweep=1.0), 0.07, 0.5, 0.6)
    s.finish("music_title", 0.5)


def results():
    s = Song(98, 16 * 4)
    k, sn, h = kick(), snare(), hat(0.018)
    chords = ["Gmaj7", "D/F#", "Em7", "Asus"] * 3 + ["Gmaj7", "A", "Bm", "Asus"]
    tune = {4: [("B4", 1.5), ("A4", .5), ("F#4", 2)], 5: [("A4", 2.5), ("-", 1.5)], 6: [("G4", 1.5), ("B4", .5), ("D5", 2)], 7: [("E5", 2.5), ("-", 1.5)],
        10: [("G4", 1), ("A4", 1), ("B4", 2)], 11: [("D5", 3), ("-", 1)], 12: [("B4", 1.5), ("D5", .5), ("F#5", 2)], 13: [("E5", 1.5), ("C#5", .5), ("A4", 2)], 14: [("D5", 3), ("-", 1)]}
    for bar, chord in enumerate(chords):
        at = bar * 4
        notes = CHORDS[chord]
        for beat, long in [(0, 1.4), (1.5, 0.4), (2.5, 1.2)]:
            s.put(at + beat, saw(hz(notes[0]) / (2 if hz(notes[0]) > 100 else 1), long * s.beat, 260, hold=0.7, fall=0.2, voices=1), 0.5, room=0.03)
        for j, note in enumerate(notes[1:]):
            s.put(at, saw(hz(note), 4 * s.beat - 0.1, 750, attack=0.25, release=0.4, voices=4, spread=0.008), 0.11, [0.2, 0.8, 0.5][j], 0.6)
        for i, step in enumerate([1, 3, 2, 3, 1, 3, 2, 3]):
            s.put(at + i / 2 + (0.03 if i % 2 else 0), saw(hz(notes[step]) * 2, 0.1, 1500, hold=0.1, fall=0.09, voices=1), 0.1 if i % 4 == 0 else 0.065, 0.3 + 0.4 * (i % 2), 0.7)
        s.put(at, k, 0.4, room=0.02); s.put(at + 2.5, k, 0.3, room=0.02)
        s.put(at + 1, sn, 0.13, room=0.4); s.put(at + 3, sn, 0.13, room=0.4)
        for e in range(8):
            s.put(at + e / 2 + (0.04 if e % 2 else 0), h, 0.05 if e % 2 else 0.03, 0.6, 0.1)
        if bar in tune:
            sing(s, [tune[bar]], at, lambda note, beat, long: s.put(beat, saw(hz(note), long * s.beat * 0.95, 1300, attack=0.04, release=0.3, voices=2, spread=0.005), 0.13, 0.5, 0.7))
    s.finish("music_results", 0.32)


def day_two():
    """The results of the second day: the same calm, a little later and further on. Picked notes over a walking bass, in 3/4."""
    s = Song(132, 16 * 3)
    h, sn = hat(0.018), snare()
    chords = ["Bm", "G", "D/F#", "Asus", "Em7", "G", "F#m", "A"] * 2
    tune = {4: [("G4", 2), ("B4", 1)], 5: [("D5", 2), ("B4", 1)], 6: [("C#5", 2), ("A4", 1)], 7: [("E5", 3)], 8: [("F#5", 2), ("D5", 1)], 9: [("B4", 3)], 10: [("A4", 1), ("D5", 1), ("F#5", 1)], 11: [("E5", 3)],
        12: [("D5", 2), ("G5", 1)], 13: [("F#5", 1), ("D5", 2)], 14: [("C#5", 1.5), ("E5", 1.5)], 15: [("A4", 3)]}
    for bar, chord in enumerate(chords):
        at = bar * 3
        notes = CHORDS[chord]
        low = hz(notes[0]) / (2 if hz(notes[0]) > 100 else 1)
        for beat, f in [(0, low), (2, hz(notes[1]) / 2)]:
            s.put(at + beat, saw(f, 0.9 * s.beat, 280, hold=0.6, fall=0.2, voices=1), 0.42, room=0.04)
        for j, note in enumerate(notes[1:]):
            s.put(at, saw(hz(note), 3 * s.beat - 0.08, 700, attack=0.22, release=0.4, voices=4, spread=0.008), 0.1, [0.2, 0.8, 0.5][j], 0.6)
        for i, step in enumerate([1, 2, 3, 2, 3, 2]):
            s.put(at + i / 2, saw(hz(notes[step]) * 2, 0.12, 1700, hold=0.1, fall=0.1, voices=1), 0.09 if i % 2 == 0 else 0.06, 0.25 + 0.1 * i, 0.7)
        s.put(at, tom(80), 0.25, room=0.3)
        s.put(at + 1, h, 0.05, 0.6, 0.1); s.put(at + 2, sn, 0.09, 0.45, 0.4); s.put(at + 2.5, h, 0.03, 0.6, 0.1)
        if bar in tune:
            beat = at
            for note, long in tune[bar]:
                s.put(beat, saw(hz(note), long * s.beat * 0.95, 1400, attack=0.04, release=0.3, voices=2, spread=0.005), 0.13, 0.5, 0.7)
                beat += long
    s.finish("music_day_two", 0.32)


def podium():
    """Slow and proud: horns alone, then everybody, with drums like a parade's."""
    s = Song(88, 12 * 4)
    sn, low = snare(), tom(62)
    chords = ["D", "G", "Bm", "A", "D", "D/F#", "G", "A", "Bm", "G", "Em7", "Asus"]
    tune = [[("A4", .75), ("A4", .25), ("D5", 2), ("F#5", 1)], [("E5", 1.5), ("D5", .5), ("B4", 2)], [("D5", .75), ("D5", .25), ("F#5", 2), ("B5", 1)], [("A5", 3), ("-", 1)],
        [("A5", 1.5), ("F#5", .5), ("D5", 2)], [("F#5", 1), ("G5", 1), ("A5", 2)], [("B5", 1.5), ("A5", .5), ("G5", 1), ("E5", 1)], [("A5", 3), ("-", 1)],
        [("B5", 1), ("A5", 1), ("F#5", 2)], [("G5", 1), ("F#5", 1), ("D5", 2)], [("E5", 1), ("G5", 1), ("B5", 1), ("A5", 1)], [("E5", 3), ("-", 1)]]
    def horn(octave, loud, side): return lambda note, beat, long: s.put(beat, saw(hz(note) / octave, long * s.beat * 0.9, 1900 / octave ** 0.4, attack=0.035, release=0.2, voices=4, spread=0.005, sweep=0.5), loud, side, 0.8)
    for bar, chord in enumerate(chords):
        at = bar * 4
        notes = CHORDS[chord]
        full = bar >= 4
        for j, note in enumerate(notes):
            s.put(at, saw(hz(note), 4 * s.beat - 0.08, 1300 if full else 800, attack=0.12, release=0.35, voices=4, spread=0.007), 0.12 if full else 0.08, [0.2, 0.8, 0.35, 0.65][j], 0.7)
        s.put(at, saw(hz(notes[0]) / (2 if hz(notes[0]) > 100 else 1), 3.6 * s.beat, 300, attack=0.04, voices=2), 0.3, room=0.1)
        s.put(at, low, 0.6, room=0.5)
        if full:
            s.put(at + 2, low, 0.45, room=0.5)
        for beat, loud in [(1, .2), (1.75, .1), (2, .2), (3, .2), (3.25, .08), (3.5, .12), (3.75, .1)]:
            s.put(at + beat, sn, loud * (1.0 if full else 0.6), 0.55, 0.6)
        if bar in (3, 11):                          # a roll into what follows
            for i in range(16):
                s.put(at + 2 + i / 8, tom(72), 0.08 + 0.022 * i, 0.4, 0.5)
    sing(s, tune, 0, horn(1, 0.17, 0.42))
    sing(s, tune[4:], 16, horn(2, 0.15, 0.62))
    s.finish("music_podium", 0.42)


OUT.mkdir(exist_ok=True)
title()
results()
podium()
day_two()
