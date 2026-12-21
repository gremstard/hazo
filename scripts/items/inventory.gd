class_name HazoInventory
extends RefCounted

enum Place { HOTBAR, BAG, GEAR }

const BASE_HOTBAR := 2
const BASE_BAG := 6
const GEAR_SLOTS: Array[String] = ["head", "body", "hands", "belt", "legs", "ankles", "feet",
		"visor", "shoulders"]
const SACK_BASE := 16
const EXTERNAL := 15

var hotbar: Array = []
var bag: Array = []
var gear: Array = []
var external: Array = []
var external_rule := Callable()

signal changed

func _init() -> void:
	gear.append({})
	resize(BASE_HOTBAR, BASE_BAG)

func tidy_gear() -> void:
	var worn := gear.filter(func(g): return not g.is_empty())
	worn.sort_custom(func(a, b):
		var ka := [GEAR_SLOTS.find(HazoItems.wear(a["id"])), HazoItems.layer(a["id"])]
		var kb := [GEAR_SLOTS.find(HazoItems.wear(b["id"])), HazoItems.layer(b["id"])]
		return ka < kb)
	gear.clear()
	gear.append_array(worn)
	gear.append({})

func rating() -> float:
	var total := 0.0
	var n := hotbar.size() + bag.size()
	for s in hotbar + bag:
		if not s.is_empty():
			total += HazoItems.rarity(s["id"])
	for g in gear:
		if not g.is_empty():
			total += HazoItems.rarity(g["id"])
			n += 1
	return total / n if n > 0 else 0.0

static func sack_container(place: int, index: int) -> int:
	return SACK_BASE + place * 64 + index

static func sack_of(c: int) -> Array:
	if c < SACK_BASE:
		return []
	return [(c - SACK_BASE) / 64, (c - SACK_BASE) % 64]

func slots(c: int) -> Array:
	match c:
		Place.HOTBAR:
			return hotbar
		Place.BAG:
			return bag
		Place.GEAR:
			return gear
		EXTERNAL:
			return external
	var at := sack_of(c)
	if at.is_empty() or int(at[0]) > Place.BAG:
		return []
	var a := slots(int(at[0]))
	var i := int(at[1])
	if i >= a.size() or a[i].is_empty() or HazoItems.holds(a[i]["id"]) <= 0:
		return []
	return sack_slots(a[i])

static func sack_slots(s: Dictionary) -> Array:
	var n := HazoItems.holds(s["id"])
	if not s.has("c"):
		s["c"] = []
	var c: Array = s["c"]
	while c.size() < n:
		c.append({})
	return c

func sizes() -> Vector2i:
	var hb := BASE_HOTBAR
	var bg := BASE_BAG
	for s in gear:
		if not s.is_empty():
			var d := HazoItems.def(s["id"])
			hb += int(d.get("hotbar", 0))
			bg += int(d.get("bag", 0))
	return Vector2i(hb, bg)

func armor() -> float:
	var a := 0.0
	for s in gear:
		if not s.is_empty():
			a += float(HazoItems.def(s["id"]).get("armor", 0.0))
	return clampf(a, 0.0, 0.8)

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

func fit_to_gear() -> Array:
	tidy_gear()
	var sz := sizes()
	if sz == Vector2i(hotbar.size(), bag.size()):
		return []
	var out := []
	for s in resize(sz.x, sz.y):
		if not put(s):
			out.append(s)
	return out

func add(id: StringName, count: int, metal := "") -> int:
	if not HazoItems.exists(id) or count <= 0:
		return count
	var first := Place.HOTBAR if HazoItems.prefers_hotbar(id) else Place.BAG
	var second := Place.BAG if first == Place.HOTBAR else Place.HOTBAR
	var left := count
	for c in [first, second]:
		left = _fill_stacks(slots(c), id, left, metal)
	for c in [first, second]:
		left = _fill_empty(slots(c), id, left, metal)
	if left != count:
		changed.emit()
	return left

const STATE := ["e", "d", "m", "a", "f", "j", "h", "t", "r"]

static func state_of(s: Dictionary) -> Dictionary:
	var out := {}
	for k in STATE:
		if s.has(k):
			if k in ["e", "a", "j"]:
				out[k] = int(s[k])
			elif k in ["m", "f", "t", "r"]:
				out[k] = str(s[k])
			else:
				out[k] = float(s[k])
	return out

static func same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a["id"] == b["id"] \
			and str(a.get("m", "")) == str(b.get("m", ""))

static func _metal_only(s: Dictionary) -> bool:
	var st := state_of(s)
	return st.size() == 1 and st.has("m") and HazoItems.max_stack(s["id"]) > 1

func put(s: Dictionary) -> bool:
	if s.is_empty():
		return true
	if not s.has("c") and state_of(s).is_empty():
		return add(s["id"], int(s["n"])) == 0
	if not s.has("c") and _metal_only(s):
		return add(s["id"], int(s["n"]), str(s["m"])) == 0
	var first := Place.HOTBAR if HazoItems.prefers_hotbar(s["id"]) else Place.BAG
	for c in [first, Place.BAG if first == Place.HOTBAR else Place.HOTBAR]:
		var a := slots(c)
		var i := a.find({})
		if i >= 0:
			a[i] = s
			changed.emit()
			return true
	return false

