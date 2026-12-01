class_name Types
extends Object

## Twelve original token types. Color is the only cue (no glyphs).
const DATA := [
	{ "id": "sun", "color": Color("#fd6920") },
	{ "id": "moon", "color": Color("#497fec") },
	{ "id": "leaf", "color": Color("#3fb84f") },
	{ "id": "drop", "color": Color("#46b9e3") },
	{ "id": "star", "color": Color("#ffc62b") },
	{ "id": "tri", "color": Color("#e23b3b") },
	{ "id": "dia", "color": Color("#a156c6") },
	{ "id": "ring", "color": Color("#7b8cff") },
	{ "id": "plus", "color": Color("#ff8a18") },
	{ "id": "bars", "color": Color("#2ecc71") },
	{ "id": "chev", "color": Color("#e85cad") },
	{ "id": "hex", "color": Color("#2aa8c8") },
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
	return Color("#ffc62b")
