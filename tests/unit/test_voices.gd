extends TestCase
## Everything that is said has a recording.

const LIST := "user://voice_lines.json"

## The list for tools/audio/make_voices.py.
func test_voice_list() -> bool:
	var all := VoiceLines.all()
	assert_true(all.size() > 2000, "%d lines" % all.size())
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	print("    %d spoken lines -> %s" % [all.size(), ProjectSettings.globalize_path(LIST)])
	return true

func test_everybody_has_a_voice() -> bool:
	var bad := 0
	for l: Array in VoiceLines.all():
		if not Voice.has(StringName(l[0]), l[1]):
			bad += 1
			if bad < 6:
				print("    not recorded: %s: %s" % l)
	assert_eq(bad, 0, "lines without a recording (run tools/audio/make_voices.py)")
	return true
