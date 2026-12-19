class_name HurtboxRig
extends Node
## Builds a character's hurtboxes on its skeleton at runtime (Architecture §3.7): one
## BoneAttachment3D per listed bone, holding a Hurtbox with a capsule from that bone to the next
## joint (or a sphere for the head). Sizes are in metres; the skeleton's import scale is undone
## so the shapes stay uniformly scaled. Shapes follow the animation through the attachments.

## bone, end joint (bone whose rest origin ends the capsule; "" = sphere), part, radius (m)
const LAYOUT := [
	["mixamorig_Head", "", Hurtbox.Part.HEAD, 0.13],
	["mixamorig_Spine1", "mixamorig_Neck", Hurtbox.Part.TORSO, 0.17],
	["mixamorig_Hips", "mixamorig_Spine1", Hurtbox.Part.TORSO, 0.16],
	["mixamorig_LeftArm", "mixamorig_LeftForeArm", Hurtbox.Part.LIMB, 0.06],
	["mixamorig_LeftForeArm", "mixamorig_LeftHand", Hurtbox.Part.LIMB, 0.05],
	["mixamorig_RightArm", "mixamorig_RightForeArm", Hurtbox.Part.LIMB, 0.06],
	["mixamorig_RightForeArm", "mixamorig_RightHand", Hurtbox.Part.LIMB, 0.05],
	["mixamorig_LeftUpLeg", "mixamorig_LeftLeg", Hurtbox.Part.LIMB, 0.08],
	["mixamorig_LeftLeg", "mixamorig_LeftFoot", Hurtbox.Part.LIMB, 0.065],
	["mixamorig_RightUpLeg", "mixamorig_RightLeg", Hurtbox.Part.LIMB, 0.08],
	["mixamorig_RightLeg", "mixamorig_RightFoot", Hurtbox.Part.LIMB, 0.065],
]

const HEAD_CENTRE_UP := 0.09   ## m from the head bone (top of the neck) to the middle of the head

## Shared by all hurtboxes this rig makes; defaults to the owner's HealthComponent.
@export var health_path: NodePath = ^"../Health"

var hurtboxes: Array[Hurtbox] = []

func _ready() -> void:
	var sk := _skeleton()
	if sk == null:
		push_warning("HurtboxRig: no Skeleton3D under %s" % get_parent().name)
		return
	var health := get_node_or_null(health_path) as HealthComponent
	var s := _world_scale(sk)
	for row: Array in LAYOUT:
		var bone := sk.find_bone(row[0])
		if bone < 0:
			continue
		var att := BoneAttachment3D.new()
		att.name = "Hurt_" + String(row[0]).trim_prefix("mixamorig_")
		att.bone_name = row[0]
		var hb := Hurtbox.new()
		hb.name = "Hurtbox"
		hb.part = row[2]
		hb.health = health
		var shape := CollisionShape3D.new()
		var rest := sk.get_bone_global_rest(bone)
		var radius: float = row[3] / s
		if String(row[1]) == "" or sk.find_bone(row[1]) < 0:
			var sphere := SphereShape3D.new()
			sphere.radius = radius
			shape.shape = sphere
			# head: centre above the bone origin (the head bone sits at the top of the neck)
			shape.position = rest.basis.inverse() * Vector3(0, HEAD_CENTRE_UP / s, 0)
		else:
			var end := sk.get_bone_global_rest(sk.find_bone(row[1])).origin
			var seg := end - rest.origin          # skeleton space
			var cap := CapsuleShape3D.new()
			cap.radius = radius
			cap.height = maxf(seg.length() + radius, radius * 2.0)
			shape.shape = cap
			# capsule axis (local +Y) along the segment, expressed in the bone's rest frame
			var inv := rest.affine_inverse()
			var a := inv * rest.origin
			var b := inv * end
			var y := (b - a).normalized()
			var x := y.cross(Vector3.FORWARD)
			if x.length_squared() < 0.001:
				x = y.cross(Vector3.RIGHT)
			x = x.normalized()
			shape.transform = Transform3D(Basis(x, y, x.cross(y)).orthonormalized(), (a + b) * 0.5)
		hb.add_child(shape)
		att.add_child(hb)
		sk.add_child(att)
		hurtboxes.append(hb)

func _skeleton() -> Skeleton3D:
	var found := get_parent().find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

## World units per skeleton unit (the import's root_scale and any node scale above).
static func _world_scale(sk: Skeleton3D) -> float:
	var s := 1.0
	var n: Node = sk
	while n is Node3D:
		s *= (n as Node3D).scale.x
		n = n.get_parent()
	return absf(s)
