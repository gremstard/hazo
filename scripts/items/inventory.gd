class_name HazoInventory
extends RefCounted

enum Place { HOTBAR, BAG }

const BASE_HOTBAR := 2
const BASE_BAG := 6

var hotbar: Array = []
var bag: Array = []

signal changed

func _init() -> void:
	resize(BASE_HOTBAR, BASE_BAG)

func slots(c: int) -> Array:
	return hotbar if c == Place.HOTBAR else bag

func resize(hotbar_size: int, bag_size: int) -> Array:
	var spilled := []
	for pair in [[hotbar, hotbar_size], [bag, bag_size]]:
		var a: Array = pair[0]
		var n: int = pair[1]
		while a.size() > n:
			var s: Dictionary = a.pop_back()
			if not s.is_empty():
				spilled.append(s)
		while a.size() < n:
			a.append({})
	changed.emit()
	return spilled

func add(id: StringName, count: int) -> int:
	if not HazoItems.exists(id) or count <= 0:
		return count
	var first := Place.HOTBAR if HazoItems.prefers_hotbar(id) else Place.BAG
	var second := Place.BAG if first == Place.HOTBAR else Place.HOTBAR
	var left := count
	for c in [first, second]:
		left = _fill_stacks(slots(c), id, left)
	for c in [first, second]:
		left = _fill_empty(slots(c), id, left)
	if left != count:
		changed.emit()
	return left

func _fill_stacks(a: Array, id: StringName, left: int) -> int:
	var cap := HazoItems.max_stack(id)
	for s in a:
		if left <= 0:
			break
		if not s.is_empty() and s["id"] == id and int(s["n"]) < cap:
			var put := mini(cap - int(s["n"]), left)
			s["n"] = int(s["n"]) + put
			left -= put
	return left

func _fill_empty(a: Array, id: StringName, left: int) -> int:
	var cap := HazoItems.max_stack(id)
	for i in a.size():
		if left <= 0:
			break
		if a[i].is_empty():
			var put := mini(cap, left)
			a[i] = {"id": id, "n": put}
			left -= put
	return left

func fits(id: StringName, count: int) -> bool:
	var cap := HazoItems.max_stack(id)
	var room := 0
	for a in [hotbar, bag]:
		for s in a:
			if s.is_empty():
				room += cap
			elif s["id"] == id:
				room += cap - int(s["n"])
	return room >= count

func move(fc: int, fi: int, tc: int, ti: int, count: int = 0) -> bool:
	var fa := slots(fc)
	var ta := slots(tc)
	if fi < 0 or fi >= fa.size() or ti < 0 or ti >= ta.size():
		return false
	if fc == tc and fi == ti:
		return false
	var src: Dictionary = fa[fi]
	if src.is_empty():
		return false
	var n: int = int(src["n"]) if count <= 0 else mini(count, int(src["n"]))
	var dst: Dictionary = ta[ti]
	if dst.is_empty():
		ta[ti] = {"id": src["id"], "n": n}
		_take_from(fa, fi, n)
	elif dst["id"] == src["id"]:
		var put := mini(HazoItems.max_stack(src["id"]) - int(dst["n"]), n)
		if put <= 0:
			return false
		dst["n"] = int(dst["n"]) + put
		_take_from(fa, fi, put)
	else:
		if n != int(src["n"]):
			return false
		fa[fi] = dst
		ta[ti] = src
	changed.emit()
	return true

func take(c: int, i: int, count: int = 0) -> Dictionary:
	var a := slots(c)
	if i < 0 or i >= a.size() or a[i].is_empty():
		return {}
	var id: StringName = a[i]["id"]
	var n: int = int(a[i]["n"]) if count <= 0 else mini(count, int(a[i]["n"]))
	_take_from(a, i, n)
	changed.emit()
	return {"id": id, "n": n}

func _take_from(a: Array, i: int, n: int) -> void:
	a[i]["n"] = int(a[i]["n"]) - n
	if int(a[i]["n"]) <= 0:
		a[i] = {}

func count_of(id: StringName) -> int:
	var total := 0
	for a in [hotbar, bag]:
		for s in a:
			if not s.is_empty() and s["id"] == id:
				total += int(s["n"])
	return total

func to_wire() -> Array:
	return [_pack(hotbar), _pack(bag)]

static func _pack(a: Array) -> Array:
	var out := []
	for s in a:
		out.append([] if s.is_empty() else [str(s["id"]), int(s["n"])])
	return out

func from_wire(w: Array) -> void:
	if w.size() != 2:
		return
	hotbar = _unpack(w[0])
	bag = _unpack(w[1])
	changed.emit()

static func _unpack(a: Array) -> Array:
	var out := []
	for s in a:
		out.append({} if (s as Array).is_empty() else {"id": StringName(s[0]), "n": int(s[1])})
	return out
