#!/usr/bin/env python3
"""Records every spoken line of the game (assets/audio/voice/*.ogg) with Kokoro, an open voice
model (Apache 2.0, https://github.com/hexgrad/kokoro; onnx port thewh1teagle/kokoro-onnx).

  godot --headless --path . --script res://tests/runner.gd -- voices    writes the list of lines
  python3 tools/audio/make_voices.py LIST.json MODEL.onnx VOICES.bin [part/parts]
  python3 tools/audio/make_voices.py --level [part/parts]     evens out the loudness of what is there

Only lines that have no recording are made; recordings nobody says any more are listed at the end
(--clean removes them). Needs: pip install kokoro-onnx soundfile, and ffmpeg.
"""
import hashlib, json, os, re, subprocess, sys

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "voice")
# who: (voice or a mix of two, speed, ffmpeg filter)
LOW = "asetrate=24000*{0},aresample=24000,atempo={1}"
def pitch(p): return LOW.format(p, round(1 / p, 4))
WHO = {
    "NARRATOR": ("bm_george", 0.92, ""), "OTTO": ("bm_george", 0.92, ""),
    "HIM": ("am_michael", 1.04, ""), "LENA": ("af_heart", 1.05, ""),
    "JONAS": ("am_puck", 1.05, ""), "BRANDT": ("bf_isabella", 1.05, pitch(0.95)),
    "WEIR": ("bm_fable", 1.08, ""), "RUTH": ("bf_emma", 0.9, pitch(0.96)), "HENRIK": ("bm_lewis", 0.95, ""),
    "NIA": ("af_nova", 1.1, pitch(1.05)), "LORNE": ("bm_daniel", 0.92, pitch(0.95)),
    "KESS": ("am_eric", 1.06, ""), "MAPMAN": ("am_eric", 1.06, ""), "BRAM": ("am_onyx", 1.02, ""),
    "HEDDA": ("bf_lily", 0.88, pitch(0.92)), "INES": ("af_jessica", 1.08, ""), "VASSIL": ("am_santa", 1.05, ""),
    "VIC": ("af_kore", 1.05, pitch(0.94)), "GUARD": ("am_fenrir", 1.05, ""), "TIBOR": ("am_echo", 1.12, pitch(0.95)),
    "NURSE": ("af_river", 1.12, ""), "PILOT": ("am_liam", 1.12, ""), "RACER": ("am_adam", 1.15, pitch(1.05)),
    "SERGEANT": ("af_alloy", 1.03, pitch(0.95)), "CLIENT": ("bm_lewis", 1.05, pitch(1.05)), "WITNESS": ("af_sarah", 1.0, ""),
    "SELLER": ("bm_daniel+bm_george", 1.08, pitch(1.03)),
    "FOE": ("am_fenrir", 1.0, pitch(0.88)),
    "SHADE": ("am_onyx", 0.82, pitch(0.84) + ",aecho=0.8:0.7:60|110:0.35|0.25,lowpass=f=3200"),
    "MIRROR": ("am_michael", 0.95, pitch(0.9) + ",aecho=0.8:0.8:35|70:0.4|0.25"),
    "ROSA": ("af_bella", 1.03, ""), "MAYA": ("bf_emma", 1.06, ""), "KIRA": ("af_sky", 1.12, ""),
    "ELENA": ("bf_alice", 1.03, ""), "ZARA": ("af_nicole+af_jessica", 1.06, ""), "STRANGER": ("af_aoede", 1.05, ""),
    "f_warm": ("af_sarah", 1.02, ""), "f_sour": ("bf_isabella", 1.05, pitch(0.97)), "f_scared": ("bf_lily", 1.12, ""),
    "f_bold": ("af_alloy", 1.08, ""), "m_warm": ("am_santa", 1.0, pitch(1.04)), "m_sour": ("am_echo", 1.02, ""),
    "m_scared": ("bm_fable", 1.14, pitch(1.05)), "m_bold": ("am_fenrir", 1.08, ""),
    "f_one": ("af_nova", 1.08, ""), "f_two": ("af_kore", 1.05, ""), "m_one": ("am_liam", 1.06, ""), "m_two": ("bm_lewis", 1.03, ""),
}

