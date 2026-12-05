@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	var skeleton := _find_skeleton(scene)
	if skeleton == null:
		push_warning("cnt_post_import: no Skeleton3D found; rest pose left alone.")
		return scene
	var hips := skeleton.find_bone(&"Hips")
	if hips < 0:
		push_warning("cnt_post_import: no 'Hips' bone; rest pose left alone.")
		return scene

	var sole_y := _lowest_mesh_point(skeleton)
	if is_inf(sole_y):
		return scene

	var rest: Transform3D = skeleton.get_bone_rest(hips)
	rest.origin.y -= sole_y
	skeleton.set_bone_rest(hips, rest)
	skeleton.reset_bone_poses()
	print("cnt_post_import: lifted rest pose by %.3f m so the soles sit at y=0." % -sole_y)
	return scene

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null

func _lowest_mesh_point(skeleton: Skeleton3D) -> float:
	var lowest := INF
	for c in skeleton.get_children():
		if c is MeshInstance3D:
			var mesh: Mesh = (c as MeshInstance3D).mesh
			if mesh == null:
				continue
			var ab: AABB = mesh.get_aabb()
			for i in 8:
				lowest = minf(lowest, ab.get_endpoint(i).y)
	return lowest
