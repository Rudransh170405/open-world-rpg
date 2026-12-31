#!/usr/bin/env python3
"""Generates the background music (original, synthesised, nothing to license).

city_calm.wav  : a mellow A-minor groove for exploring (80 BPM, 16 bars, ~48 s, loops)
city_tender.wav: a slow piano-like love theme in C major (66 BPM, 8 bars, ~29 s, loops)
boss.wav       : low strings, drums and voices for the big fights (112 BPM, 16 bars, ~34 s, loops)
city_tense.wav : a driving A-minor fight track (132 BPM, 16 bars, ~29 s, loops)
Mono 32 kHz WAVs in assets/audio/music/. Run: python3 tools/audio/make_music.py
"""
import os
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "music")
rng = np.random.default_rng(11)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def lowpass(x, cutoff):
    a = 1.0 - np.exp(-2.0 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a * (x[i] - acc)
        y[i] = acc
    return y


def adsr(n, a, d, s, r):
    e = np.ones(n) * s
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = min(na, n)
    e[:na] = np.linspace(0, 1, na, endpoint=False) if na else 1
    nd = min(nd, n - na)
    e[na:na + nd] = np.linspace(1, s, nd, endpoint=False) if nd else s
    nr = min(nr, n)
    if nr:
        e[-nr:] *= np.linspace(1, 0, nr)
    return e


def tone(f, dur, harm=((1, 1.0),), detune=0.0, vib=0.0):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    y = np.zeros(n)
    for dt in ((-detune, detune) if detune else (0.0,)):
        ph = 2 * np.pi * f * (1 + dt) * tt + (vib * np.sin(2 * np.pi * 5 * tt) if vib else 0)
        for k, a in harm:
            y += a * np.sin(ph * k + k)
    return y


def add(buf, start, sig):
    i = int(start * SR)
    if i < 0:
        sig = sig[-i:]
        i = 0
    if i >= len(buf):
        return
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[:j - i]


def kick(vol=1.0):
    n = int(0.28 * SR)
    tt = np.arange(n) / SR
    f = 45 + 110 * np.exp(-tt / 0.03)
    return vol * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.09)


def snare(vol=0.6):
    n = int(0.22 * SR)
    tt = np.arange(n) / SR
    noise = rng.standard_normal(n)
    noise = noise - lowpass(noise, 1500)
    return vol * (noise * np.exp(-tt / 0.05) + 0.5 * np.sin(2 * np.pi * 190 * tt) * np.exp(-tt / 0.04))


def hat(vol=0.2, open_=False):
    n = int((0.18 if open_ else 0.05) * SR)
    tt = np.arange(n) / SR
    noise = rng.standard_normal(n)
    noise = noise - lowpass(noise, 6000)
    return vol * noise * np.exp(-tt / (0.07 if open_ else 0.015))


def reverb(x, sec=1.6, wet=0.25):
    n = int(sec * SR)
    tt = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-tt / (sec / 4.5))
    ir = lowpass(ir, 4500)
    ir /= np.sqrt(np.sum(ir ** 2))
    m = len(x) + n
    wetsig = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    out = np.zeros(m)
    out[:len(x)] += x * (1 - wet)
    out += wetsig * wet * 1.5
    return out


def delay(x, secs, fb=0.35, mix=0.35):
    d = int(secs * SR)
    y = x.copy()
    for k in range(1, 5):
        y[d * k:] += x[:len(x) - d * k] * (fb ** k) * mix
    return y


def finish(name, x, bar_len, bars):
    """Wraps the tail round to the start (a seamless loop), normalises and writes the WAV."""
    loop_n = int(bar_len * bars * SR)
    y = x[:loop_n].copy()
    tail = x[loop_n:]
    y[:len(tail)] += tail[:loop_n]
    y -= np.mean(y)
    y = np.tanh(y / (np.max(np.abs(y)) + 1e-9) * 1.6) * 0.8
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    print(f"{name}.wav {len(y) / SR:.1f}s seam {abs(y[0] - y[-1]):.4f}")


