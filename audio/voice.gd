class_name Voice
extends RefCounted
## Spoken lines: the computer's own speech voices (Windows has them built in), one pitch and speed
## per person, women and men apart when the system says which is which. Where there are none, the
## short generated voice sounds stand in. Off with `enabled` (the journal has the switch).

static var enabled := true
static var _voices: Array = []
static var _asked := false

static func available() -> bool:
	if not _asked:
		_asked = true
		if DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
			for v in DisplayServer.tts_get_voices():
				if String(v.language).to_lower().begins_with("en"):
					_voices.append(v)
	return not _voices.is_empty()

## True when it is really spoken.
static func say(text: String, female: bool, pitch := 1.0, rate := 1.0) -> bool:
	if not enabled or not available():
		return false
	const WOMEN := ["zira", "hazel", "susan", "heera", "jenny", "aria", "sonia", "eva", "linda", "catherine", "female"]
	const MEN := ["david", "mark", "george", "ravi", "james", "guy", "ryan", "richard", "male"]
	var pick: Dictionary = _voices[0]
	for v: Dictionary in _voices:
		var n := String(v.name).to_lower()
		if (WOMEN if female else MEN).any(func(w: String) -> bool: return n.contains(w)):
			pick = v
			break
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, pick.id, 85, clampf(pitch, 0.4, 1.6), clampf(rate, 0.6, 1.5))
	return true

static func hush() -> void:
	if _asked and not _voices.is_empty():
		DisplayServer.tts_stop()
