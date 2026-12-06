class_name HazoClaudeMark
extends Control

const ORANGE := Color(0.851, 0.467, 0.341)
const RAYS := [1.0, 0.78, 0.95, 0.82, 1.0, 0.76, 0.92, 0.84, 0.98, 0.8, 0.9, 0.86]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var w := r * 0.13
	for i in RAYS.size():
		var a := TAU * float(i) / RAYS.size() - PI * 0.5
		var d := Vector2(cos(a), sin(a))
		var side := Vector2(-d.y, d.x)
		var tip := c + d * r * float(RAYS[i])
		var base := c + d * r * 0.12
		draw_colored_polygon(PackedVector2Array([
			base + side * w, tip + side * w * 0.45, tip - side * w * 0.45, base - side * w]), ORANGE)
		draw_circle(tip, w * 0.45, ORANGE)
	draw_circle(c, r * 0.2, ORANGE)
