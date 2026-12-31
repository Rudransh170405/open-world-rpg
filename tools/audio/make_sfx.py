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


def save(name, y, gain=0.9, loop=False):
    if name in OWNER:
        print(f"{name}.wav kept (owner's sound)")
        return
    y = y - np.mean(y)
    peak = np.max(np.abs(y)) or 1.0
    y = np.clip(y / peak * gain, -1, 1)
    if not loop:   # loops must wrap without a click: no fade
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


VOWELS = {   # (F1, F2, F3) Hz of a man's vocal tract
    "uh": (620, 1150, 2500), "oh": (460, 850, 2400), "ah": (740, 1150, 2500),
}


def resonate(x, freq, bw):
    """Two-pole resonator (a vocal-tract formant); freq may be an array (a gliding vowel)."""
    freq = np.broadcast_to(np.asarray(freq, dtype=float), x.shape)
    r = np.exp(-np.pi * bw / SR)
    a1 = 2 * r * np.cos(2 * np.pi * freq / SR)
    a2 = -r * r
    y = np.zeros_like(x)
    y1 = y2 = 0.0
    g = 1.0 - r
    for i in range(len(x)):
        v = g * x[i] + a1[i] * y1 + a2 * y2
        y2 = y1
        y1 = v
        y[i] = v
    return y


