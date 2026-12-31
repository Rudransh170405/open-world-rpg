class_name ShadeLook
extends RefCounted
## The Shades' look (the supernatural enemies): the same body as the player, darkened to a
## smoky violet with a dark-red rim, and glowing red eyes, so they never read as the player.

const BODY_TINT := Color(0.09, 0.07, 0.11)
const RIM := Color(0.8, 0.12, 0.2)
const EYE := Color(1.0, 0.12, 0.08)

## The other half of Cole: himself, only as if he stood in cold water, with a blue light in his eyes.
static func half(pawn: Node) -> void:
	apply(pawn, Color(0.34, 0.45, 0.66), Color(0.12, 0.3, 0.6), Color(0.5, 0.85, 1.0))

static func apply(pawn: Node, tint := BODY_TINT, rim := RIM, eyes := EYE) -> void:
	for mi: MeshInstance3D in pawn.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.get_parent() is BoneAttachment3D:
			continue   # weapons keep their look
		var eye := String(mi.name).to_lower().contains("eye")
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as BaseMaterial3D
			var m: BaseMaterial3D = src.duplicate() if src != null else StandardMaterial3D.new()
			if eye:
				m.albedo_color = eyes
				m.emission_enabled = true
				m.emission = eyes
				m.emission_energy_multiplier = 4.0
			else:
				m.albedo_color = m.albedo_color * tint
				m.rim_enabled = true
				m.rim = 0.5
				m.rim_tint = 0.0
				m.emission_enabled = true
				m.emission = rim * 0.3
				m.emission_energy_multiplier = 0.5
			mi.set_surface_override_material(i, m)
	var glow := OmniLight3D.new()
	glow.name = "ShadeGlow"
	glow.light_color = rim
	glow.light_energy = 0.6
	glow.omni_range = 2.0
	glow.position = Vector3(0, 1.4, 0)
	(pawn as Node3D).add_child(glow)
