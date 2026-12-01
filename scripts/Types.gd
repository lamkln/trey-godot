class_name Types
extends Object

## Twelve original token types. Color is the main cue; a small glyph is backup.
const DATA := [
	{ "id": "sun", "color": Color("#ff6a12") },
	{ "id": "moon", "color": Color("#3d6fea") },
	{ "id": "leaf", "color": Color("#2dcc4e") },
	{ "id": "drop", "color": Color("#2ec8f0") },
	{ "id": "star", "color": Color("#ffc400") },
	{ "id": "tri", "color": Color("#ee3b3b") },
	{ "id": "dia", "color": Color("#b44ae0") },
	{ "id": "ring", "color": Color("#5a4dff") },
	{ "id": "plus", "color": Color("#8ee22a") },
	{ "id": "bars", "color": Color("#14c9a0") },
	{ "id": "chev", "color": Color("#ee4aad") },
	{ "id": "hex", "color": Color("#c45a22") },
]

static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for row in DATA:
		out.append(row["id"])
	return out


static func color_of(type_id: String) -> Color:
	for row in DATA:
		if row["id"] == type_id:
			return row["color"]
	return Color("#ffc400")


static func draw_glyph(ci: CanvasItem, rect: Rect2, type_id: String) -> void:
	var s := minf(rect.size.x, rect.size.y)
	if s < 10.0:
		return
	var c := rect.get_center()
	var r := s * 0.18
	var col := Color(1, 1, 1, 0.95)
	var edge := Color(0.16, 0.07, 0.04, 0.45)
	var w := maxf(1.4, s * 0.055)
	match type_id:
		"sun":
			ci.draw_circle(c, r * 0.95, edge)
			ci.draw_circle(c, r * 0.72, col)
		"moon":
			ci.draw_circle(c + Vector2(r * 0.12, 0), r * 0.85, col)
			ci.draw_circle(c + Vector2(r * 0.48, -r * 0.1), r * 0.62, Types.color_of(type_id).lightened(0.12))
		"leaf":
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.85, r * 0.2), c + Vector2(0, r * 0.9), c + Vector2(-r * 0.85, r * 0.2)])
			ci.draw_colored_polygon(pts, col)
			ci.draw_line(c + Vector2(0, -r * 0.3), c + Vector2(0, r * 0.85), edge, w * 0.7, true)
		"drop":
			var d := PackedVector2Array([c + Vector2(0, -r * 1.05), c + Vector2(r * 0.72, r * 0.2), c + Vector2(0, r * 0.95), c + Vector2(-r * 0.72, r * 0.2)])
			ci.draw_colored_polygon(d, col)
		"star":
			var star := PackedVector2Array()
			for i in range(10):
				var a := -PI * 0.5 + TAU * float(i) / 10.0
				var rad := r if i % 2 == 0 else r * 0.42
				star.append(c + Vector2(cos(a), sin(a)) * rad)
			ci.draw_colored_polygon(star, col)
		"tri":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.95, r * 0.8), c + Vector2(-r * 0.95, r * 0.8)]), col)
		"dia":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
		"ring":
			ci.draw_arc(c, r * 0.8, 0.0, TAU, 28, col, w * 1.35, true)
		"plus":
			var t := r * 0.38
			ci.draw_rect(Rect2(c - Vector2(t * 0.5, r), Vector2(t, r * 2.0)), col)
			ci.draw_rect(Rect2(c - Vector2(r, t * 0.5), Vector2(r * 2.0, t)), col)
		"bars":
			var bh := r * 0.32
			for i in range(3):
				var y := c.y - r * 0.7 + float(i) * (bh + r * 0.22)
				ci.draw_rect(Rect2(c.x - r, y, r * 2.0, bh), col)
		"chev":
			var pts2 := PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.35), c + Vector2(0, r * 0.7), c + Vector2(r * 0.85, -r * 0.35)])
			ci.draw_polyline(pts2, col, w * 1.4, true)
		"hex":
			var hex := PackedVector2Array()
			for i in range(6):
				var a := TAU * float(i) / 6.0 - PI * 0.5
				hex.append(c + Vector2(cos(a), sin(a)) * r)
			ci.draw_colored_polygon(hex, col)
		_:
			ci.draw_circle(c, r * 0.5, col)