def voice(sec, pitch, vowel, breath=0.3, fry=0.3, attack=0.02, decay=0.2, wobble=0.0, tract=1.0):
    """A man's voice: glottal pulses (pitch = key pitches in Hz, interpolated) with vocal fry and
    breath noise, shaped by three formants; the vowel glides a little towards the open "ah"."""
    n = int(SR * sec)
    tt = np.arange(n) / SR
    f0 = np.interp(tt, np.linspace(0, sec, len(pitch)), pitch)
    f0 = f0 * (1 + 0.012 * rng.standard_normal(n).cumsum() / np.sqrt(n) * 8)       # slow pitch drift
    if wobble:
        f0 = f0 * (1 + 0.02 * np.sin(2 * np.pi * wobble * tt))
    ph = np.cumsum(f0) / SR
    saw = 2.0 * (ph % 1.0) - 1.0
    pulse = saw - 0.5 * np.roll(saw, 1)                                              # a glottal-like, steep falling edge
    fry_gate = 1.0 - fry * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 27 * tt + rng.uniform(0, 6))))   # creaky amplitude pulses
    src = pulse * fry_gate + breath * rng.standard_normal(n) * 0.6
    f1, f2, f3 = (f * tract for f in VOWELS[vowel])          # tract 1.17: a woman's shorter vocal tract
    glide = np.linspace(0, 1, n) ** 1.5
    a1, a2, a3 = (f * tract for f in VOWELS["ah"])
    out = (resonate(src, f1 + (a1 - f1) * 0.25 * glide, 90) * 1.0
           + resonate(src, f2 + (a2 - f2) * 0.25 * glide, 110) * 0.7
           + resonate(src, f3, 160) * 0.35)
    amp = env(n, attack, decay, 0.0) * np.where(tt > sec - 0.06, (sec - tt) / 0.06, 1.0)
    return out * amp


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

    # --- cars (step 7a): seamless loops use periodic noise (random phases on an exact FFT grid) ---
    def periodic_noise(sec, lo, hi, slope=0.0):
        n = int(SR * sec)
        spec = np.zeros(n // 2 + 1, dtype=complex)
        fr = np.fft.rfftfreq(n, 1 / SR)
        sel = (fr >= lo) & (fr <= hi)
        spec[sel] = np.exp(1j * rng.uniform(0, 2 * np.pi, sel.sum())) * (np.maximum(fr[sel], 1.0) ** slope)
        return np.fft.irfft(spec, n)

    # engine: harmonics of 46 Hz (a 2 s loop is a whole number of cycles) and a warm rumble
    sec = 2.0
    tt = t(sec)
    eng = sum(a * np.sin(2 * np.pi * 46 * k * tt + k) for k, a in [(1, 1.0), (2, 0.8), (3, 0.55), (4, 0.4), (5, 0.3), (6, 0.2), (8, 0.12)])
    eng *= 1 + 0.25 * np.sin(2 * np.pi * 23 * tt)   # the firing pulses
    eng += 1.6 * periodic_noise(sec, 40, 400, -0.3) / np.max(np.abs(periodic_noise(sec, 40, 400, -0.3)) + 1e-9)
    save("engine_loop", eng, gain=0.8, loop=True)
    # tyre squeal: a loud band of noise around 1.6 kHz with a slow wobble
    sec = 1.6
    tt = t(sec)
    sq = periodic_noise(sec, 1100, 2600)
    sq = sq / np.max(np.abs(sq)) * (0.7 + 0.3 * np.sin(2 * np.pi * 5 * tt))
    save("tyre_skid_loop", sq, gain=0.8, loop=True)
    # horn: two notes (a minor third apart) with edge, a short honk
    sec = 0.55
    n = int(SR * sec)
    tt = t(sec)
    horn = sum(a * np.sin(2 * np.pi * f * k * tt) for f in (415, 523) for k, a in [(1, 1.0), (2, 0.5), (3, 0.35), (4, 0.2)])
    save("car_horn", np.tanh(1.8 * horn) * np.minimum(tt / 0.012, 1.0) * np.where(tt > sec - 0.06, (sec - tt) / 0.06, 1.0))
    # crash: a crunch of metal and glass on a low thud
    sec = 1.3
    n = int(SR * sec)
    tt = t(sec)
    crunch = band(rng.standard_normal(n), 300, 5000) * env(n, 0.001, 0.12) * 2.5
    glass = ring(sec, [(2200, 1), (3100, 0.7), (4300, 0.5), (5900, 0.3)], 0.25) * env(n, 0.001, 0.4) * 0.5
    save("car_crash", crunch + glass + 1.2 * np.pad(thud(0.6, 120, 40, 800), (0, n - int(SR * 0.6))))
    save("car_door", np.pad(thud(0.35, 200, 70, 1800), (0, int(SR * 0.4) - int(SR * 0.35))) + 0.3 * highpass(rng.standard_normal(int(SR * 0.4)), 2500) * env(int(SR * 0.4), 0.001, 0.03))

    # --- the city and its people (step 6a): seamless loops ---
    sec = 12.0
    n = int(SR * sec)
    tt = t(sec)
    # city: a deep traffic hum, distant engines, now and then a far siren-like swell
    hum = periodic_noise(sec, 30, 220, -0.6)
    wash = periodic_noise(sec, 220, 1800, -1.0)
    swell = 0.5 + 0.5 * np.sin(2 * np.pi * (1 / sec) * 2 * tt)
    city = hum / np.max(np.abs(hum)) + 0.6 * wash / np.max(np.abs(wash)) * swell
    save("city_loop", city, gain=0.7, loop=True)
    # crowd: murmur, many voices as noise shaped around vowel formants, with a slow chatter wobble
    sec = 12.0
    n = int(SR * sec)
    tt = t(sec)
    crowd = np.zeros(n)
    for centre, w in [(500, 160), (1500, 300), (2500, 400)]:
        b = periodic_noise(sec, centre - w, centre + w)
        crowd += b / np.max(np.abs(b)) * (0.6 + 0.4 * np.sin(2 * np.pi * int(rng.integers(4, 8)) * tt + rng.uniform(0, 6)))   # whole cycles: the loop wraps cleanly
    crowd *= 0.7 + 0.3 * np.sin(2 * np.pi * (2 / sec) * tt)
    save("crowd_loop", crowd, gain=0.7, loop=True)
    # rift: the soft lock-on when a swap target is selected
    sec = 0.22
    save("rift_select", (np.sin(2 * np.pi * 660 * t(sec)) + 0.6 * np.sin(2 * np.pi * 990 * t(sec))) * env(int(SR * sec), 0.005, 0.06), gain=0.5)
    # real-sounding male voices (formant synthesis: glottal source through vocal-tract resonators)
    for i, (f0, vow) in enumerate([(118, "uh"), (104, "oh"), (128, "uh")]):
        save("pain_grunt" if i == 0 else f"pain_grunt_{i + 1}", voice(0.28 + 0.04 * i, [f0 * 1.05, f0 * 0.82], vow, breath=0.45, fry=0.5, attack=0.012, decay=0.11))
    for i, (f0, vow) in enumerate([(100, "oh"), (92, "ah")]):
        save("pain_groan" if i == 0 else f"pain_groan_{i + 1}", voice(1.0 + 0.2 * i, [f0 * 1.1, f0 * 0.95, f0 * 0.78], vow, breath=0.35, fry=0.7, attack=0.08, decay=0.55, wobble=3.5))
    for i, f0 in enumerate([135, 150, 125]):   # a startled man's shout, low (a real shout, not a squeal)
        save("ped_yell" if i == 0 else f"ped_yell_{i + 1}", voice(0.6, [f0 * 0.95, f0 * 1.12, f0 * 0.9], "ah", breath=0.3, fry=0.15, attack=0.03, decay=0.3))
    # women: higher pitch, shorter vocal tract, less creak
    for i, (f0, vow) in enumerate([(225, "uh"), (205, "ah"), (240, "uh")]):
        save("pain_grunt_f" if i == 0 else f"pain_grunt_f_{i + 1}", voice(0.26 + 0.04 * i, [f0 * 1.08, f0 * 0.8], vow, breath=0.55, fry=0.15, attack=0.012, decay=0.11, tract=1.17))
    for i, f0 in enumerate([390, 430, 360]):
        save("ped_scream" if i == 0 else f"ped_scream_{i + 1}", voice(0.75, [f0 * 0.85, f0 * 1.15, f0 * 1.1, f0 * 0.8], "ah", breath=0.4, fry=0.0, attack=0.04, decay=0.45, wobble=6.0, tract=1.17))
    # romance: a chime when they grow closer, a heartbeat, a kiss, a woman's short "mm"/"hm" and giggle
    sec = 1.6
    y = np.zeros(int(SR * sec))
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        n0 = int(SR * 0.09 * k)
        tt = t(sec)[:len(y) - n0]
        y[n0:] += (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(4 * np.pi * f * tt)) * np.exp(-tt / 0.45) * np.minimum(tt / 0.006, 1)
    save("love_up", y, gain=0.5)
    sec = 3.2
    tt = t(sec)
    y = np.zeros(len(tt))
    for beat in range(4):
        for off, v in ((0.0, 1.0), (0.24, 0.65)):
            u = tt - 0.05 - beat * 0.8 - off
            y += v * np.where(u > 0, np.sin(2 * np.pi * 52 * u) * np.exp(-np.maximum(u, 0) / 0.05) * np.minimum(np.maximum(u, 0) / 0.008, 1), 0)
    save("heartbeat", y, gain=0.7)
    n = int(SR * 0.22)
    y = band(rng.standard_normal(n), 900, 3800) * env(n, 0.05, 0.03) + 0.0
    y[int(n * 0.55):int(n * 0.55) + 90] += np.linspace(2.5, 0, 90) * rng.standard_normal(90)
    save("kiss", y, gain=0.4)
    for i, (f0, up, vow) in enumerate([(205, 1.15, "uh"), (220, 0.86, "oh"), (198, 1.05, "ah")]):
        save("talk_f" if i == 0 else f"talk_f_{i + 1}", voice(0.3 + 0.05 * i, [f0, f0 * 1.06, f0 * up], vow, breath=0.35, fry=0.05, attack=0.05, decay=0.14, tract=1.17), gain=0.6)
    for i, f0 in enumerate([330, 300]):
        parts = [voice(0.12, [f0 * (1.1 - 0.06 * k), f0 * (0.95 - 0.06 * k)], "ah", breath=0.6, fry=0.0, attack=0.02, decay=0.05, tract=1.17) * (1 - 0.15 * k) for k in range(4)]
        save("giggle_f" if i == 0 else f"giggle_f_{i + 1}", np.concatenate([np.concatenate([q, np.zeros(int(SR * 0.04))]) for q in parts]), gain=0.55)
    # story: a crack tearing open, its hum, its closing; a boss gathering; titles, tasks and voices
    sec = 1.6
    n = int(SR * sec)
    tt = t(sec)
    tear = band(rng.standard_normal(n), 300, 5000) * np.exp(-tt / 0.35) * (1 + 0.8 * np.sign(np.sin(2 * np.pi * 37 * tt)))
    low = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-tt / 0.6) + 28) / SR) * np.exp(-tt / 0.7)
    save("crack_open", tear / np.max(np.abs(tear)) * 0.6 + low, gain=0.8)
    sec = 6.0
    tt = t(sec)
    hum = sum(a * np.sin(2 * np.pi * f * tt) for f, a in ((55, 1.0), (58, 0.8), (82.5, 0.4), (117, 0.25)))   # whole cycles in 6 s
    whisper = periodic_noise(sec, 1500, 4200)
    save("crack_loop", hum + 0.7 * whisper / np.max(np.abs(whisper)) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.5 * tt)), gain=0.5, loop=True)
    sec = 0.9
    tt = t(sec)
    y = np.sin(2 * np.pi * np.cumsum(120 + 700 * tt / sec) / SR) * (tt / sec) ** 2
    y += 0.4 * band(rng.standard_normal(len(tt)), 800, 6000) * (tt / sec) ** 3
    y[-int(SR * 0.02):] *= np.linspace(1, 0, int(SR * 0.02))
    save("crack_close", y, gain=0.6)
    sec = 1.2
    tt = t(sec)
    save("grief_charge", np.sin(2 * np.pi * np.cumsum(70 + 160 * (tt / sec) ** 2) / SR) * (tt / sec) * (0.7 + 0.3 * np.sin(2 * np.pi * 14 * tt)) * np.minimum((sec - tt) / 0.03, 1), gain=0.7)
    sec = 3.0
    tt = t(sec)
    save("title_hit", (np.sin(2 * np.pi * 41 * tt) + 0.6 * np.sin(2 * np.pi * 61.7 * tt) + 0.25 * np.sin(2 * np.pi * 123.5 * tt)) * np.exp(-tt / 0.9) * np.minimum(tt / 0.004, 1), gain=0.8)
    def bells(notes, gap, ring, sec):
        out = np.zeros(int(SR * sec))
        for k, f in enumerate(notes):
            n0 = int(SR * gap * k)
            u = t(sec)[:len(out) - n0]
            out[n0:] += (np.sin(2 * np.pi * f * u) + 0.25 * np.sin(4.01 * np.pi * f * u)) * np.exp(-u / ring) * np.minimum(u / 0.005, 1)
        return out
    save("task_done", bells([392, 587.3], 0.11, 0.25, 0.9), gain=0.45)
    save("task_fail", bells([233.1, 174.6], 0.16, 0.22, 0.9), gain=0.5)
    save("clue", bells([880, 1318.5], 0.06, 0.12, 0.5), gain=0.35)
    save("mission_done", bells([293.7, 440, 587.3, 740], 0.16, 0.7, 2.6), gain=0.5)
    for i, (f0, up, vow) in enumerate([(108, 1.12, "uh"), (116, 0.88, "oh"), (102, 1.04, "ah")]):
        save("talk_m" if i == 0 else f"talk_m_{i + 1}", voice(0.32 + 0.05 * i, [f0, f0 * 1.05, f0 * up], vow, breath=0.3, fry=0.25, attack=0.04, decay=0.14), gain=0.6)
    for i, f0 in enumerate([52, 47]):
        save("shade_talk" if i == 0 else f"shade_talk_{i + 1}", voice(1.1, [f0 * 1.2, f0, f0 * 0.9], "oh", breath=0.9, fry=0.8, attack=0.2, decay=0.5, wobble=5.0), gain=0.6)
    sec = 2.0
    n = int(SR * sec)
    tt = t(sec)
    claps = np.zeros(n)
    for _ in range(140):
        a = int(rng.uniform(0, 1.6) * SR)
        m = int(SR * 0.012)
        claps[a:a + m] += rng.standard_normal(m) * np.exp(-np.arange(m) / (m / 4)) * rng.uniform(0.3, 1)
    cheer = band(rng.standard_normal(n), 500, 2200) * np.minimum(tt / 0.2, 1) * np.exp(-tt / 0.8)
    save("crowd_cheer", claps / np.max(np.abs(claps)) + 0.5 * cheer / np.max(np.abs(cheer)), gain=0.5)
    # a car hitting somebody: a dull body blow, bending dent
    for i in range(3):
        sec = 0.6
        tt = t(sec)
        blow_low = np.sin(2 * np.pi * np.cumsum((95 + 12 * i) * np.exp(-tt / 0.08) + 42) / SR) * np.exp(-tt / 0.12)
        blow_top = band(rng.standard_normal(len(tt)), 250, 1800) * np.exp(-tt / 0.03)
        dent = sum(np.sin(2 * np.pi * f * (1 + 0.03 * i) * tt) * np.exp(-tt / d) for f, d in ((310, 0.12), (505, 0.09), (790, 0.06)))
        save("car_hit_body" if i == 0 else f"car_hit_body_{i + 1}", blow_low + 0.7 * blow_top / np.max(np.abs(blow_top)) + 0.18 * dent, gain=0.85)
    # phone: a buzz on wood, a ring; his slow heart; rain (a loop)
    tt = t(0.9)
    save("phone_buzz", np.sign(np.sin(2 * np.pi * 158 * tt)) * (np.sin(2 * np.pi * 26 * tt) * 0.3 + 0.7) * ((tt < 0.34) | ((tt > 0.5) & (tt < 0.84))) + 0.3 * lowpass(rng.standard_normal(len(tt)), 500) * (tt < 0.84), gain=0.35)
    tt = t(1.6)
    gate = ((tt % 0.8) < 0.42).astype(float)
    save("phone_ring", (np.sin(2 * np.pi * 1046 * tt) + 0.8 * np.sin(2 * np.pi * 1318 * tt) + 0.3 * np.sin(2 * np.pi * 2093 * tt)) * gate * np.exp(-(tt % 0.8) / 0.25), gain=0.3)
    tt = t(3.2)
    slow = np.zeros(len(tt))
    for k, at_ in enumerate((0.05, 0.3, 2.1, 2.4)):
        d = np.maximum(tt - at_, 0)
        slow += (tt >= at_) * np.sin(2 * np.pi * (46 + 26 * np.exp(-d / 0.05)) * d) * np.exp(-d / 0.13) * (1.0 if k % 2 == 0 else 0.7)
    save("heart_slow", slow, gain=0.85)
    n = int(SR * 4)
    drops = np.zeros(n)
    for _ in range(1500):
        a = rng.integers(0, n)
        m = int(SR * rng.uniform(0.002, 0.006))
        drops[(a + np.arange(m)) % n] += rng.standard_normal(m) * np.hanning(m) * rng.uniform(0.2, 1.0) ** 2
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    hiss = np.fft.irfft(spec * np.exp(-((np.log(f + 1) - np.log(3200)) ** 2) / 1.6), n)
    save("rain_loop", hiss / np.max(np.abs(hiss)) + 0.5 * drops / np.max(np.abs(drops)), gain=0.6, loop=True)
    # thunder far away only rolls (near by: thunder_strike)
    for nm, sec in (("thunder_far", 7.5),):
        tt = t(sec)
        roll = np.zeros(len(tt))
        for k in range(16):
            at_ = rng.uniform(0.05, sec * 0.55) if k else 0.02
            d = np.maximum(tt - at_, 0)
            roll += (tt >= at_) * band(rng.standard_normal(len(tt)), 28, rng.uniform(90, 260)) * np.minimum(d / 0.05, 1) * np.exp(-d / rng.uniform(0.35, 1.1)) * np.exp(-at_ / 2.2)
        y = roll / np.max(np.abs(roll))
        save(nm, y * np.minimum((sec - tt) / 1.0, 1), gain=0.9)

    country()


