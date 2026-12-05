class_name HazoOre
extends RefCounted

enum { NONE, QUARTZ, PYRITE }

const QUARTZ_CELL := 0.28
const PYRITE_CELL := 0.22
const QUARTZ_CUT := 0.78
const PYRITE_CUT := 0.80
const M32 := 0xFFFFFFFF

static func _hash(x: int, y: int, z: int, seed: int) -> int:
	var h := (((x * 73856093) & M32) ^ ((y * 19349663) & M32) ^ ((z * 83492791) & M32) ^ seed) & M32
	h ^= h >> 16
	h = (h * 2146121005) & M32
	h ^= h >> 15
	h = (h * 2221713035) & M32
	h ^= h >> 16
	return h

static func _corner(x: int, y: int, z: int, seed: int) -> float:
	return float(_hash(x, y, z, seed) & 16777215) / 16777215.0

static func noise(p: Vector3, seed: int) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector3(3, 3, 3) - 2.0 * f)
	var cx := int(i.x)
	var cy := int(i.y)
	var cz := int(i.z)
	var x00 := lerpf(_corner(cx, cy, cz, seed), _corner(cx + 1, cy, cz, seed), u.x)
	var x10 := lerpf(_corner(cx, cy + 1, cz, seed), _corner(cx + 1, cy + 1, cz, seed), u.x)
	var x01 := lerpf(_corner(cx, cy, cz + 1, seed), _corner(cx + 1, cy, cz + 1, seed), u.x)
	var x11 := lerpf(_corner(cx, cy + 1, cz + 1, seed), _corner(cx + 1, cy + 1, cz + 1, seed), u.x)
	return lerpf(lerpf(x00, x10, u.y), lerpf(x01, x11, u.y), u.z)

static func at(world: Vector3) -> int:
	if noise(world / QUARTZ_CELL, 1) > QUARTZ_CUT:
		return QUARTZ
	if noise(world / PYRITE_CELL, 2) > PYRITE_CUT:
		return PYRITE
	return NONE

static func at_hit(point: Vector3, dir: Vector3) -> int:
	for d in [0.0, 0.04, -0.04]:
		var o := at(point + dir * d)
		if o != NONE:
			return o
	return NONE