func _fill_stacks(a: Array, id: StringName, left: int, metal := "") -> int:
	var cap := HazoItems.max_stack(id)
	for s in a:
		if left <= 0:
			break
		if not s.is_empty() and s["id"] == id and str(s.get("m", "")) == metal and int(s["n"]) < cap:
			var put_n := mini(cap - int(s["n"]), left)
			s["n"] = int(s["n"]) + put_n
			left -= put_n
	return left

func _fill_empty(a: Array, id: StringName, left: int, metal := "") -> int:
	var cap := HazoItems.max_stack(id)
	for i in a.size():
		if left <= 0:
			break
		if a[i].is_empty():
			var put_n := mini(cap, left)
			a[i] = {"id": id, "n": put_n}
			if metal != "":
				a[i]["m"] = metal
			left -= put_n
	return left

func fits(id: StringName, count: int) -> bool:
	var cap := HazoItems.max_stack(id)
	var room := 0
	for a in [hotbar, bag]:
		for s in a:
			if s.is_empty():
				room += cap
			elif s["id"] == id and not s.has("m"):
				room += cap - int(s["n"])
	return room >= count

func accepts(c: int, i: int, s: Dictionary) -> bool:
	if s.is_empty():
		return true
	if c == Place.GEAR:
		var part := HazoItems.wear(s["id"])
		if part == "" or i < 0 or i >= gear.size():
			return false
		var lay := HazoItems.layer(s["id"])
		for j in gear.size():
			if j != i and not gear[j].is_empty() and HazoItems.wear(gear[j]["id"]) == part \
					and HazoItems.layer(gear[j]["id"]) == lay:
				return false
		return true
	if c == EXTERNAL and external_rule.is_valid():
		return bool(external_rule.call(i, s["id"]))
	if c >= SACK_BASE:
		return HazoItems.holds(s["id"]) <= 0
	return true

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
	var inside := sack_of(tc)
	if not inside.is_empty() and int(inside[0]) == fc and int(inside[1]) == fi:
		return false
	if not accepts(tc, ti, src):
		return false
	var n: int = int(src["n"]) if count <= 0 else mini(count, int(src["n"]))
	var dst: Dictionary = ta[ti]
	if dst.is_empty():
		var moved := src.duplicate()
		moved["n"] = n
		ta[ti] = moved
		if n == int(src["n"]):
			fa[fi] = {}
		else:
			_take_from(fa, fi, n)
	elif same(dst, src) and HazoItems.max_stack(src["id"]) > 1:
		var put_n := mini(HazoItems.max_stack(src["id"]) - int(dst["n"]), n)
		if put_n <= 0:
			return false
		dst["n"] = int(dst["n"]) + put_n
		_take_from(fa, fi, put_n)
	else:
		if n != int(src["n"]) or not accepts(fc, fi, dst):
			return false
		fa[fi] = dst
		ta[ti] = src
	if fc == Place.GEAR or tc == Place.GEAR:
		tidy_gear()
	changed.emit()
	return true

func take(c: int, i: int, count: int = 0) -> Dictionary:
	var a := slots(c)
	if i < 0 or i >= a.size() or a[i].is_empty():
		return {}
	var s: Dictionary = a[i]
	var n: int = int(s["n"]) if count <= 0 else mini(count, int(s["n"]))
	if n == int(s["n"]):
		a[i] = {}
		if c == Place.GEAR:
			tidy_gear()
		changed.emit()
		return s
	_take_from(a, i, n)
	changed.emit()
	var part := {"id": s["id"], "n": n}
	part.merge(state_of(s))
	return part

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

func all_slots() -> Array:
	return hotbar + bag + gear

func to_wire() -> Array:
	return [_pack(hotbar), _pack(bag), _pack(gear)]

static func _pack(a: Array) -> Array:
	var out := []
	for s in a:
		if s.is_empty():
			out.append([])
		elif s.has("c"):
			out.append([str(s["id"]), int(s["n"]), _pack(s["c"])])
		elif not state_of(s).is_empty():
			out.append([str(s["id"]), int(s["n"]), state_of(s)])
		else:
			out.append([str(s["id"]), int(s["n"])])
	return out

func from_wire(w: Array) -> void:
	if w.size() < 2:
		return
	hotbar = _unpack(w[0])
	bag = _unpack(w[1])
	gear = _unpack(w[2]) if w.size() > 2 else []
	tidy_gear()
	changed.emit()

static func _unpack(a: Array) -> Array:
	var out := []
	for s in a:
		var arr := s as Array
		if arr.is_empty():
			out.append({})
			continue
		var slot := {"id": StringName(arr[0]), "n": int(arr[1])}
		if arr.size() > 2 and arr[2] is Array:
			slot["c"] = _unpack(arr[2])
		elif arr.size() > 2 and arr[2] is Dictionary:
			slot.merge(state_of(arr[2]))
		out.append(slot)
	return out
