class_name TileView
extends Control

signal tapped(tile_id)

var tile_id: String = ""
var type_id: String = ""
var buried: bool = true
var gold_ring: bool = false
var press: float = 0.0
var shine_off: float = 0.0
var reveal: float = 0.0
var dead: bool = false
var _home: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_process(false)
	pivot_offset = size * 0.5


func setup(p_id: String, p_type: String) -> void:
	tile_id = p_id
	type_id = p_type
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(Layout.TILE, Layout.TILE)
	size = Vector2(Layout.TILE, Layout.TILE)
	pivot_offset = size * 0.5
	shine_off = randf() * 2.8


func set_visual(p_type: String, p_buried: bool, p_ring: bool = false) -> void:
	type_id = p_type
	var was_buried := buried
	buried = p_buried
	gold_ring = p_ring
	if was_buried and not buried and not dead:
		reveal = 1.0
		set_process(true)
	if not buried:
		set_process(true)
	queue_redraw()


func set_dead(v: bool) -> void:
	dead = v
	queue_redraw()


func play_deal(delay: float, home: Vector2) -> void:
	_home = home
	position = home + Vector2(0, -30)
	scale = Vector2(0.42, 0.42)
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "position", home, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "modulate:a", 1.0, 0.18)


func _gui_input(event: InputEvent) -> void:
	if buried or dead:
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
	var going := false
	if press > 0.0:
		press = maxf(0.0, press - delta * 6.0)
		going = press > 0.0
		queue_redraw()
	if reveal > 0.0:
		reveal = maxf(0.0, reveal - delta * 4.0)
		going = going or reveal > 0.0
		queue_redraw()
	if not buried and not dead:
		# Only redraw while the shine band is on-screen.
		var shine_t := fmod(Time.get_ticks_msec() * 0.001 + shine_off, 2.8)
		if shine_t > 1.55 and shine_t < 2.2:
			queue_redraw()
		going = true
	if not going:
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size * 0.5
		queue_redraw()


func _draw() -> void:
	var squish := 1.0 - press * 0.12
	var lift := press * size.y * 0.08 + reveal * size.y * 0.06
	var rect := Rect2(
		Vector2((1.0 - squish) * size.x * 0.5, (1.0 - squish) * size.y * 0.35 - lift),
		size * squish
	)
	BlockDraw.draw_cube(self, rect, Types.color_of(type_id), buried, gold_ring, type_id)
	# Idle shine sweep on uncovered tiles — a moving highlight band, no shader.
	if not buried and not dead and press <= 0.0:
		var t := fmod(Time.get_ticks_msec() * 0.001 + shine_off, 2.8)
		if t > 1.6 and t < 2.15:
			var u := (t - 1.6) / 0.55
			var x := rect.position.x + lerpf(-14.0, rect.size.x + 6.0, u)
			draw_rect(Rect2(x, rect.position.y, 14.0, rect.size.y), Color(1, 1, 1, 0.10))
			draw_rect(Rect2(x + 4.0, rect.position.y, 6.0, rect.size.y), Color(1, 1, 1, 0.22))
	if dead and not buried:
		BlockDraw.fill_round(self, rect, clampf(minf(rect.size.x, rect.size.y) * 0.12, 3.0, 10.0), Color(0.07, 0.09, 0.20, 0.45))
