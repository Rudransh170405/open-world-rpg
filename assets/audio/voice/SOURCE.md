# Spoken lines

Every line of the story, the women, the street and the narrator, made with
[Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) v1.0 (open voice model, **Apache License 2.0**;
its output is free to use) through [kokoro-onnx](https://github.com/thewh1teagle/kokoro-onnx) (MIT).

Made by `tools/audio/make_voices.py`; which voice speaks for whom is in its `WHO` table. The file
name is the MD5 of `WHO|words`, so a changed line needs a new recording:

    godot --headless --path . --script res://tests/runner.gd -- voices
    python3 tools/audio/make_voices.py <voice_lines.json> kokoro-v1.0.onnx voices-v1.0.bin --clean

All are brought to the same loudness of speech (-18.5 dBFS); `make_voices.py --level` does it for
what is there already.

The folder has a `.gdignore`: Godot doesn't import these, `audio/voice.gd` reads them directly.
