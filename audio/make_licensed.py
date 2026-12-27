#!/usr/bin/env python3
"""Makes the ElevenLabs sounds listed in audio/sounds.json and puts them in the project's shared folder, never in git.

audio/make_licensed.py            asks only for what is missing, and works everything out again from the originals
audio/make_licensed.py gun bell   asks for these again, which costs credits

Every request is added to spending.csv beside the sounds, with its cost at list price ($0.12 a minute of effects,
$0.08 a thousand characters of speech). Needs ffmpeg. The key comes from ELEVENLABS_API_KEY, or from the network."""
import array, csv, datetime, json, math, os, pathlib, subprocess, sys, tempfile, urllib.request, wave

HERE = pathlib.Path(__file__).parent
OUT = pathlib.Path(os.environ.get("LICENSED", "/mnt/project-files/audio-licensed"))
VOICES = {"George": "JBFqnCBsd6RMkjVDRZzb", "Alice": "Xb7hH8MSUJpSbSDYk0k2", "Daniel": "onwK4e9ZLuTAKqWW03F9"}  # stock voices only
RAW = OUT.with_name(OUT.name + "-originals")   # as they came, so that trimming and loudness can change for nothing
RATE = 44100


def ask(path, body, form):
    request = urllib.request.Request(f"https://api.elevenlabs.io/v1/{path}?output_format={form}", json.dumps(body).encode(),
        {"content-type": "application/json", "xi-api-key": os.environ.get("ELEVENLABS_API_KEY", "none")})
    with urllib.request.urlopen(request, timeout=120) as answer:
        return answer.read()


def even_out(s, channels):
    """Takes slow swells out of a loop, going round its ends, so that the game alone decides when the crowd rises."""
    block = channels * RATE // 2
    level = [math.sqrt(sum(v * v for v in s[i:i + block:11]) / max(1, len(s[i:i + block:11]))) + 1 for i in range(0, len(s), block)]
    n = len(level)
    smooth = [(level[i - 1] + 2 * level[i] + level[(i + 1) % n]) / 4 for i in range(n)]
    quiet = min(smooth)
    gain = [quiet / v for v in smooth]
    out = array.array("h", s)
    for i in range(len(s)):
        at = i / block - 0.5
        k = math.floor(at)
        out[i] = int(s[i] * (gain[k % n] + (gain[(k + 1) % n] - gain[k % n]) * (at - k)))
    return out


def finish(name, original, channels, db, loop, start):
    """Cuts silence off both ends, sets the loudness and writes Ogg Vorbis."""
    pcm = original.read_bytes()
    if original.suffix == ".mp3":
        pcm = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", original, "-f", "s16le", "-ac", str(channels), "-ar", str(RATE), "-"], check=True, capture_output=True).stdout
    s = array.array("h", pcm[:len(pcm) // (2 * channels) * 2 * channels])
    if loop:
        s = even_out(s, channels)
    peak = max(1, max(abs(v) for v in s))
    if not loop:
        block = channels * 220
        level = [max(abs(v) for v in s[i:i + block]) for i in range(0, len(s), block)]
        first = next(i for i, v in enumerate(level) if v > peak * start)
        last = max(i for i, v in enumerate(level) if v > peak * 0.01) + 1
        s = s[max(0, first * block - block // 2 // channels * channels):last * block]
    # Loudness of the loudest 0.4 seconds, so that a short knock and a long roar compare fairly.
    window = channels * int(RATE * 0.4)
    best = max(sum(v * v for v in s[i:i + window:7]) / max(1, len(s[i:i + window:7])) for i in range(0, max(1, len(s) - window // 2), window // 2))
    gain = 10 ** (db / 20) * 32768 / math.sqrt(max(best, 1))
    top = max(abs(v) for v in s)
    gain = min(gain, 32768 * 0.89 / top)
    s = array.array("h", (int(v * gain) for v in s))
    with tempfile.TemporaryDirectory() as folder:
        raw = pathlib.Path(folder) / "a.wav"
        with wave.open(str(raw), "wb") as f:
            f.setnchannels(channels); f.setsampwidth(2); f.setframerate(RATE); f.writeframes(s.tobytes())
        ogg = pathlib.Path(folder) / "a.ogg"
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", raw, "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)
        (OUT / f"{name}.ogg").write_bytes(ogg.read_bytes())
    return len(s) / channels / RATE


def main():
    wanted = sys.argv[1:]
    table = json.loads((HERE / "sounds.json").read_text())
    rivals = json.loads((HERE.parent / "athletes" / "rivals.json").read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    book = RAW / "spending.csv"
    known = book.read_text() if book.exists() else "when,name,amount,unit,usd_at_list\n"
    rows = []
    jobs = [(n, "sound-generation", {"text": e["text"], "duration_seconds": e["s"], "prompt_influence": 0.6, "loop": e.get("loop", False)},
             2, e.get("db", -14), e.get("loop", False), e["s"], "seconds", e["s"] / 60 * 0.12) for n, e in table["effects"].items()]
    for who, part in table["voices"].items():
        lines = dict(part["lines"])
        for kind, ways in part.get("rivals", {}).items():   # one line for each rival, with the wording taken in turn
            for i, rival in enumerate(rivals):
                lines[f"{kind}_{rival['id']}"] = ways[i % len(ways)].format(name=rival["name"], country=table["countries"][rival["country"]])
        for line, text in lines.items():
            jobs.append((f"{who}_{line}", f"text-to-speech/{VOICES[part['voice']]}", {"text": text, "model_id": "eleven_multilingual_v2",
                "voice_settings": {"stability": part.get("stability", 0.45), "similarity_boost": 0.8, "style": part.get("style", 0.3)}}, 1, part["db"], False, len(text), "characters", len(text) / 1000 * 0.08))
    RAW.mkdir(parents=True, exist_ok=True)
    for name, path, body, channels, db, loop, amount, unit, usd in jobs:
        original = RAW / (name + (".pcm" if unit == "seconds" else ".mp3"))
        if name in wanted or not original.exists():
            original.write_bytes(ask(path, body, f"pcm_{RATE}" if unit == "seconds" else f"mp3_{RATE}_128"))
            rows.append(f"{datetime.datetime.now(datetime.timezone.utc):%Y-%m-%d %H:%M},{name},{amount},{unit},{usd:.4f}\n")
            book.write_text(known + "".join(rows))   # at once, so that nothing goes uncounted if the next one fails
        print(f"{name}: {finish(name, original, channels, db, loop, 0.06 if unit == 'seconds' else 0.015):.2f} s")
    spent = sum(float(r["usd_at_list"]) for r in csv.DictReader((known + "".join(rows)).splitlines()))
    print(f"{len(rows)} made now. ${spent:.2f} at list price in all")


main()
