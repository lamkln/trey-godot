class_name BlockDraw
extends Object

## Draw original cube PNGs (bevel plastic, color-only).
## Buried tiles are navy cells with only a faint type-color hint.

static func draw_cube(ci: CanvasItem, rect: Rect2, base: Color, buried: bool = false, gold_ring: bool = false, type_id: String = "") -> void:
	var s := minf(rect.size.x, rect.size.y)
	var radius := clampf(s * 0.12, 3.0, 10.0)
	if buried:
		fill_round(ci, rect, radius, Color("#1c2448"))
		var tint := base
		tint.a = 0.16
		fill_round(ci, rect, radius, tint)
		# thin inner edge so a stack of covered tiles still reads as a grid
		var edge := Color(1, 1, 1, 0.05)
		ci.draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(rect.size.x - 4, 1.2)), edge)
		return
	var tex: Texture2D = Types.texture_of(type_id) if type_id != "" else null
	if tex:
		ci.draw_texture_rect(tex, rect, false)
	else:
		fill_round(ci, rect, radius, base)
	if gold_ring:
		stroke_round(ci, rect.grow(3.0), radius + 3.0, Color(1.0, 0.82, 0.29), 3.0)
		stroke_round(ci, rect.grow(5.0), radius + 5.0, Color(1.0, 0.95, 0.63, 0.7), 1.5)


static func draw_well(ci: CanvasItem, rect: Rect2) -> void:
	var s := minf(rect.size.x, rect.size.y)
	var radius := clampf(s * 0.12, 3.0, 10.0)
	fill_round(ci, rect, radius, Color("#242c54"))
	var edge := Color(1, 1, 1, 0.06)
	ci.draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(rect.size.x - 4, 1.2)), edge)


static func fill_round(ci: CanvasItem, rect: Rect2, radius: float, color: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(round(r)))
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	ci.draw_style_box(style, rect)


static func stroke_round(ci: CanvasItem, rect: Rect2, radius: float, color: Color, width: float) -> void:
	var w := width
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	ci.draw_rect(Rect2(rect.position + Vector2(r, 0), Vector2(rect.size.x - r * 2.0, w)), color)
	ci.draw_rect(Rect2(rect.position + Vector2(r, rect.size.y - w), Vector2(rect.size.x - r * 2.0, w)), color)
	ci.draw_rect(Rect2(rect.position + Vector2(0, r), Vector2(w, rect.size.y - r * 2.0)), color)
	ci.draw_rect(Rect2(rect.position + Vector2(rect.size.x - w, r), Vector2(w, rect.size.y - r * 2.0)), color)
	_arc(ci, rect.position + Vector2(r, r), r - w * 0.5, PI, PI * 1.5, color, w)
	_arc(ci, rect.position + Vector2(rect.size.x - r, r), r - w * 0.5, PI * 1.5, PI * 2.0, color, w)
	_arc(ci, rect.position + Vector2(rect.size.x - r, rect.size.y - r), r - w * 0.5, 0.0, PI * 0.5, color, w)
	_arc(ci, rect.position + Vector2(r, rect.size.y - r), r - w * 0.5, PI * 0.5, PI, color, w)


static func _arc(ci: CanvasItem, center: Vector2, radius: float, from_a: float, to_a: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var steps := 8
	for i in range(steps + 1):
		var t := lerpf(from_a, to_a, float(i) / float(steps))
		pts.append(center + Vector2(cos(t), sin(t)) * radius)
	if pts.size() >= 2:
		ci.draw_polyline(pts, color, width, true)
