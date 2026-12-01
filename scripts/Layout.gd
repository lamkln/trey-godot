class_name Layout
extends Object

const TILE := 56.0
const HALF := 28.0
const INSET := 10.0

static func rects_overlap(a: Dictionary, b: Dictionary, inset: float = INSET) -> bool:
	return not (
		a.x + a.w - inset <= b.x + inset
		or b.x + b.w - inset <= a.x + inset
		or a.y + a.h - inset <= b.y + inset
		or b.y + b.h - inset <= a.y + inset
	)


static func is_free(tile: Dictionary, all: Array) -> bool:
	if tile.get("gone", false):
		return false
	var a := { "x": tile.x, "y": tile.y, "w": TILE, "h": TILE }
	for other in all:
		if other.id == tile.id or other.get("gone", false):
			continue
		if int(other.z) <= int(tile.z):
			continue
		var b := { "x": other.x, "y": other.y, "w": TILE, "h": TILE }
		if rects_overlap(a, b):
			return false
	return true


static func free_tiles(all: Array) -> Array:
	var out: Array = []
	for t in all:
		if is_free(t, all):
			out.append(t)
	return out


static func shuffle(arr: Array, rnd: Callable) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := int(floor(rnd.call() * (i + 1)))
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
	return a


static func wave_shape(wave: int, policy: String) -> Dictionary:
	var w := maxi(1, wave)
	var easy := policy == "boost" or policy == "under_hs" or policy == "help"
	var layers := 3
	if w >= 4 and not easy:
		layers = 4
	return { "cols": 6, "rows": 8, "layers": layers }


static func generate_wave(wave: int, policy: String, rnd: Callable) -> Array:
	var shape := wave_shape(wave, policy)
	var cols: int = shape.cols
	var rows: int = shape.rows
	var layers: int = shape.layers
	var tiles: Array = []
	var i := 0
	for z in range(layers):
		var cols_z := cols - z
		var rows_z := rows - z
		if cols_z < 1 or rows_z < 1:
			break
		var ox := z * HALF
		var oy := z * HALF
		for r in range(rows_z):
			for c in range(cols_z):
				tiles.append({
					"id": "t%d-%d-%d-%d" % [i, z, r, c],
					"type": "",
					"x": ox + c * TILE,
					"y": oy + r * TILE,
					"z": z * 100 + r * 2 + c,
					"gone": false,
				})
				i += 1
	var rem := tiles.size() % 3
	if rem == 2:
		tiles.append({
			"id": "t-cap-%d" % i,
			"type": "",
			"x": (cols * TILE - TILE) / 2.0,
			"y": (rows * TILE - TILE) / 2.0,
			"z": layers * 100 + 50,
			"gone": false,
		})
	elif rem == 1:
		tiles.pop_back()

	var triples := tiles.size() / 3
	var type_ids := Types.ids()
	var type_n := mini(type_ids.size(), maxi(6, mini(12, int(round(float(triples) / 2.0)) if triples else 6)))
	var types: Array = shuffle(Array(type_ids), rnd).slice(0, type_n)
	var bag: Array = []
	var left := triples
	for idx in range(types.size()):
		var n := int(ceil(float(left) / float(types.size() - idx)))
		for k in range(n * 3):
			bag.append(types[idx])
		left -= n
	var tokens: Array = shuffle(bag, rnd)
	for t in range(tiles.size()):
		tiles[t]["type"] = tokens[t] if t < tokens.size() else types[0]
	return tiles


static func bounds_of(tiles: Array) -> Vector2:
	var max_x := 0.0
	var max_y := 0.0
	for t in tiles:
		if t.get("gone", false):
			continue
		max_x = maxf(max_x, t.x + TILE)
		max_y = maxf(max_y, t.y + TILE)
	return Vector2(maxf(max_x + 4.0, TILE * 3.0), maxf(max_y + 4.0, TILE * 3.0))


static func rig_board(tiles: Array, tray: Array, policy: String, _rnd: Callable) -> bool:
	var live: Array = []
	for t in tiles:
		if not t.get("gone", false):
			live.append(t)
	if live.is_empty():
		return false
	var counts := {}
	for id in tray:
		counts[id] = int(counts.get(id, 0)) + 1
	var completing: Array = []
	for k in counts.keys():
		if int(counts[k]) == 2:
			completing.append(k)
	var in_tray := {}
	for k in counts.keys():
		in_tray[k] = true

	var mark_free := func() -> void:
		for t in live:
			t["_free"] = is_free(t, tiles)

	mark_free.call()

	if policy == "help" or policy == "boost" or policy == "under_hs":
		if completing.size():
			for type in completing:
				var buried: Array = []
				var free_junk: Array = []
				for t in live:
					if not t["_free"] and t.type == type:
						buried.append(t)
					if t["_free"] and t.type != type:
						free_junk.append(t)
				if buried.size() and free_junk.size():
					var b: Dictionary = buried[0]
					var f: Dictionary = free_junk[0]
					var z: int = b.z
					b.z = int(f.z) + 5
					f.z = z - 1
					mark_free.call()
					return true
		return false

	if policy == "stuff" or policy == "punish_fast" or policy == "punish_over":
		for type in completing:
			var free_match: Array = []
			var buried_junk: Array = []
			for t in live:
				if t["_free"] and t.type == type:
					free_match.append(t)
				if not t["_free"] and not completing.has(t.type):
					buried_junk.append(t)
			for f in free_match:
				if buried_junk.is_empty():
					break
				var b: Dictionary = buried_junk.pop_back()
				var z: int = f.z
				f.z = mini(int(f.z), int(b.z)) - 2
				b.z = z + 6
		mark_free.call()
		return true

	if policy == "death":
		var useful := {}
		for k in completing:
			useful[k] = true
		for k in in_tray.keys():
			if int(counts[k]) == 1:
				useful[k] = true
		var free_useful: Array = []
		var buried_junk2: Array = []
		for t in live:
			if t["_free"] and useful.has(t.type):
				free_useful.append(t)
			if not t["_free"] and not useful.has(t.type):
				buried_junk2.append(t)
		for f in free_useful:
			if buried_junk2.is_empty():
				break
			var b: Dictionary = buried_junk2.pop_back()
			var z: int = f.z
			f.z = mini(int(f.z), int(b.z)) - 3
			b.z = z + 8
		mark_free.call()
		var still: Array = []
		var junk: Array = []
		for t in live:
			if is_free(t, tiles) and useful.has(t.type):
				still.append(t)
			if not is_free(t, tiles) and not useful.has(t.type):
				junk.append(t)
		for i in range(mini(still.size(), junk.size())):
			var tmp: String = still[i].type
			still[i].type = junk[i].type
			junk[i].type = tmp
		return true

	return false
