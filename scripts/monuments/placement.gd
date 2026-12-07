@tool
class_name HazoMonumentPlacement
extends RefCounted

static func place(root: Node3D, origin: Vector3, dir: Vector3, box: AABB, rot: float,
		level: float, snap: float, skip: Node = null) -> Variant:
	var inv := root.global_transform.affine_inverse()
	var o := inv * origin
	var d := (inv.basis * dir).normalized()
	var best := INF
	var hit := Vector3.ZERO
	var normal := Vector3.UP
	var target := AABB()
	if absf(d.y) > 0.0001:
		var t := (level - o.y) / d.y
		if t > 0.0:
			best = t
			hit = o + d * t
			hit.y = level
	for p in root.find_children("*", "HazoMonumentPiece", true, false):
		var piece := p as Node3D
		if piece == skip:
			continue
		var b := (inv * piece.global_transform) * box_of(piece)
		var h: Variant = b.intersects_ray(o, d)
		if h == null:
			continue
		var hp: Vector3 = h
		var dist := o.distance_to(hp)
		if dist < best:
			best = dist
			hit = hp
			target = b
			normal = face(b, hp)
	if best == INF:
		return null
	var g := Transform3D(Basis(Vector3.UP, deg_to_rad(rot)), Vector3.ZERO) * box
	var pos := hit
	if target.size != Vector3.ZERO:
		if normal.y > 0.5:
			pos.y = target.end.y
		elif normal.y < -0.5:
			pos.y = target.position.y - g.size.y
		else:
			pos.y = target.position.y
			if normal.x > 0.5:
				pos.x = target.end.x - g.position.x
			elif normal.x < -0.5:
				pos.x = target.position.x - g.end.x
			elif normal.z > 0.5:
				pos.z = target.end.z - g.position.z
			else:
				pos.z = target.position.z - g.end.z
	if snap > 0.0:
		if absf(normal.x) < 0.5:
			pos.x = snappedf(pos.x, snap)
		if absf(normal.z) < 0.5:
			pos.z = snappedf(pos.z, snap)
	return pos

static func face(b: AABB, p: Vector3) -> Vector3:
	var e := 0.01
	if absf(p.y - b.end.y) < e:
		return Vector3.UP
	if absf(p.y - b.position.y) < e:
		return Vector3.DOWN
	if absf(p.x - b.end.x) < e:
		return Vector3.RIGHT
	if absf(p.x - b.position.x) < e:
		return Vector3.LEFT
	if absf(p.z - b.end.z) < e:
		return Vector3.BACK
	return Vector3.FORWARD

static func box_of(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := n.global_transform.affine_inverse() if n.is_inside_tree() else Transform3D.IDENTITY
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := (inv * mi.global_transform) if n.is_inside_tree() else mi.transform
		var b := xf * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE) if first else out
