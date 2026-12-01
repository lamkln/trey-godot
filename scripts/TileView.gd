class_name TileView
extends Control

signal tapped(tile_id)

var tile_id: String = ""
var type_id: String = ""
var buried: bool = true
var gold_ring: bool = false
var press: float = 0.0


func _ready() -> void:
	set_process(false)


func setup(p_id: String, p_type: String) -> void:
	tile_id = p_id
	type_id = p_type
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(Layout.TILE, Layout.TILE)
	size = Vector2(Layout.TILE, Layout.TILE)


func set_visual(p_type: String, p_buried: bool, p_ring: bool = false) -> void:
	type_id = p_type
	buried = p_buried
	gold_ring = p_ring
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if buried:
		return
	if event is InputEventScreenTouch and event.pressed:
		press = 1.0
		set_process(true)
		queue_redraw()
		tapped.emit(tile_id)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press = 1.0
		set_process(true)
		queue_redraw()
		tapped.emit(tile_id)
		accept_event()


func _process(delta: float) -> void:
	if press > 0.0:
		press = maxf(0.0, press - delta * 6.0)
		queue_redraw()
		if press == 0.0:
			set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var squish := 1.0 - press * 0.10
	var rect := Rect2(Vector2((1.0 - squish) * size.x * 0.5, (1.0 - squish) * size.y * 0.35), size * squish)
	BlockDraw.draw_cube(self, rect, Types.color_of(type_id), buried, gold_ring, type_id)