def name(who, text):
    return hashlib.md5(("%s|%s" % (who, text)).encode()).hexdigest()[:16] + ".ogg"

def spoken(t):
    """How it is read: shouting isn't spelled out, dashes and dots are breaths."""
    t = re.sub(r"\b[A-Z]{2,}\b", lambda m: m.group(0) if m.group(0) in ("TV", "OK") else m.group(0).lower(), t)
    t = re.sub(r"^\.\.\.\s*", "", t).replace("...", "… ")
    return re.sub(r"\s+", " ", re.sub(r"^i\b", "I", t.replace(" i ", " I "))).strip()

TARGET = -18.5   # dBFS, the level of the speech itself: pauses don't count

def loudness(a):
    """Level of the parts that are speech (frames within 30 dB of the loudest)."""
    import numpy as np
    n = 480
    a = np.asarray(a, "float32")
    f = np.pad(a, (0, -len(a) % n)).reshape(-1, n)
    p = (f ** 2).mean(1) + 1e-12
    return 10 * np.log10(p[p > p.max() * 1e-3].mean())

def encode(a, sr, path, fx=""):
    """Every line at the same level, however short (loudnorm leaves short ones too quiet)."""
    import numpy as np
    raw = np.asarray(a, "float32")
    if fx:
        r = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", "-af", fx, "-f", "f32le", "-ar", str(sr), "-"],
                           input=raw.tobytes(), stdout=subprocess.PIPE, check=True)
        raw = np.frombuffer(r.stdout, "float32")
    chain = "volume=%.2fdB,alimiter=limit=0.84:level=false:attack=2:release=40,aresample=24000" % (TARGET - loudness(raw))
    tmp = path + ".part"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", "-af", chain,
                    "-c:a", "libvorbis", "-q:a", "2", "-f", "ogg", tmp], input=raw.tobytes(), check=True)
    os.replace(tmp, path)

def level(part, parts):
    import numpy as np
    done = 0
    for f in sorted(x for x in os.listdir(OUT) if x.endswith(".ogg"))[part::parts]:
        path = os.path.join(OUT, f)
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", "24000", "-"], stdout=subprocess.PIPE, check=True)
        a = np.frombuffer(r.stdout, "float32")
        if abs(loudness(a) - TARGET) > 1.5:
            encode(a, 24000, path)
            done += 1
    print(done, "evened out")

def main():
    if "--level" in sys.argv:
        rest = [a for a in sys.argv[1:] if a != "--level"]
        return level(*(map(int, rest[0].split("/")) if rest else (0, 1)))
    args = [a for a in sys.argv[1:] if a != "--clean"]
    lines = json.load(open(args[0]))
    os.makedirs(OUT, exist_ok=True)
    want = {name(w, t): (w, t) for w, t in lines}
    if "--clean" in sys.argv:
        for f in os.listdir(OUT):
            if f.endswith(".ogg") and f not in want:
                os.remove(os.path.join(OUT, f))
                if os.path.exists(os.path.join(OUT, f + ".import")):
                    os.remove(os.path.join(OUT, f + ".import"))
    todo = sorted(k for k in want if not os.path.exists(os.path.join(OUT, k)))
    part, parts = map(int, args[3].split("/")) if len(args) > 3 else (0, 1)
    todo = todo[part::parts]
    print(len(lines), "lines,", len(todo), "to record here", flush=True)
    if not todo:
        return
    import onnxruntime, numpy as np
    from kokoro_onnx import Kokoro
    o = onnxruntime.SessionOptions()
    o.intra_op_num_threads = int(os.environ.get("THREADS", "1"))
    k = Kokoro.from_session(onnxruntime.InferenceSession(args[1], o), args[2])
    for i, f in enumerate(todo):
        who, text = want[f]
        voice, speed, fx = WHO[who]
        if "+" in voice:
            a, b = voice.split("+")
            voice = k.get_voice_style(a) * 0.5 + k.get_voice_style(b) * 0.5
        lang = "en-gb" if isinstance(voice, str) and voice.startswith("b") else "en-us"
        a, sr = k.create(spoken(text), voice=voice, speed=speed, lang=lang)
        encode(a, sr, os.path.join(OUT, f), fx)
        if i % 50 == 0:
            print(i, flush=True)

if __name__ == "__main__":
    main()