def country():
    """The countryside: hooves, a whistle, oars, an axe, a camera, milk in a bucket."""
    for i in range(3):
        y = thud(0.16, 190 + 25 * i, 70, 1500 + 300 * i)
        save("hoof" + ("" if i == 0 else f"_{i + 1}"), y, gain=0.8)
    # two fingers in the mouth: up, a break, and down again
    tt = t(1.0)
    f = np.interp(tt, [0, 0.16, 0.34, 0.40, 0.58, 0.95], [1500, 2350, 2300, 1700, 2500, 1500])
    y = np.sin(2 * np.pi * np.cumsum(f) / SR + 0.25 * np.sin(2 * np.pi * 38 * tt))
    y = y * np.clip(tt / 0.03, 0, 1) * (1 - 0.92 * bell(len(tt), 0.385, 0.03)) * np.clip((0.97 - tt) / 0.12, 0, 1)
    save("whistle", y + 0.06 * highpass(rng.standard_normal(len(tt)), 2000) * np.abs(y), gain=0.6)
    for i in range(2):   # a blade that goes in, and drops from it
        tt = t(0.75)
        w = band(rng.standard_normal(len(tt)), 260, 1900 + 500 * i) * np.clip(tt / 0.05, 0, 1) * np.exp(-tt / 0.17)
        for _ in range(9):
            a = rng.uniform(0.15, 0.6)
            d = np.maximum(tt - a, 0)
            w += 0.12 * (tt >= a) * np.sin(2 * np.pi * (rng.uniform(700, 1500) + 2600 * d) * d) * np.exp(-d / 0.022)
        save("splash" + ("" if i == 0 else "_2"), w, gain=0.7)
    y = ring(0.35, [(320, 1.0), (510, 0.8), (870, 0.5), (1450, 0.25)], 0.05) + 1.2 * thud(0.35, 260, 110, 3800)
    save("chop", y, gain=0.9)
    tt = t(0.22)   # shutter: two clicks
    y = highpass(rng.standard_normal(len(tt)), 1800) * (np.exp(-tt / 0.006) + 0.8 * (tt > 0.09) * np.exp(-np.maximum(tt - 0.09, 0) / 0.01))
    save("shutter", y, gain=0.6)
    tt = t(0.42)
    y = band(rng.standard_normal(len(tt)), 900, 3600) * bell(len(tt), 0.14, 0.09)
    save("milk", y, gain=0.45)
    tt = t(0.9)   # a horse blows through its nose
    y = band(rng.standard_normal(len(tt)), 180, 1500) * np.clip(tt / 0.05, 0, 1) * np.exp(-tt / 0.28) * (0.55 + 0.45 * np.sin(2 * np.pi * 23 * tt))
    save("snort", y, gain=0.7)


