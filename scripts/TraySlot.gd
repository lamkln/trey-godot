class_name TraySlot
extends Control

var type_id: String = ""
var is_pair: bool = false
var land: float = 0.0
var clearing: float = 0.0
var slide: float = 0.0
var squeeze: float = 0.0


func set_chip(p_type: String, p_pair: bool = false, do_land: bool = false, do_clear: bool = false, slide_from: float = 0.0, squeeze_x: float = 0.0) -> void:
	type_id = p_type
	is_pair = p_pair
	if do_land:
		land = 1.0
		set_process(true)
	if do_clear:
		clearing = 1.0
		squeeze = squeeze_x
		set_process(true)
	if absf(slide_from) > 1.0:
		slide = slide_from
		set_process(true)
	queue_redraw()


func clear_chip() -> void:
	type_id = ""
	is_pair = false
	land = 0.0
	clearing = 0.0
	slide = 0.0
	squeeze = 0.0
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _process(delta: float) -> void:
	var going := false
	if land > 0.0:
		land = maxf(0.0, land - delta * 4.6)
		going = land > 0.0
	if clearing > 0.0:
		clearing = maxf(0.0, clearing - delta * 4.0)
		going = going or clearing > 0.0
	if slide != 0.0:
		slide = move_toward(slide, 0.0, absf(slide) * delta * 10.0 + 8.0 * delta)
		if absf(slide) < 0.4:
			slide = 0.0
		else:
			going = true
	queue_redraw()
	if not going:
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	# Empty cell: same navy well as the board grid.
	BlockDraw.draw_well(self, Rect2(Vector2.ZERO, size))
	if type_id == "":
		return
	var pop := 1.0
	if land > 0.0:
		pop = 1.0 + 0.18 * sin(land * PI)
	if clearing > 0.0:
		if clearing > 0.55:
			pop *= 0.82
		else:
			pop *= 1.22 * (clearing / 0.55)
			pop = maxf(pop, 0.12)
	var pad := size.x * 0.02
	var side := (size.x - pad * 2.0) * pop
	var ox := slide + squeeze * clampf(clearing, 0.0, 1.0)
	var rect := Rect2((size.x - side) * 0.5 + ox, (size.y - side) * 0.5, side, side)
	var col := Types.color_of(type_id)
	if clearing > 0.0:
		col.a = clampf(clearing * 1.2, 0.0, 1.0)
	BlockDraw.draw_cube(self, rect, col, false, is_pair and clearing <= 0.0, type_id)
