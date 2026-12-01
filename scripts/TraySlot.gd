class_name TraySlot
extends Control

var type_id: String = ""
var is_pair: bool = false
var land: float = 0.0
var clearing: float = 0.0


func set_chip(p_type: String, p_pair: bool = false, do_land: bool = false, do_clear: bool = false) -> void:
	type_id = p_type
	is_pair = p_pair
	if do_land:
		land = 1.0
		set_process(true)
	if do_clear:
		clearing = 1.0
		set_process(true)
	queue_redraw()


func clear_chip() -> void:
	type_id = ""
	is_pair = false
	land = 0.0
	clearing = 0.0
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _process(delta: float) -> void:
	var going := false
	if land > 0.0:
		land = maxf(0.0, land - delta * 5.0)
		going = land > 0.0
	if clearing > 0.0:
		clearing = maxf(0.0, clearing - delta * 5.0)
		going = going or clearing > 0.0
	queue_redraw()
	if not going:
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	# Subtle well on the open blue field — no surrounding dock bar.
	var well := Rect2(Vector2.ZERO, size)
	BlockDraw.fill_round(self, well, 14.0, Color(0.10, 0.13, 0.30, 0.62))
	if type_id == "":
		return
	var pop := 1.0
	if land > 0.0:
		pop = 1.0 + 0.16 * sin(land * PI)
	if clearing > 0.0:
		pop *= 1.0 - clearing * 0.85
	var pad := size.x * 0.08
	var side := (size.x - pad * 2.0) * pop
	var rect := Rect2((size.x - side) * 0.5, (size.y - side) * 0.45, side, side)
	var col := Types.color_of(type_id)
	if clearing > 0.0:
		col.a = 1.0 - clearing
	BlockDraw.draw_cube(self, rect, col, false, is_pair and clearing <= 0.0, type_id)
