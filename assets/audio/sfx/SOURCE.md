# Placeholder sound effects

Made for this project by `tools/audio/make_sfx.py` (numpy synthesis, no recordings or samples).
Rebuild: `python3 tools/audio/make_sfx.py`. They are placeholders until the sound step.

## The owner's sounds (2026-12-20, provided by the owner, free for use per the owner)
These replace the generated ones and are not rebuilt by `make_sfx.py`:
- `punch_hit.wav`, `kick_hit.wav` (pitched down 15 %): "Combat Impact" by Universfield (Pixabay, 352458).
- `lightning.wav`: "Lightning Spell" by Dragon Studio (Pixabay, 386163), first 0.12 s of silence trimmed.
- `thunder_strike.wav`, `thunder_strike_2..5.wav`: the five claps of "Thunderclaps (artificial) x5 with reverb" by newlocknew (Freesound 587761), each cut to 6 s with a 1.5 s fade. One is picked at random per strike.
- `explosion.wav` (the bombs): "Small Explosion" by ryansnook (Freesound 110115), trailing silence cut.
All converted to mono 44.1 kHz 16-bit WAV with ffmpeg.