def home():
    """The flat: four chords on a guitar, a pan, a needle on a record, a roller on a wall."""
    chords = [[110.0, 164.8, 220.0, 261.6, 329.6], [87.3, 130.8, 174.6, 220.0, 261.6, 349.2],
              [130.8, 164.8, 196.0, 261.6, 329.6], [98.0, 123.5, 146.8, 196.0, 246.9, 392.0]]
    for k, chord in enumerate(chords):
        n = int(SR * 2.6)
        y = np.zeros(n)
        for s, f in enumerate(chord):   # plucked strings (Karplus-Strong), one after the other
            size = int(SR / f)
            string = lowpass(rng.uniform(-1, 1, size), 3200)
            out = np.zeros(n)
            start = int(SR * 0.022 * s)
            for i in range(n - start):
                a = string[i % size]
                out[start + i] = a
                string[i % size] = 0.4985 * (a + string[(i + 1) % size])
            y += out * (1.0 if f > 105 else 0.8)
        y = y + 0.5 * band(y, 90, 240)
        save("chord_" + "afcg"[k], y * np.linspace(1, 0.2, n), gain=0.7)
    tt = t(1.6)   # batter in a hot pan
    y = highpass(rng.standard_normal(len(tt)), 2500) * (0.35 + 0.65 * np.exp(-tt / 0.4))
    for _ in range(40):
        a = rng.uniform(0, 1.5)
        y += 3.0 * (tt >= a) * np.exp(-np.maximum(tt - a, 0) / 0.002) * rng.uniform(-1, 1)
    save("sizzle", y * np.clip(tt / 0.03, 0, 1) * np.clip((1.6 - tt) / 0.5, 0, 1), gain=0.45)
    tt = t(1.0)   # the needle comes down
    y = 0.05 * highpass(rng.standard_normal(len(tt)), 1200) + 0.8 * thud(1.0, 140, 60, 900)[:len(tt)] * (tt < 0.2)
    for a in [0.12, 0.31, 0.38, 0.62, 0.81]:
        y += 0.5 * (tt >= a) * np.exp(-np.maximum(tt - a, 0) / 0.0015)
    save("needle", y, gain=0.5)
    tt = t(0.9)   # wet paint under a roller
    y = band(rng.standard_normal(len(tt)), 500, 3000) * bell(len(tt), 0.45, 0.2) * (0.7 + 0.3 * np.sin(2 * np.pi * 17 * tt))
    save("roller", y, gain=0.35)


