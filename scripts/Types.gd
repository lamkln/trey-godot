class_name Types
extends Object

## Seven color-only cubes. Original bevel art, no glyphs.
const DATA := [
	{ "id": "yellow", "color": Color("#f3b705"), "tex": "res://assets/cubes/yellow.png" },
	{ "id": "blue",   "color": Color("#3276ec"), "tex": "res://assets/cubes/blue.png" },
	{ "id": "orange", "color": Color("#ff7a16"), "tex": "res://assets/cubes/orange.png" },
	{ "id": "green",  "color": Color("#20c72f"), "tex": "res://assets/cubes/green.png" },
	{ "id": "purple", "color": Color("#9252e3"), "tex": "res://assets/cubes/purple.png" },
	{ "id": "cyan",   "color": Color("#18c4f0"), "tex": "res://assets/cubes/cyan.png" },
	{ "id": "red",    "color": Color("#f6611e"), "tex": "res://assets/cubes/red.png" },
]

static var _textures: Dictionary = {}


static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for row in DATA:
		out.append(row["id"])
	return out


static func color_of(type_id: String) -> Color:
	for row in DATA:
		if row["id"] == type_id:
			return row["color"]
	return Color("#f3b705")


static func texture_of(type_id: String) -> Texture2D:
	if _textures.has(type_id):
		return _textures[type_id]
	for row in DATA:
		if row["id"] == type_id:
			var tex: Texture2D = load(row["tex"])
			_textures[type_id] = tex
			return tex
	return null


static func draw_glyph(_ci: CanvasItem, _rect: Rect2, _type_id: String) -> void:
	# Color-only cubes; kept so older call sites compile.
	pass
