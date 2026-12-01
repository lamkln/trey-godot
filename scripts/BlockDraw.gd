class_name BlockDraw
extends Object

## Plastic cube: raised body offset to leave a thick dark lip on the
## bottom and right, lighter top-left face. Original look.

static func draw_cube(ci: CanvasItem, rect: Rect2, base: Color, buried: bool = false, gold_ring: bool = false, type_id: String = "") -> void:
	var s := minf(rect.size.x, rect.size.y)
	var radius := clampf(s * 0.13, 4.0, 11.0)
	var lip_w := clampf(s * 0.16, 5.0, 13.0)
	var lip_h := clampf(s * 0.18, 5.5, 15.0)
	var dark := Color(base.r * 0.30, base.g * 0.24, base.b * 0.16, 1.0)
	var mid := base
	var face := base.lerp(Color(1, 1, 0.94), 0.12)
	var light := base.lerp(Color(1, 1, 0.96), 0.55)

	# Full-footprint lip (the dark shelf).
	fill_round(ci, rect, radius, dark)

	# Raised body, flush top-left so the lip shows only at bottom + right.
	var body := Rect2(rect.position, Vector2(rect.size.x - lip_w, rect.size.y - lip_h))
	fill_round(ci, body, radius, mid)
	# Light top + left walls on the body.
	var wall := clampf(s * 0.055, 2.0, 5.0)
	var wall_col := base.lerp(Color(1, 1, 0.96), 0.40)
	fill_round(ci, Rect2(body.position, Vector2(body.size.x, wall * 1.1)), radius, wall_col)
	fill_round(ci, Rect2(body.position, Vector2(wall * 1.1, body.size.y)), radius, Color(wall_col.r, wall_col.g, wall_col.b, 0.85))

	# Inner face — flatter, slightly inset.
	var pad := clampf(s * 0.07, 2.2, 6.0)
	var face_rect := Rect2(
		body.position + Vector2(pad * 0.85, pad * 0.75),
		Vector2(body.size.x - pad * 1.55, body.size.y - pad * 1.65)
	)
	if face_rect.size.x > 4.0 and face_rect.size.y > 4.0:
		fill_round(ci, face_rect, maxf(2.0, radius * 0.55), face)
		# Thin highlight dash only (no candy blob).
		var hi := Rect2(
			face_rect.position + Vector2(face_rect.size.x * 0.10, 1.5),
			Vector2(face_rect.size.x * 0.46, maxf(2.0, s * 0.05))
		)
		fill_round(ci, hi, hi.size.y * 0.45, Color(light.r, light.g, light.b, 0.5))

	if not buried and type_id != "":
		Types.draw_glyph(ci, face_rect if face_rect.size.x > 4.0 else body, type_id)

	if buried:
		fill_round(ci, rect, radius, Color(0.07, 0.09, 0.20, 0.84))

	if gold_ring:
		stroke_round(ci, rect.grow(3.0), radius + 3.0, Color(1.0, 0.82, 0.29), 3.5)
		stroke_round(ci, rect.grow(5.0), radius + 5.0, Color(1.0, 0.95, 0.63, 0.7), 1.5)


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
