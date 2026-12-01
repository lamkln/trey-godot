class_name BlockDraw
extends Object

## Original plastic-cube look: hard top-left light, thick dark bottom
## lip, flatter inner face, tight corner radius, color only (no glyphs).

static func draw_cube(ci: CanvasItem, rect: Rect2, base: Color, buried: bool = false, gold_ring: bool = false) -> void:
	var s := minf(rect.size.x, rect.size.y)
	var radius := clampf(s * 0.14, 5.0, 12.0)
	var lip_h := clampf(s * 0.16, 5.0, 13.0)
	var dark := Color(base.r * 0.34, base.g * 0.28, base.b * 0.20, 1.0)
	var mid := base.darkened(0.04)
	var face := base.lerp(Color(1, 1, 0.90), 0.22)
	var light := base.lerp(Color(1, 1, 0.85), 0.62)

	# Bottom lip (the hard dark shelf).
	var lip := Rect2(rect.position + Vector2(0, lip_h * 0.25), rect.size)
	fill_round(ci, lip, radius, dark)

	# Body.
	var body := Rect2(rect.position, Vector2(rect.size.x, rect.size.y - lip_h * 0.35))
	fill_round(ci, body, radius, mid)

	# Tight inner face, shifted up so the bottom lip stays visible.
	var pad_x := clampf(s * 0.09, 3.0, 8.0)
	var pad_top := clampf(s * 0.07, 2.5, 7.0)
	var pad_bot := clampf(s * 0.20, 6.0, 16.0)
	var face_rect := Rect2(
		rect.position + Vector2(pad_x, pad_top),
		Vector2(rect.size.x - pad_x * 2.0, rect.size.y - pad_top - pad_bot)
	)
	if face_rect.size.x > 4.0 and face_rect.size.y > 4.0:
		fill_round(ci, face_rect, maxf(2.0, radius * 0.62), face)
		# Thin top-edge highlight only (not a candy-gloss blob).
		var hi := Rect2(
			face_rect.position + Vector2(face_rect.size.x * 0.10, 2.0),
			Vector2(face_rect.size.x * 0.52, maxf(2.5, s * 0.055))
		)
		fill_round(ci, hi, hi.size.y * 0.5, Color(light.r, light.g, light.b, 0.45))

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
	# Draw a ring as outer fill minus inner fill by drawing a thick frame.
	var w := width
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	# Top, bottom, left, right bars.
	ci.draw_rect(Rect2(rect.position + Vector2(r, 0), Vector2(rect.size.x - r * 2.0, w)), color)
	ci.draw_rect(Rect2(rect.position + Vector2(r, rect.size.y - w), Vector2(rect.size.x - r * 2.0, w)), color)
	ci.draw_rect(Rect2(rect.position + Vector2(0, r), Vector2(w, rect.size.y - r * 2.0)), color)
	ci.draw_rect(Rect2(rect.position + Vector2(rect.size.x - w, r), Vector2(w, rect.size.y - r * 2.0)), color)
	# Corner arcs approximated with short arc polylines.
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