def boss():
    """The big fights: a perfect block, a broken stance, the ground, a tower that rises and falls."""
    tt = t(0.9)
    y = ring(0.9, [(1870, 1), (2790, 0.8), (4210, 0.5), (6350, 0.25)], 0.22) + 0.7 * np.pad(thud(0.25, 220, 90, 2500), (0, len(tt) - int(SR * 0.25)))
    save("parry", y, gain=0.8)
    tt = t(1.4)
    crack = highpass(rng.standard_normal(len(tt)), 1500) * np.exp(-tt / 0.05)
    y = crack + 1.2 * np.pad(thud(0.8, 130, 32, 700), (0, len(tt) - int(SR * 0.8))) + 0.5 * ring(1.4, [(620, 1), (930, 0.7), (1410, 0.4)], 0.5)
    save("stance_break", y, gain=0.85)
    tt = t(2.2)   # a low horn of many voices, and the air is pulled in
    y = sum(np.sin(2 * np.pi * f * tt + 2.0 * np.sin(2 * np.pi * 5.1 * tt + f)) / (i + 1) for i, f in enumerate([55, 82.5, 110.6, 164, 221]))
    y = y * np.clip(tt / 0.25, 0, 1) * np.clip((2.2 - tt) / 1.2, 0, 1) + 0.5 * whoosh(2.2, 120, 900, 0.3)
    save("boss_turn", y, gain=0.85)
    tt = t(0.8)
    y = 1.2 * thud(0.8, 95, 30, 500) + 0.5 * band(rng.standard_normal(len(tt)), 200, 1400) * np.exp(-tt / 0.12)
    save("boss_hit", y, gain=0.85)
    tt = t(1.8)
    y = band(rng.standard_normal(len(tt)), 40, 320) * (0.7 + 0.3 * np.sin(2 * np.pi * 9 * tt)) * np.clip(tt / 0.3, 0, 1) * np.clip((1.8 - tt) / 0.6, 0, 1)
    save("tower_rise", y, gain=0.75)
    tt = t(2.6)
    y = 1.4 * np.pad(thud(1.4, 80, 24, 400), (0, len(tt) - int(SR * 1.4))) + band(rng.standard_normal(len(tt)), 150, 2600) * np.exp(-tt / 0.45)
    for _ in range(26):   # bricks and glass
        a = rng.uniform(0.1, 1.8)
        y += 0.5 * (tt >= a) * np.exp(-np.maximum(tt - a, 0) / 0.02) * np.sin(2 * np.pi * rng.uniform(700, 4200) * tt)
    save("tower_fall", y, gain=0.9)


if __name__ == "__main__":
    import sys
    {"country": country, "home": home, "boss": boss}.get((sys.argv[1:] or [""])[0], main)()
