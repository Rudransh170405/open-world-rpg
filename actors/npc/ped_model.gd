class_name PedModel
extends Resource
## One person's body for the shared character scene: a skinned mesh on the avatar's skeleton
## layout with this person's own joint positions (built by tools/anim/build_peds.gd).

@export var mesh: ArrayMesh
@export var skin: Skin
@export var rests: Array[Transform3D] = []   ## local rest per avatar bone
@export var height_scale := 1.0              ## the whole model's scale: gives the person the real height
@export var female := false

## Puts this body on a character instance that isn't in the tree yet (its hurtboxes and
## animation read the skeleton when they start).
func dress(character: Node) -> void:
	var model := character.get_node(^"Model") as Node3D
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for m in sk.get_children():
		if m is MeshInstance3D:
			sk.remove_child(m)
			m.free()
	for b in mini(rests.size(), sk.get_bone_count()):
		sk.set_bone_rest(b, rests[b])
	sk.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = ^".."
	model.scale = model.scale * height_scale
