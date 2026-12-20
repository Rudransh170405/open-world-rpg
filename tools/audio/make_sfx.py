#!/usr/bin/env python3
"""Generates the placeholder combat sound effects (M3 rule 3: placeholder audio per feature).

Synthesised from noise and sine partials, so there is nothing to license. Writes 16-bit mono WAVs
to assets/audio/sfx/. Run: python3 tools/audio/make_sfx.py
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "sfx")
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be an array (a sweep)."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2.0 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def band(x, lo, hi):
    return highpass(lowpass(x, hi), lo)


def env(n, attack, decay, sustain=0.0):
    """Attack (s) then exponential decay with time constant `decay` (s)."""
    tt = np.arange(n) / SR
    a = np.clip(tt / max(attack, 1e-4), 0, 1)
    d = np.exp(-np.maximum(tt - attack, 0) / decay)
    return a * (sustain + (1 - sustain) * d)


def bell(n, centre, width):
    tt = np.arange(n) / SR
    return np.exp(-((tt - centre) / width) ** 2)


def ring(sec, partials, decay):
    tt = t(sec)
    y = np.zeros_like(tt)
    for f, amp in partials:
        y += amp * np.sin(2 * np.pi * f * tt + rng.uniform(0, 6.28)) * np.exp(-tt / (decay * (1200.0 / f) ** 0.4))
    return y


# The owner's real sounds replace these (assets/audio/SOURCE.md): never overwritten here.
OWNER = {"punch_hit", "kick_hit", "lightning", "thunder_strike", "explosion"}


def save(name, y, gain=0.9):
    if name in OWNER:
        print(f"{name}.wav kept (owner's sound)")
        return
    y = y - np.mean(y)
    peak = np.max(np.abs(y)) or 1.0
    y = np.clip(y / peak * gain, -1, 1)
    fade = min(len(y), int(SR * 0.01))
    y[-fade:] *= np.linspace(1, 0, fade)
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    print(f"{name}.wav {len(y) / SR:.2f}s")


def whoosh(sec, lo, hi, centre=0.5):
    n = int(SR * sec)
    sweep = lo + (hi - lo) * bell(n, sec * centre, sec * 0.25)
    y = band(rng.standard_normal(n), 200, 1) if False else lowpass(rng.standard_normal(n), sweep)
    y = highpass(y, 150)
    return y * bell(n, sec * centre, sec * 0.3)


def thud(sec, f0, f1, noise_cut):
    tt = t(sec)
    f = f1 + (f0 - f1) * np.exp(-tt / 0.03)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.07)
    smack = lowpass(rng.standard_normal(len(tt)), noise_cut) * np.exp(-tt / 0.02)
    return body + 0.8 * smack


def main():
    # swings
    # swings: each weapon its own (owner): fists light, sword a sharp thin swish, hammer deep and heavy
    save("whoosh", whoosh(0.28, 300, 2200))
    save("kick_whoosh", whoosh(0.38, 200, 1500))
    n = int(SR * 0.32)
    tt = t(0.32)
    swish = band(rng.standard_normal(n), 2500, 9000) * bell(n, 0.15, 0.06)
    save("sword_swing", swish + 0.04 * ring(0.32, [(3150, 1), (4720, 0.6)], 0.12) * bell(n, 0.16, 0.08))
    n = int(SR * 0.75)
    tt = t(0.75)
    air = lowpass(rng.standard_normal(n), 500) * bell(n, 0.38, 0.14) * 3.0
    hum = np.sin(2 * np.pi * np.cumsum(70 + 50 * bell(n, 0.38, 0.14)) / SR) * bell(n, 0.38, 0.13) * 0.5
    save("hammer_swing", air + hum + 0.3 * band(rng.standard_normal(n), 300, 1200) * bell(n, 0.4, 0.1))
    # hits
    save("punch_hit", thud(0.35, 180, 60, 1800))
    save("kick_hit", thud(0.45, 140, 45, 1400))
    n = int(SR * 0.6)
    slash = highpass(rng.standard_normal(n), 1500) * env(n, 0.002, 0.05)
    save("sword_hit", slash + 0.9 * np.pad(thud(0.4, 160, 55, 1200), (0, n - int(SR * 0.4))) +
         0.12 * ring(0.6, [(2400, 1), (3900, 0.7), (5600, 0.4)], 0.2))
    # shield block: a metal clang (inharmonic partials) on a thud
    n = int(SR * 1.2)
    clang = ring(1.2, [(392, 1.0), (1021, 0.8), (1733, 0.7), (2810, 0.5), (4100, 0.35)], 0.5)
    hit = highpass(rng.standard_normal(n), 2000) * env(n, 0.001, 0.015)
    save("shield_block", clang + 0.6 * hit + 0.6 * np.pad(thud(0.3, 130, 50, 900), (0, n - int(SR * 0.3))))
    # sword draw: a scrape rising in pitch, then the ring of the blade
    n = int(SR * 0.9)
    tt = t(0.9)
    scrape = band(rng.standard_normal(n), 1800, 7000) * bell(n, 0.3, 0.2) * (1 + 0.5 * np.sin(2 * np.pi * 40 * tt))
    save("sword_draw", scrape + 0.25 * ring(0.9, [(2600, 1), (3870, 0.6), (5300, 0.3)], 0.35) * (tt > 0.45))
    # magic charge: a rising shimmer (detuned sines with a tremolo)
    n = int(SR * 0.9)
    tt = t(0.9)
    f = 400 + 900 * (tt / 0.9) ** 1.5
    sh = sum(np.sin(2 * np.pi * np.cumsum(f * k) / SR) / k for k in (1, 1.5, 2.01, 3.02))
    sh *= (0.6 + 0.4 * np.sin(2 * np.pi * 14 * tt)) * env(n, 0.5, 0.3, 0.6) * np.clip((0.9 - tt) / 0.1, 0, 1)
    save("magic_charge", sh + 0.15 * band(rng.standard_normal(n), 3000, 9000) * env(n, 0.4, 0.2))
    # lightning: a sharp crack, a crackle, then thunder rumble
    for name, sec, rumble in (("lightning", 1.6, 0.6), ("thunder_strike", 3.2, 1.0)):
        n = int(SR * sec)
        tt = t(sec)
        crack = highpass(rng.standard_normal(n), 2500) * env(n, 0.0005, 0.02)
        crackle = band(rng.standard_normal(n), 1500, 8000) * (rng.random(n) < 0.02) * env(n, 0.001, 0.25) * 6
        rumble_n = lowpass(lowpass(rng.standard_normal(n), 120), 90) * env(n, 0.08, sec * 0.35) * 18 * rumble
        rumble_n *= 1 + 0.6 * np.sin(2 * np.pi * 3.3 * tt + 1.0)
        save(name, crack + 0.5 * crackle + rumble_n)
    # body: dodge roll (cloth) and a hard landing
    save("dodge", whoosh(0.5, 150, 900, 0.35) + 0.5 * np.pad(thud(0.3, 90, 40, 600), (int(SR * 0.2), 0))[:int(SR * 0.5)])
    save("land_hard", thud(0.6, 110, 35, 700))
    # bow: the string's twang as the arrow leaves, the arrow thunking in
    n = int(SR * 0.5)
    tt = t(0.5)
    twang = ring(0.5, [(110, 1.0), (220, 0.5), (330, 0.3)], 0.12) * (1 + 0.3 * np.sin(2 * np.pi * 9 * tt))
    save("bow_release", twang + 0.4 * whoosh(0.5, 800, 3500, 0.15))
    n = int(SR * 0.4)
    save("arrow_hit", thud(0.4, 260, 90, 2500) + 0.3 * highpass(rng.standard_normal(n), 3000) * env(n, 0.001, 0.01))
    # the hammer's heavy crunch, the throw
    save("hammer_hit", thud(0.7, 90, 30, 900) * 1.2)
    save("throw", whoosh(0.4, 250, 1600, 0.4))
    # explosion: a low boom, debris crackle and a long rumble
    sec = 2.4
    n = int(SR * sec)
    tt = t(sec)
    boom = lowpass(rng.standard_normal(n), 200 + 2500 * np.exp(-tt / 0.05)) * env(n, 0.002, 0.4) * 3
    debris = band(rng.standard_normal(n), 1200, 6000) * (rng.random(n) < 0.03) * env(n, 0.05, 0.5) * 4
    save("explosion", boom + debris + 0.8 * np.pad(thud(0.8, 70, 25, 400), (0, n - int(SR * 0.8))))

    # Focus / Ultra Instinct (original shimmer, step 2e-4)
    def shimmer(sec, f0, f1, swell, partials=(1, 1.5, 2.0, 3.0, 4.01), trem=7.0):
        n = int(SR * sec)
        tt = t(sec)
        f = f0 + (f1 - f0) * (tt / sec) ** 1.3
        y = sum(np.sin(2 * np.pi * np.cumsum(f * k) / SR + k) / k for k in partials)
        y *= 0.7 + 0.3 * np.sin(2 * np.pi * trem * tt)
        return y * bell(n, sec * swell, sec * 0.3)
    n = int(SR * 1.6)
    tt = t(1.6)
    sub = np.sin(2 * np.pi * np.cumsum(55 + 25 * (tt / 1.6)) / SR) * bell(n, 0.9, 0.5) * 0.8
    airy = highpass(rng.standard_normal(n), 4000) * bell(n, 0.9, 0.4) * 0.25
    save("focus_on", shimmer(1.6, 520, 1560, 0.6) + sub + airy + 0.5 * ring(1.6, [(1760, 1), (2637, 0.6), (3520, 0.4)], 0.5) * (tt > 0.9))
    save("focus_ready", ring(0.9, [(1318, 1), (1976, 0.7), (2637, 0.5), (3951, 0.3)], 0.35) * 0.9)
    n = int(SR * 0.55)
    tt = t(0.55)
    glass = ring(0.55, [(2093, 1), (3136, 0.8), (4186, 0.6), (5274, 0.3)], 0.12) * env(n, 0.002, 0.2)
    save("focus_evade", whoosh(0.55, 500, 6000, 0.3) * 1.2 + 0.5 * glass + 0.3 * shimmer(0.55, 900, 2400, 0.4))
    n = int(SR * 0.9)
    save("focus_counter", np.pad(thud(0.5, 200, 55, 2200), (0, n - int(SR * 0.5))) * 1.1 +
         0.6 * ring(0.9, [(1568, 1), (2349, 0.7), (3136, 0.5)], 0.3) * env(n, 0.001, 0.4) + 0.3 * highpass(rng.standard_normal(n), 5000) * env(n, 0.001, 0.05))
    save("focus_off", shimmer(1.0, 1500, 420, 0.15, trem=5.0) * 0.8)

    # one-punch ultimate (step 2e-5): the charge builds, then one huge punch
    sec = 0.9
    n = int(SR * sec)
    tt = t(sec)
    rumble = lowpass(rng.standard_normal(n), 90 + 200 * (tt / sec) ** 2) * (0.3 + 3.0 * (tt / sec)) * 3
    tone = np.sin(2 * np.pi * np.cumsum(60 + 380 * (tt / sec) ** 2.2) / SR) * (0.2 + (tt / sec))
    crackle = band(rng.standard_normal(n), 2000, 9000) * (rng.random(n) < 0.04) * (tt / sec) * 3
    save("ultimate_charge", (rumble + tone + crackle) * np.minimum(tt / 0.05, 1.0))
    sec = 3.0
    n = int(SR * sec)
    tt = t(sec)
    crack = highpass(rng.standard_normal(n), 1800) * env(n, 0.0005, 0.06) * 2.5
    boom = lowpass(rng.standard_normal(n), 180 + 3000 * np.exp(-tt / 0.04)) * env(n, 0.002, 0.7) * 4
    sub = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-tt / 0.9) + 28) / SR) * env(n, 0.003, 1.1) * 2.5
    tail = lowpass(rng.standard_normal(n), 120) * env(n, 0.1, 1.2) * 6
    save("ultimate_punch", crack + boom + sub + tail)

    # Rift Eye (step 2e-6): a pitch-dropping warp zap, a two-tone swap, a drone that falls / rises
    sec = 0.6
    n = int(SR * sec)
    tt = t(sec)
    drop = np.sin(2 * np.pi * np.cumsum(2400 * np.exp(-tt / 0.07) + 90) / SR) * env(n, 0.002, 0.18)
    save("rift_blink", drop + 0.8 * whoosh(sec, 300, 5000, 0.2) + 0.4 * np.sin(2 * np.pi * np.cumsum(40 + 60 * np.exp(-tt / 0.2)) / SR) * env(n, 0.005, 0.3))
    sec = 0.8
    n = int(SR * sec)
    tt = t(sec)
    a = np.sin(2 * np.pi * np.cumsum(900 - 600 * (tt / sec)) / SR) * bell(n, 0.25, 0.12)
    b = np.sin(2 * np.pi * np.cumsum(300 + 600 * (tt / sec)) / SR) * bell(n, 0.45, 0.12)
    save("rift_swap", a + b + 0.6 * whoosh(sec, 400, 4000, 0.4) + 0.3 * ring(sec, [(1500, 1), (2250, 0.6)], 0.2) * (tt > 0.5))
    sec = 0.7
    n = int(SR * sec)
    tt = t(sec)
    down = np.sin(2 * np.pi * np.cumsum(700 * np.exp(-tt / 0.25) + 55) / SR) * env(n, 0.01, 0.4)
    save("rift_slow_on", down + 0.5 * lowpass(rng.standard_normal(n), 400 * np.exp(-tt / 0.3) + 80) * env(n, 0.01, 0.3) * 3)
    up = np.sin(2 * np.pi * np.cumsum(55 + 800 * (tt / sec) ** 2) / SR) * bell(n, 0.45, 0.25)
    save("rift_slow_off", up + 0.4 * whoosh(sec, 200, 3500, 0.55))


if __name__ == "__main__":
    main()
