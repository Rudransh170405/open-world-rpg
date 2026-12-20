class_name PedLook
extends RefCounted
## Gives each pedestrian its own look: a random shirt, trousers, hair, shoes and skin tone, and a
## little height variety, so a crowd made from one body doesn't read as clones.

const SHIRTS: Array[Color] = [Color(0.8, 0.15, 0.15), Color(0.15, 0.4, 0.8), Color(0.2, 0.6, 0.3), Color(0.9, 0.75, 0.2),
		Color(0.5, 0.2, 0.6), Color(0.9, 0.9, 0.9), Color(0.1, 0.1, 0.12), Color(0.9, 0.45, 0.15), Color(0.3, 0.7, 0.75)]
const PANTS: Array[Color] = [Color(0.1, 0.1, 0.15), Color(0.2, 0.25, 0.4), Color(0.35, 0.28, 0.2), Color(0.5, 0.5, 0.5), Color(0.05, 0.05, 0.05)]
const HAIR: Array[Color] = [Color(0.05, 0.04, 0.03), Color(0.25, 0.15, 0.08), Color(0.5, 0.3, 0.12), Color(0.75, 0.65, 0.4), Color(0.55, 0.55, 0.55)]
const SKIN: Array[float] = [0.75, 0.9, 1.0, 1.1, 1.25]   # brightness multiplier of the base skin

static func apply(pawn: Node, rng: RandomNumberGenerator) -> void:
	var shirt := SHIRTS[rng.randi() % SHIRTS.size()]
	var pants := PANTS[rng.randi() % PANTS.size()]
	var hair := HAIR[rng.randi() % HAIR.size()]
	var skin := SKIN[rng.randi() % SKIN.size()]
	for mi: MeshInstance3D in pawn.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.get_parent() is BoneAttachment3D:
			continue
		var n := String(mi.name).to_lower()
		var tint := Color.WHITE
		var set_colour := true
		if n.contains("top") or n.contains("shirt"):
			tint = shirt
		elif n.contains("bottom") or n.contains("pant"):
			tint = pants
		elif n.contains("hair") or n.contains("beard"):
			tint = hair
		elif n.contains("shoe"):
			tint = Color(0.12, 0.1, 0.09)
		elif n.contains("eye") or n.contains("teeth"):
			continue
		else:
			tint = Color(skin, skin, skin)   # body and head
			set_colour = false
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as BaseMaterial3D
			var m: BaseMaterial3D = src.duplicate() if src != null else StandardMaterial3D.new()
			m.albedo_color = tint if set_colour else m.albedo_color * tint
			mi.set_surface_override_material(i, m)
	# Jolt only takes uniform scale on bodies, so the size variety is uniform
	(pawn as Node3D).scale = Vector3.ONE * rng.randf_range(0.93, 1.05)