PAD = ((1, 1.0), (2, 0.5), (3, 0.28), (4, 0.15), (5, 0.08))
PLUCK = ((1, 1.0), (2, 0.55), (3, 0.3), (4, 0.18), (6, 0.08))
BASS = ((1, 1.0), (2, 0.35), (3, 0.12))

# chords (midi notes): Am9, Fmaj7, Cmaj7(add9), G6
CALM = [
    ([57, 60, 64, 67, 71], 45),   # Am9, bass A
    ([53, 57, 60, 64, 67], 41),   # Fmaj7
    ([55, 59, 62, 64, 67], 48),   # C add9 (bass C)
    ([55, 59, 62, 64, 66], 43),   # G6
]


def calm():
    bpm = 80
    beat = 60 / bpm
    bar = beat * 4
    bars = 16
    total = bar * bars + 3.0
    x = np.zeros(int(total * SR))
    for b in range(bars):
        notes, root = CALM[(b // 2) % 4]
        t0 = b * bar
        # pad: the chord, soft attack, detuned, lowpassed by the harmonic weights
        for i, m in enumerate(notes):
            sig = tone(midi(m), bar * 1.25, PAD, detune=0.003) * adsr(int(bar * 1.25 * SR), 0.9, 0.5, 0.8, 1.4) * 0.11
            add(x, t0 - 0.1, sig)
        # bass on 1 and the "and" of 2, 4
        for off, dur, vol in ((0, 1.4, 0.5), (1.5, 0.8, 0.35), (3.0, 0.9, 0.3)):
            sig = tone(midi(root - 12 if root > 40 else root), dur * beat, BASS) * adsr(int(dur * beat * SR), 0.01, 0.2, 0.6, 0.15) * vol
            add(x, t0 + off * beat, sig)
        # arpeggio: eighth notes through the chord, a gentle pluck with echo
        order = [0, 2, 4, 3, 2, 3, 1, 2]
        for k, idx in enumerate(order):
            m = notes[idx % len(notes)] + 12
            sig = tone(midi(m), 0.6, PLUCK) * adsr(int(0.6 * SR), 0.004, 0.25, 0.0, 0.2) * (0.09 if k % 2 == 0 else 0.065)
            add(x, t0 + k * beat / 2, sig)
        # drums: soft kick on 1 and 3, a brushed snare on 2 and 4, light hats
        for off in (0, 2):
            add(x, t0 + off * beat, kick(0.5))
        for off in (1, 3):
            add(x, t0 + off * beat, snare(0.22))
        for k in range(8):
            add(x, t0 + k * beat / 2 + (0.02 if k % 2 else 0), hat(0.06 if k % 2 else 0.09))
        # a sparse melody (A minor pentatonic) in the second half of each 8 bars
        if b % 8 >= 4:
            mel = [(0.0, 76, 1.5), (1.5, 74, 0.5), (2.0, 72, 1.0), (3.0, 69, 1.0)] if b % 2 == 0 else [(0.0, 71, 1.0), (1.0, 72, 0.5), (1.5, 74, 1.0), (2.5, 76, 1.5)]
            for off, m, dur in mel:
                sig = tone(midi(m), dur * beat * 1.3, ((1, 1.0), (2, 0.3), (3, 0.12)), vib=0.6) * adsr(int(dur * beat * 1.3 * SR), 0.03, 0.2, 0.6, 0.4) * 0.12
                add(x, t0 + off * beat, sig)
    x = delay(x, beat * 0.75, 0.4, 0.25)
    x = reverb(x, 1.8, 0.3)
    # vinyl hiss, very low
    x[:len(x)] += rng.standard_normal(len(x)) * 0.002
    finish("city_calm", x, bar, bars)


def tender():
    beat = 60 / 66
    bar = beat * 4
    bars = 8
    x = np.zeros(int((bar * bars + 4.0) * SR))
    chords = [[48, 55, 64, 71], [45, 52, 60, 67], [41, 48, 57, 64], [43, 50, 59, 65]]   # Cmaj7 Am7 Fmaj7 G7
    tune = [[(0, 76, 2), (2, 79, 1), (3, 83, 1)], [(0, 81, 3), (3, 79, 1)], [(0, 76, 1.5), (1.5, 72, 0.5), (2, 74, 2)], [(0, 71, 2), (2, 74, 2)],
            [(0, 76, 2), (2, 84, 2)], [(0, 83, 1), (1, 81, 1), (2, 79, 2)], [(0, 77, 1.5), (1.5, 76, 0.5), (2, 72, 2)], [(0, 74, 4)]]
    for b in range(bars):
        t0 = b * bar
        ch = chords[b % 4]
        for i, m in enumerate(ch):
            add(x, t0 - 0.1, tone(midi(m + 12 if i else m), bar * 1.2, PAD, detune=0.002) * adsr(int(bar * 1.2 * SR), 1.2, 0.4, 0.8, 1.6) * 0.07)
        for k, idx in enumerate([0, 1, 2, 3, 2, 1, 2, 1]):   # broken chord
            add(x, t0 + k * beat / 2, tone(midi(ch[idx] + 12), 1.4, PLUCK) * adsr(int(1.4 * SR), 0.006, 0.9, 0.0, 0.3) * 0.1)
        for off, m, dur in tune[b]:
            n = dur * beat + 0.8
            add(x, t0 + off * beat, tone(midi(m), n, PLUCK) * adsr(int(n * SR), 0.008, 1.3, 0.1, 0.5) * 0.2)
    finish("city_tender", reverb(delay(x, beat * 0.75, 0.3, 0.2), 2.2, 0.35), bar, bars)


def tense():
    bpm = 132
    beat = 60 / bpm
    bar = beat * 4
    bars = 16
    total = bar * bars + 2.0
    x = np.zeros(int(total * SR))
    roots = [45, 45, 41, 43]   # A A F G, one chord per bar
    stabs = {45: [57, 60, 64, 58], 41: [53, 57, 60, 52], 43: [55, 59, 62, 54]}   # minor chords with a b9 colour
    for b in range(bars):
        root = roots[b % 4]
        t0 = b * bar
        # pulsing eighth-note bass
        for k in range(8):
            sig = tone(midi(root), beat * 0.5, BASS) * adsr(int(beat * 0.5 * SR), 0.004, 0.1, 0.5, 0.05) * (0.5 if k % 2 == 0 else 0.35)
            add(x, t0 + k * beat / 2, sig)
        # dark pad
        for m in stabs[root]:
            sig = tone(midi(m), bar * 1.1, PAD, detune=0.004) * adsr(int(bar * 1.1 * SR), 0.15, 0.3, 0.7, 0.5) * 0.06
            add(x, t0, sig)
        # sixteenth-note staccato arp
        order = [0, 1, 2, 3, 2, 1, 2, 3]
        for k in range(16):
            m = stabs[root][order[k % 8] % 4] + (12 if k % 4 else 24)
            sig = tone(midi(m), 0.12, PLUCK) * adsr(int(0.12 * SR), 0.002, 0.08, 0.0, 0.04) * (0.07 if k % 4 else 0.1)
            add(x, t0 + k * beat / 4, sig)
        # drums: kick on every beat, snare on 2 and 4, driving hats, a fill every 4th bar
        for k in range(4):
            add(x, t0 + k * beat, kick(0.7))
        for off in (1, 3):
            add(x, t0 + off * beat, snare(0.4))
        for k in range(16):
            add(x, t0 + k * beat / 4, hat(0.08 if k % 2 else 0.12, open_=(k % 8 == 6)))
        if b % 4 == 3:
            for k in range(4):
                add(x, t0 + (3 + k / 4) * beat, snare(0.25 + 0.08 * k))
        # a low sustained drone note for dread
        add(x, t0, tone(midi(33), bar, ((1, 1.0), (2, 0.4))) * adsr(int(bar * SR), 0.5, 0.2, 0.8, 0.5) * 0.12)
    x = reverb(x, 1.2, 0.18)
    finish("city_tense", x, bar, bars)


def club():
    """The Velvet: a warm house loop, the bass between the kicks, chords on the off-beat."""
    bpm = 118
    beat = 60 / bpm
    bar = beat * 4
    bars = 8
    x = np.zeros(int((bar * bars + 1.5) * SR))
    prog = [([57, 60, 64, 67], 33), ([53, 57, 60, 64], 29), ([55, 59, 62, 65], 31), ([52, 55, 59, 62], 28)]
    for b in range(bars):
        chord, root = prog[b % 4]
        t0 = b * bar
        for k in range(4):
            add(x, t0 + k * beat, kick(0.95))
            add(x, t0 + (k + 0.5) * beat, hat(0.16, open_=True))
            sig = tone(midi(root + 12 + (12 if k == 3 else 0)), beat * 0.45, BASS) * adsr(int(beat * 0.45 * SR), 0.005, 0.12, 0.6, 0.06)
            add(x, t0 + (k + 0.5) * beat, sig * 0.5)
        for off in (1, 3):
            add(x, t0 + off * beat, snare(0.3))
        for k in range(16):
            add(x, t0 + k * beat / 4, hat(0.05))
        for hit in (0.75, 1.5, 2.75, 3.5):
            for m in chord:
                sig = tone(midi(m + 12), beat * 0.5, PLUCK, detune=0.003) * adsr(int(beat * 0.5 * SR), 0.004, 0.16, 0.25, 0.1)
                add(x, t0 + hit * beat, sig * 0.06)
        for i, m in enumerate([chord[3] + 12, chord[2] + 12, chord[1] + 24, chord[2] + 12] if b % 2 else []):
            sig = tone(midi(m), beat * 0.6, PLUCK, vib=0.02) * adsr(int(beat * 0.6 * SR), 0.01, 0.2, 0.4, 0.2)
            add(x, t0 + i * beat, sig * 0.07)
    finish("club", reverb(x, 1.0, 0.14), bar, bars)


def boss():
    """The big fights: low strings in D minor that never rest, big drums, voices without words (112 BPM)."""
    beat = 60 / 112
    bar = beat * 4
    bars = 16
    x = np.zeros(int((bar * bars + 3.0) * SR))
    chords = [([50, 57, 62, 65], 38), ([50, 58, 62, 65], 34), ([48, 55, 63, 67], 36), ([49, 57, 61, 64], 33)]
    low = ((1, 1.0), (2, 0.8), (3, 0.55), (4, 0.35), (5, 0.22), (7, 0.1))
    voices = ((1, 1.0), (2, 0.35), (3, 0.3), (4, 0.08))
    for b in range(bars):
        notes, root = chords[(b // 2) % 4]
        t0 = b * bar
        for k in range(8):   # the strings: short bows, the accents 3 + 3 + 2
            loud = 0.3 if k in (0, 3, 6) else 0.16
            m = root + (12 if k in (3, 6) else 0) + (1 if k == 7 and b % 4 == 3 else 0)
            add(x, t0 + k * beat / 2, tone(midi(m), 0.3, low, detune=0.004) * adsr(int(0.3 * SR), 0.008, 0.12, 0.3, 0.08) * loud)
        for off, v in ((0, 0.9), (1.5, 0.7), (3, 0.6)) + (((3.5, 0.7),) if b % 2 else ()):
            add(x, t0 + off * beat, kick(v))
        for off in (1, 3):
            add(x, t0 + off * beat, snare(0.24 if b >= 4 else 0.12))
        if b % 4 == 3:
            for k in range(4):
                add(x, t0 + (3 + k * 0.25) * beat, snare(0.12 + 0.05 * k))
        if b >= 4:   # the voices
            for i, m in enumerate(notes[1:]):
                add(x, t0, tone(midi(m), bar * 1.1, voices, detune=0.006, vib=0.7) * adsr(int(bar * 1.1 * SR), 0.35, 0.4, 0.8, 0.5) * 0.12)
        if b >= 8:   # a horn over it
            for off, m, d in ([(0, 62, 1.5), (1.5, 65, 1), (2.5, 64, 1.5)] if b % 2 == 0 else [(0, 69, 2), (2, 67, 1), (3, 65, 1)]):
                add(x, t0 + off * beat, tone(midi(m), d * beat * 1.1, low, vib=0.4) * adsr(int(d * beat * 1.1 * SR), 0.05, 0.2, 0.7, 0.15) * 0.13)
    finish("boss", reverb(x, 1.6, 0.25), bar, bars)



if __name__ == "__main__":
    club()
    calm()
    tense()
    tender()
    boss()
