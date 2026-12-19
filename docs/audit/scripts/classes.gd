extends SceneTree
func _initialize() -> void:
	for c in ["TwoBoneIK3D","FABRIK3D","CCDIK3D","SplineIK3D","LookAtModifier3D","RetargetModifier3D","SpringBoneSimulator3D","PhysicalBoneSimulator3D","SkeletonIK3D","AnimationNodeStateMachine","AnimationNodeBlendSpace2D","AreaLight3D","OccluderInstance3D","VisibleOnScreenNotifier3D","NavigationAgent3D","NavigationLink3D","NavigationObstacle3D","NavigationMeshSourceGeometryData3D","AudioStreamInteractive","AudioStreamSynchronized","AudioStreamPlaylist","VehicleBody3D","ShapeCast3D","Decal","FogVolume","GPUParticles3D","GPUParticlesCollisionHeightField3D","LightmapGI","VoxelGI","SDFGIDummy","WorkerThreadPool","ResourceLoader","SubViewport","CompositorEffect","Path3D","PathFollow3D","Curve3D","MultiMeshInstance3D","XRServer"]:
		print(("%-40s" % c), "yes" if ClassDB.class_exists(c) else "NO")
	for s in ["physics/common/physics_interpolation","physics/common/physics_ticks_per_second","physics/common/max_physics_steps_per_frame","rendering/renderer/rendering_method","rendering/occlusion_culling/use_occlusion_culling","rendering/mesh_lod/lod_change/threshold_pixels","physics/jolt_physics_3d/simulation/velocity_steps","rendering/shader_compiler/shader_cache/enabled"]:
		print(("%-60s" % s), ProjectSettings.get_setting(s))
	quit()
