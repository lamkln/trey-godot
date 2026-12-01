extends Control

const TRAY_SIZE := 7
const FLY_SEC := 0.32
const CLEAR_SEC := 0.30
const BG_TOP := Color("#4357ad")
const BG_BOT := Color("#5571bf")
const BOARD_NAVY := Color("#242c54")
const GOLD := Color("#ffd24a")
const GOLD_DEEP := Color("#c98412")

const CREATIVES := [
	{ "id": "harbour", "value": "premium", "title": "Harbour Biscuits", "line": "A quiet biscuit for a loud afternoon.", "tone": Color("#f3d5a8") },
	{ "id": "nightbus", "value": "premium", "title": "Night Bus Soap", "line": "Washes off the day. Leaves the window open.", "tone": Color("#c9d8f0") },
	{ "id": "chairco", "value": "standard", "title": "Chair Co.", "line": "It is a chair. You sit on it.", "tone": Color("#e8e4d8") },
	{ "id": "localfm", "value": "cheap", "title": "Local FM", "line": "Traffic, weather, and a song you already know.", "tone": Color("#e8e4d8") },
	{ "id": "paperclips", "value": "cheap", "title": "One Hundred Paperclips", "line": "They hold paper. Sometimes they hold more paper.", "tone": Color("#f3d5a8") },
	{ "id": "mud", "value": "standard", "title": "Mud & Co.", "line": "Clay for people who already have enough mugs.", "tone": Color("#f3d5a8") },
]

var brain: Brain
var font_black: Font
var font_extrabold: Font
var font_bold: Font
var font_italic: Font

var screen := "menu"
var tiles: Array = []
var tray: Array = []
var nodes: Dictionary = {}
var score := 0
var shown_score := 0.0
var combo := 0
var dry := 0
var wave := 1
var over := false
var busy := false
var scale_pile := 1.0
var last_pick_at := 0
var pile_bounds := Vector2.ZERO
var particles: Array = []
var shake_t := 0.0
var toast_t := 0.0
var toast_text := ""
var toast_tier := ""
var floaters: Array = []
var sparkles: Array = []

# UI
var menu_layer: Control
var play_layer: Control
var pile: Control
var board: Control
var board_wrap: Control
var tray_row: HBoxContainer
var slot_nodes: Array = []
var score_lbl: Label
var best_lbl: Label
var menu_best: Label
var toast_lbl: Label
var fx: Control
var hud: Control
var overlay_root: Control
var overlay_settings: Control
var overlay_dead: Control
var overlay_explain: Control
var overlay_about: Control
var overlay_ad: Control
var dead_sub: Label
var explain_body: VBoxContainer
var mute_btn: Button
var ad_bar: ColorRect
var ad_skip: Button
var ad_elapsed := 0.0
var ad_duration := 8.0
var ad_can_skip_at := 3.0
var ad_open := false
var ad_callback: Callable = Callable()


func _ready() -> void:
	randomize()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font_black = load("res://assets/fonts/Nunito-Black.ttf")
	font_extrabold = load("res://assets/fonts/Nunito-ExtraBold.ttf")
	font_bold = load("res://assets/fonts/Nunito-Bold.ttf")
	font_italic = load("res://assets/fonts/Nunito-BlackItalic.ttf")
	brain = Brain.new()
	Sfx.set_muted(bool(brain.store.get("muted", false)))
	brain.set_vibration_off(OS.get_name() != "Android" and OS.get_name() != "iOS")
	_build_sparkles()
	_build_ui()
	_show_screen("menu")
	_refresh_scores(false)
	_update_mute()
	resized.connect(queue_redraw)
	resized.connect(_on_resized)
	_maybe_auto_screenshot.call_deferred()


func _on_resized() -> void:
	queue_redraw()
	if screen == "play":
		_layout_pile()


func _draw() -> void:
	# Flatter, slightly brighter periwinkle like the official listing shots.
	var h := size.y
	var steps := 160
	for i in range(steps):
		var t := float(i) / float(steps)
		var c := BG_TOP.lerp(BG_BOT, t)
		draw_rect(Rect2(0, h * t, size.x, h / steps + 1.0), c)


func _process(delta: float) -> void:
	if shown_score < score:
		var diff := float(score) - shown_score
		shown_score += maxf(1.0, diff * 0.22)
		if shown_score >= score:
			shown_score = score
		if score_lbl:
			score_lbl.text = _fmt(int(shown_score))
	if shake_t > 0.0:
		shake_t -= delta
		if play_layer:
			var amp := 6.0 * (shake_t / 0.28)
			play_layer.position = Vector2(sin(shake_t * 70.0) * amp, cos(shake_t * 55.0) * amp * 0.5)
			if shake_t <= 0.0:
				play_layer.position = Vector2.ZERO
	if toast_t > 0.0:
		toast_t -= delta
		if toast_lbl:
			toast_lbl.modulate.a = clampf(toast_t / 0.2, 0.0, 1.0) if toast_t < 0.2 else 1.0
			if toast_t <= 0.0:
				toast_lbl.visible = false
	if ad_open:
		ad_elapsed += delta
		if ad_bar:
			var t := clampf(ad_elapsed / ad_duration, 0.0, 1.0)
			ad_bar.scale = Vector2(t, 1.0)
		if ad_elapsed >= ad_can_skip_at and ad_skip:
			ad_skip.visible = true
		if ad_elapsed >= ad_duration:
			_close_ad(false)
	_tick_particles(delta)
	_tick_floaters(delta)


func _build_sparkles() -> void:
	sparkles.clear()
	for i in range(14):
		sparkles.append({
			"x": randf(),
			"y": randf(),
			"s": 2.0 + randf() * 3.0,
			"a": 0.25 + randf() * 0.5,
		})


func _build_ui() -> void:
	menu_layer = Control.new()
	menu_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu_layer.name = "Menu"
	add_child(menu_layer)
	_build_menu(menu_layer)

	play_layer = Control.new()
	play_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	play_layer.name = "Play"
	play_layer.visible = false
	add_child(play_layer)
	_build_play(play_layer)

	overlay_root = Control.new()
	overlay_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.name = "Overlays"
	add_child(overlay_root)
	_build_overlays(overlay_root)


func _label(text: String, font: Font, size_px: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _gold_button(text: String, font_size: int = 42) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font_black)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color("#5a3208"))
	b.add_theme_color_override("font_hover_color", Color("#5a3208"))
	b.add_theme_color_override("font_pressed_color", Color("#3a2004"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ffd24a")
	sb.set_corner_radius_all(28)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	sb.shadow_color = Color("#b56a0c")
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0, 7)
	sb.border_color = Color("#ffe98a")
	sb.border_width_top = 3
	var sb_down := sb.duplicate()
	sb_down.bg_color = Color("#e8b326")
	sb_down.shadow_offset = Vector2(0, 3)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb_down)
	b.add_theme_stylebox_override("focus", sb)
	return b


func _ghost_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font_extrabold)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.10)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("focus", sb)
	return b


func _build_menu(root: Control) -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_CENTER)
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = -260
	col.offset_right = 260
	col.offset_top = -360
	col.offset_bottom = 360
	col.add_theme_constant_override("separation", 22)
	root.add_child(col)

	var logo := HBoxContainer.new()
	logo.alignment = BoxContainer.ALIGNMENT_CENTER
	logo.add_theme_constant_override("separation", 10)
	for tid in ["yellow", "green", "blue"]:
		var img := TextureRect.new()
		img.texture = Types.texture_of(tid)
		img.custom_minimum_size = Vector2(72, 72)
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.add_child(img)
	col.add_child(logo)
	var title := _label("TREY", font_black, 96, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var tag := "Match three. Watch an ad to continue." if AdsConfig.is_fair_play() else "Match three. Ads in this demo are fake."
	var sub := _label(tag, font_bold, 22, Color(1, 1, 1, 0.8))
	col.add_child(sub)
	menu_best = _label("No runs yet", font_extrabold, 28, GOLD)
	col.add_child(menu_best)
	var play_btn := _gold_button("Play")
	play_btn.custom_minimum_size = Vector2(0, 84)
	play_btn.pressed.connect(_start_game)
	col.add_child(play_btn)
	var about_btn := _ghost_button("How it works")
	about_btn.pressed.connect(func(): _show_overlay(overlay_about, true))
	col.add_child(about_btn)
	var privacy_btn := _ghost_button("Privacy policy")
	privacy_btn.pressed.connect(func(): OS.shell_open(AdsConfig.PRIVACY_POLICY_URL))
	col.add_child(privacy_btn)


func _build_play(root: Control) -> void:
	hud = Control.new()
	hud.name = "Hud"
	hud.set_anchors_preset(PRESET_TOP_WIDE)
	hud.anchor_bottom = 0.0
	hud.offset_left = 0
	hud.offset_right = 0
	hud.offset_top = 0
	hud.offset_bottom = 200
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)

	# Crown + best (left)
	var crown := CrownIcon.new()
	crown.position = Vector2(16, 24)
	crown.size = Vector2(96, 75)
	crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(crown)
	best_lbl = _label("0", font_black, 70, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	best_lbl.position = Vector2(118, 36)
	best_lbl.size = Vector2(320, 74)
	best_lbl.add_theme_color_override("font_shadow_color", Color(0.45, 0.25, 0.0, 0.45))
	best_lbl.add_theme_constant_override("shadow_offset_x", 0)
	best_lbl.add_theme_constant_override("shadow_offset_y", 3)
	best_lbl.add_theme_color_override("font_outline_color", Color("#8a4a00"))
	best_lbl.add_theme_constant_override("outline_size", 0)
	hud.add_child(best_lbl)

	# Huge centered score, no wave label.
	score_lbl = _label("0", font_black, 132, Color.WHITE)
	score_lbl.set_anchors_preset(PRESET_TOP_WIDE)
	score_lbl.offset_top = 104
	score_lbl.offset_bottom = 232
	score_lbl.offset_left = 0
	score_lbl.offset_right = 0
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_lbl.add_theme_color_override("font_shadow_color", Color(0.09, 0.14, 0.38, 0.55))
	score_lbl.add_theme_constant_override("shadow_offset_x", 0)
	score_lbl.add_theme_constant_override("shadow_offset_y", 8)
	hud.add_child(score_lbl)

	# Thin outlined gear, top-right.
	var gear := GearButton.new()
	gear.set_anchors_preset(PRESET_TOP_RIGHT)
	gear.anchor_left = 1.0
	gear.anchor_right = 1.0
	gear.offset_left = -92
	gear.offset_right = -24
	gear.offset_top = 32
	gear.offset_bottom = 100
	gear.pressed.connect(func(): _show_overlay(overlay_settings, true))
	hud.add_child(gear)

	# Board area: fills between HUD and tray.
	board_wrap = Control.new()
	board_wrap.name = "BoardWrap"
	board_wrap.set_anchors_preset(PRESET_FULL_RECT)
	board_wrap.offset_left = 28
	board_wrap.offset_right = -28
	board_wrap.offset_top = 220
	board_wrap.offset_bottom = -200
	board_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(board_wrap)

	board = BoardFrame.new()
	board.name = "Board"
	board.sparkles = sparkles
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_wrap.add_child(board)

	pile = Control.new()
	pile.name = "Pile"
	pile.mouse_filter = Control.MOUSE_FILTER_PASS
	board.add_child(pile)

	# 7 individual wells on the open blue field — no dock bar.
	tray_row = HBoxContainer.new()
	tray_row.name = "Tray"
	tray_row.set_anchors_preset(PRESET_BOTTOM_WIDE)
	tray_row.anchor_top = 1.0
	tray_row.offset_left = 22
	tray_row.offset_right = -22
	tray_row.offset_top = -176
	tray_row.offset_bottom = -36
	tray_row.add_theme_constant_override("separation", 10)
	tray_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tray_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tray_row)
	slot_nodes.clear()
	for i in range(TRAY_SIZE):
		var slot := TraySlot.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tray_row.add_child(slot)
		slot_nodes.append(slot)

	var toast_font: Font = font_italic if font_italic else font_black
	toast_lbl = _label("", toast_font, 74, GOLD)
	toast_lbl.set_anchors_preset(PRESET_CENTER)
	toast_lbl.anchor_left = 0.06
	toast_lbl.anchor_right = 0.94
	toast_lbl.offset_top = -52
	toast_lbl.offset_bottom = 52
	toast_lbl.rotation_degrees = -8.0
	toast_lbl.add_theme_color_override("font_outline_color", Color("#5a3208"))
	toast_lbl.add_theme_constant_override("outline_size", 12)
	toast_lbl.add_theme_color_override("font_shadow_color", Color(0.2, 0.1, 0.0, 0.35))
	toast_lbl.add_theme_constant_override("shadow_offset_y", 4)
	toast_lbl.visible = false
	toast_lbl.z_index = 20
	toast_lbl.pivot_offset = Vector2(0, 0)
	root.add_child(toast_lbl)

	fx = Control.new()
	fx.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 30
	root.add_child(fx)
	fx.draw.connect(_draw_fx)


func _build_overlays(root: Control) -> void:
	overlay_settings = _make_sheet("Settings")
	var s_col := VBoxContainer.new()
	s_col.set_anchors_preset(PRESET_CENTER)
	s_col.offset_left = -180
	s_col.offset_right = 180
	s_col.offset_top = -180
	s_col.offset_bottom = 180
	s_col.add_theme_constant_override("separation", 16)
	overlay_settings.add_child(s_col)
	var home := _ghost_button("Home")
	home.pressed.connect(func():
		_abandon_run("quit")
		_close_overlays()
		_go_to_menu()
	)
	s_col.add_child(home)
	mute_btn = _ghost_button("Sound on")
	mute_btn.pressed.connect(_toggle_mute)
	s_col.add_child(mute_btn)
	var restart := _ghost_button("Restart")
	restart.pressed.connect(_start_game)
	s_col.add_child(restart)
	var privacy := _ghost_button("Privacy policy")
	privacy.pressed.connect(func(): OS.shell_open(AdsConfig.PRIVACY_POLICY_URL))
	s_col.add_child(privacy)
	var close_s := _ghost_button("Close")
	close_s.pressed.connect(_close_overlays)
	s_col.add_child(close_s)
	root.add_child(overlay_settings)

	overlay_dead = _make_sheet("Tray full")
	var d_col := VBoxContainer.new()
	d_col.set_anchors_preset(PRESET_CENTER)
	d_col.offset_left = -280
	d_col.offset_right = 280
	d_col.offset_top = -280
	d_col.offset_bottom = 300
	d_col.add_theme_constant_override("separation", 14)
	overlay_dead.add_child(d_col)
	d_col.add_child(_label("Tray is full", font_bold, 26, Color(1, 1, 1, 0.78)))
	dead_sub = _label("0", font_black, 92, Color.WHITE)
	dead_sub.add_theme_color_override("font_shadow_color", Color(0.09, 0.14, 0.38, 0.55))
	dead_sub.add_theme_constant_override("shadow_offset_y", 6)
	d_col.add_child(dead_sub)
	var revive := _gold_button("Watch to continue", 28)
	revive.custom_minimum_size = Vector2(0, 76)
	revive.pressed.connect(_revive)
	d_col.add_child(revive)
	var endb := _ghost_button("End run")
	endb.pressed.connect(_finish_run)
	d_col.add_child(endb)
	var what := _ghost_button("What happened?")
	what.pressed.connect(_show_explain)
	d_col.add_child(what)
	root.add_child(overlay_dead)

	overlay_explain = _make_sheet("What happened?")
	var e_scroll := ScrollContainer.new()
	e_scroll.set_anchors_preset(PRESET_FULL_RECT)
	e_scroll.offset_left = 36
	e_scroll.offset_right = -36
	e_scroll.offset_top = 36
	e_scroll.offset_bottom = -100
	overlay_explain.add_child(e_scroll)
	explain_body = VBoxContainer.new()
	explain_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	explain_body.add_theme_constant_override("separation", 16)
	e_scroll.add_child(explain_body)
	var close_e := _ghost_button("Close")
	close_e.set_anchors_preset(PRESET_BOTTOM_WIDE)
	close_e.anchor_top = 1.0
	close_e.offset_left = 80
	close_e.offset_right = -80
	close_e.offset_top = -88
	close_e.offset_bottom = -24
	close_e.pressed.connect(func(): _show_overlay(overlay_explain, false))
	overlay_explain.add_child(close_e)
	root.add_child(overlay_explain)

	overlay_about = _make_sheet("About")
	var a_col := VBoxContainer.new()
	a_col.set_anchors_preset(PRESET_FULL_RECT)
	a_col.offset_left = 48
	a_col.offset_right = -48
	a_col.offset_top = 48
	a_col.offset_bottom = -110
	a_col.add_theme_constant_override("separation", 14)
	overlay_about.add_child(a_col)
	a_col.add_child(_label("Trey", font_black, 48, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
	var about_body := "Tap uncovered tiles into the 7-slot tray. Three of a kind clear.\n\n"
	if AdsConfig.is_fair_play():
		about_body += "Watch a short ad to continue after a full tray. An interstitial may appear between runs, no more often than once every couple of minutes. Difficulty starts easier, then plays fair — the board is not secretly rigged around ads.\n\nAds are served by Google AdMob. See the privacy policy in Settings."
	else:
		about_body += "Ads in this demo are simulated — nothing is for sale, and nothing leaves your device.\n\nThe difficulty follows a local “ad harvest” loop: easier while you are under your usual run, then a push past your high score, then a stuffed tray and a watch-to-continue offer."
	about_body += "\n\nOriginal game. Not affiliated with Block Blast or any commercial title. Look is original artwork inspired by bright puzzle cubes, not copied assets."
	var about_txt := _label(about_body, font_bold, 22, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
	about_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about_txt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	a_col.add_child(about_txt)
	var close_a := _ghost_button("Close")
	close_a.set_anchors_preset(PRESET_BOTTOM_WIDE)
	close_a.anchor_top = 1.0
	close_a.offset_left = 80
	close_a.offset_right = -80
	close_a.offset_top = -88
	close_a.offset_bottom = -24
	close_a.pressed.connect(func(): _show_overlay(overlay_about, false))
	overlay_about.add_child(close_a)
	root.add_child(overlay_about)

	overlay_ad = _make_sheet("Simulated ad")
	overlay_ad.name = "Ad"
	root.add_child(overlay_ad)


func _make_sheet(title: String) -> Control:
	var c := Control.new()
	c.visible = false
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.16, 0.62)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	c.add_child(dim)
	var panel := Panel.new()
	panel.set_anchors_preset(PRESET_CENTER)
	panel.anchor_left = 0.08
	panel.anchor_right = 0.92
	panel.anchor_top = 0.16
	panel.anchor_bottom = 0.86
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#2a3360")
	sb.set_corner_radius_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	c.add_child(panel)
	# Move later children onto the panel by returning a wrapper that is the panel's parent...
	# Simpler: return c, and callers add to c (full-screen). Offset their content.
	c.set_meta("title", title)
	return c


func _show_overlay(which: Control, on: bool) -> void:
	which.visible = on
	which.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


func _close_overlays() -> void:
	for c in [overlay_settings, overlay_dead, overlay_explain, overlay_about]:
		if c:
			_show_overlay(c, false)


func _show_screen(name: String) -> void:
	screen = name
	menu_layer.visible = name == "menu"
	play_layer.visible = name == "play"


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count == 3:
			out = "," + out
			count = 0
		out = s[i] + out
		count += 1
	return out


func _refresh_scores(animate: bool = true) -> void:
	var hs := maxi(brain.get_high_score(), score if screen == "play" else 0)
	if best_lbl:
		best_lbl.text = _fmt(hs)
	var stored := brain.get_high_score()
	if menu_best:
		menu_best.text = ("Best " + _fmt(stored)) if stored else "No runs yet"
	if not animate:
		shown_score = score
		if score_lbl:
			score_lbl.text = _fmt(int(shown_score))


func _rnd() -> Callable:
	if not brain.run.is_empty() and brain.run.has("rnd"):
		return brain.run.rnd
	return Callable(self, "_math_rand")


func _math_rand() -> float:
	return randf()


func _current_policy() -> String:
	return brain.policy({ "trayCount": tray.size() })


func _abandon_run(reason: String) -> void:
	if not over and not brain.run.is_empty():
		brain.note_game_over(score, reason)
		over = true


func _go_to_menu() -> void:
	# Interstitial only on natural breaks, frequency-capped, never right after a rewarded ad.
	if AdService.is_live():
		AdService.maybe_show_interstitial(func() -> void:
			_show_screen("menu")
			_refresh_scores(false)
		)
	else:
		_show_screen("menu")
		_refresh_scores(false)


func _start_game() -> void:
	_abandon_run("restart")
	_close_overlays()
	brain.start_run()
	tiles.clear()
	for n in nodes.values():
		if is_instance_valid(n):
			n.queue_free()
	nodes.clear()
	tray.clear()
	score = 0
	shown_score = 0
	combo = 0
	dry = 0
	wave = 1
	over = false
	busy = false
	last_pick_at = 0
	_show_screen("play")
	_deal_wave()
	_refresh_scores(false)
	_paint_tray()
	await get_tree().process_frame
	_layout_pile()


func _deal_wave() -> void:
	var policy := _current_policy()
	tiles = Layout.generate_wave(wave, policy, _rnd())
	pile_bounds = Layout.bounds_of(tiles)
	_build_pile()
	_maybe_rig()
	_refresh_free()
	_layout_pile()
	_play_deal_anims()


func _build_pile() -> void:
	for n in nodes.values():
		if is_instance_valid(n):
			n.queue_free()
	nodes.clear()
	for child in pile.get_children():
		child.queue_free()
	for tile in tiles:
		var tv := TileView.new()
		tv.setup(tile.id, tile.type)
		tv.position = Vector2(tile.x, tile.y)
		tv.z_index = int(tile.z)
		tv.tapped.connect(_on_tile_tapped)
		pile.add_child(tv)
		nodes[tile.id] = tv


func _refresh_free() -> void:
	for tile in tiles:
		if tile.get("gone", false):
			continue
		var n: TileView = nodes.get(tile.id)
		if n == null:
			continue
		var free := Layout.is_free(tile, tiles)
		n.set_visual(tile.type, not free)
		n.z_index = int(tile.z)
		n.mouse_filter = Control.MOUSE_FILTER_STOP if free else Control.MOUSE_FILTER_IGNORE


func _layout_pile() -> void:
	if board_wrap == null or board == null:
		return
	var avail := board_wrap.size
	if avail.x < 8 or avail.y < 8:
		return
	var pad := 18.0
	var bw: float = maxf(pile_bounds.x, 1.0)
	var bh: float = maxf(pile_bounds.y, 1.0)
	var scale := minf((avail.x - pad * 2.0) / bw, (avail.y - pad * 2.0) / bh)
	scale_pile = scale
	var board_size := Vector2(bw * scale + pad * 2.0, bh * scale + pad * 2.0)
	board.size = board_size
	board.position = (avail - board_size) * 0.5
	board.queue_redraw()
	pile.position = Vector2(pad, pad)
	pile.scale = Vector2(scale, scale)
	pile.size = pile_bounds


func _maybe_rig() -> void:
	var policy := _current_policy()
	if policy in ["fair", "boost", "under_hs", "help", "stuff", "punish_fast", "punish_over", "death"]:
		var changed := Layout.rig_board(tiles, tray, policy, _rnd())
		if changed:
			for t in tiles:
				if t.get("gone", false):
					continue
				var n: TileView = nodes.get(t.id)
				if n:
					n.position = Vector2(t.x, t.y)
					n.z_index = int(t.z)
					n.set_visual(t.type, not Layout.is_free(t, tiles))


func _tray_counts() -> Dictionary:
	var m := {}
	for id in tray:
		m[id] = int(m.get(id, 0)) + 1
	return m


func _pending_clear_count() -> int:
	var rem := 0
	for n in _tray_counts().values():
		if int(n) >= 3:
			rem += 3 * int(int(n) / 3)
	return rem


func _live_counts() -> Dictionary:
	var m := _tray_counts()
	for k in m.keys():
		if int(m[k]) >= 3:
			m[k] = int(m[k]) % 3
	return m


func _can_accept(type: String) -> bool:
	var live := _live_counts()
	var live_len := 0
	for v in live.values():
		live_len += int(v)
	if live_len < TRAY_SIZE:
		return true
	return int(live.get(type, 0)) == 2


func _play_deal_anims() -> void:
	var order := tiles.duplicate()
	order.sort_custom(func(a, b):
		if float(a.y) == float(b.y):
			return float(a.x) < float(b.x)
		return float(a.y) < float(b.y)
	)
	var n := maxi(1, order.size())
	var step := minf(0.012, 0.40 / float(n))
	var last_delay := 0.0
	busy = true
	for i in range(order.size()):
		var tile: Dictionary = order[i]
		var tv: TileView = nodes.get(tile.id)
		if tv:
			tv.play_deal(float(i) * step, Vector2(tile.x, tile.y))
			last_delay = float(i) * step
	get_tree().create_timer(last_delay + 0.36).timeout.connect(func() -> void:
		if not over:
			busy = false
	)


func _paint_tray(clearing_type: String = "", land_index: int = -1) -> void:
	var counts := _tray_counts()
	var prev: Array = []
	if clearing_type == "":
		for i in range(TRAY_SIZE):
			var sl: TraySlot = slot_nodes[i]
			if sl.type_id != "":
				prev.append({ "type": sl.type_id, "x": sl.global_position.x, "used": false })
	var mid_x := 0.0
	if clearing_type != "":
		var first := -1
		var last := -1
		for i in range(mini(tray.size(), TRAY_SIZE)):
			if tray[i] == clearing_type:
				if first == -1:
					first = i
				last = i
		if first >= 0:
			var a: Control = slot_nodes[first]
			var b: Control = slot_nodes[last]
			mid_x = (a.global_position.x + b.global_position.x + b.size.x) * 0.5
	for i in range(TRAY_SIZE):
		var slot: TraySlot = slot_nodes[i]
		if i >= tray.size():
			slot.clear_chip()
			continue
		var typ: String = tray[i]
		var pair := typ != "" and clearing_type == "" and int(counts.get(typ, 0)) == 2
		var do_land := land_index == i and clearing_type == ""
		var do_clear := typ == clearing_type and typ != ""
		var slide_from := 0.0
		var squeeze_x := 0.0
		if do_clear:
			squeeze_x = (mid_x - (slot.global_position.x + slot.size.x * 0.5)) * 0.45
		elif not do_land:
			for p in prev:
				if p["type"] == typ and not bool(p["used"]):
					p["used"] = true
					slide_from = float(p["x"]) - slot.global_position.x
					break
		slot.set_chip(typ, pair, do_land, do_clear, slide_from, squeeze_x)


func _find_tile(id: String) -> Dictionary:
	for t in tiles:
		if t.id == id:
			return t
	return {}


func _on_tile_tapped(id: String) -> void:
	if over or busy:
		return
	var tile := _find_tile(id)
	if tile.is_empty() or tile.get("gone", false) or not Layout.is_free(tile, tiles):
		return
	_pick_tile(tile)


func _insert_index(type: String) -> int:
	var last := -1
	for i in range(tray.size()):
		if tray[i] == type:
			last = i
	return tray.size() if last == -1 else last + 1


func _haptic(ms: int) -> void:
	if bool(brain.store.get("vibrationOff", false)):
		return
	Input.vibrate_handheld(ms)


func _pick_tile(tile: Dictionary) -> void:
	if not _can_accept(tile.type):
		_end_run("tray-full")
		return
	var insert_at := _insert_index(tile.type)
	var node: TileView = nodes.get(tile.id)
	var from_global := node.global_position + node.size * scale_pile * 0.5 if node else Vector2.ZERO
	tile.gone = true
	if insert_at == tray.size():
		tray.append(tile.type)
	else:
		tray.insert(insert_at, tile.type)
	var now_ms := Time.get_ticks_msec()
	var interval := (now_ms - last_pick_at) if last_pick_at else 2000
	last_pick_at = now_ms
	_haptic(12)
	busy = true
	if node:
		var dest_slot: Control = slot_nodes[mini(insert_at, TRAY_SIZE - 1)]
		var dest := dest_slot.global_position + dest_slot.size * 0.5
		var flyer := TileView.new()
		flyer.setup("fly", tile.type)
		flyer.set_visual(tile.type, false)
		flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flyer.size = node.size * scale_pile
		flyer.pivot_offset = flyer.size * 0.5
		flyer.global_position = node.global_position
		flyer.z_index = 80
		add_child(flyer)
		node.visible = false
		var p0 := flyer.global_position + flyer.size * 0.5
		var p1 := dest
		var mid := (p0 + p1) * 0.5
		mid.y -= minf(90.0, absf(p1.y - p0.y) * 0.4 + 52.0)
		var tw := create_tween()
		tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(flyer):
				return
			var e := u * u * (3.0 - 2.0 * u)
			var a := p0.lerp(mid, e)
			var b := mid.lerp(p1, e)
			var pos := a.lerp(b, e)
			flyer.global_position = pos - flyer.size * 0.5
			var sc := 1.0 - 0.22 * e
			flyer.scale = Vector2(sc, sc)
		, 0.0, 1.0, FLY_SEC)
		tw.tween_callback(func():
			if is_instance_valid(flyer):
				flyer.queue_free()
			if is_instance_valid(node):
				node.queue_free()
			nodes.erase(tile.id)
			_resolve_tray(interval, insert_at)
		)
	else:
		_resolve_tray(interval, insert_at)


func _resolve_tray(interval: int, insert_at: int) -> void:
	var counts := _tray_counts()
	var cleared := ""
	for type in counts.keys():
		if int(counts[type]) >= 3:
			cleared = type
			break
	if cleared != "":
		_paint_tray(cleared, -1)
		var color := Types.color_of(cleared)
		for i in range(mini(tray.size(), TRAY_SIZE)):
			if tray[i] == cleared:
				var sl: Control = slot_nodes[i]
				_burst_at(sl.global_position + sl.size * 0.5, color, 14)
		_shake()
		var next_combo := (combo + 1) if dry == 0 and combo >= 1 else 1
		var gained := (30 + 10 * maxi(0, next_combo - 1)) * maxi(1, next_combo)
		_haptic(28 if next_combo >= 3 else 18)
		var finish := func() -> void:
			var removed := 0
			var next: Array = []
			for id in tray:
				if id == cleared and removed < 3:
					removed += 1
					continue
				next.append(id)
			tray = next
			_paint_tray()
			combo = next_combo
			dry = 0
			score += gained
			if not brain.run.is_empty():
				brain.run.score = score
			brain.note_placement(score, combo, interval)
			Sfx.clear(combo)
			if tray_row:
				_float_pts(gained, tray_row.global_position + Vector2(tray_row.size.x * 0.5, 8))
			_toast(_combo_word(combo))
			busy = false
			_after_move()
		get_tree().create_timer(CLEAR_SEC).timeout.connect(finish)
	else:
		_paint_tray("", insert_at)
		dry += 1
		combo = 0
		score += 1
		if not brain.run.is_empty():
			brain.run.score = score
		brain.note_placement(score, 0, interval)
		Sfx.place()
		var near := tray.size() >= 6
		if near:
			for n in _tray_counts().values():
				if int(n) == 2:
					_toast("So close!")
					Sfx.tease()
					break
		busy = false
		_after_move()


func _remaining() -> Array:
	var out: Array = []
	for t in tiles:
		if not t.get("gone", false):
			out.append(t)
	return out


func _after_move() -> void:
	_refresh_scores()
	if _remaining().is_empty():
		score += 200
		if not brain.run.is_empty():
			brain.run.score = score
		Sfx.all_clear()
		_haptic(30)
		_toast("Clear")
		if tray_row:
			_float_pts(200, tray_row.global_position + Vector2(tray_row.size.x * 0.5, 8))
		wave += 1
		_refresh_scores()
		_deal_wave()
		return
	_maybe_rig()
	_refresh_free()
	var live_len := tray.size() - _pending_clear_count()
	if live_len >= TRAY_SIZE:
		var free := Layout.free_tiles(tiles)
		var ok := false
		for t in free:
			if _can_accept(t.type):
				ok = true
				break
		if not ok:
			_end_run("tray-full")


func _end_run(reason: String) -> void:
	if over:
		return
	over = true
	busy = false
	Sfx.dead()
	_haptic(40)
	brain.note_game_over(score, reason)
	_refresh_scores(false)
	dead_sub.text = _fmt(score)
	for tile in tiles:
		if tile.get("gone", false):
			continue
		var n: TileView = nodes.get(tile.id)
		if n:
			n.set_dead(true)
	if board:
		var home := board.position
		var tw := create_tween()
		tw.tween_method(func(u: float) -> void:
			if is_instance_valid(board):
				board.position = home + Vector2(sin(u * 42.0) * 8.0 * (1.0 - u), 0)
		, 0.0, 1.0, 0.32)
		tw.tween_callback(func() -> void:
			if is_instance_valid(board):
				board.position = home
		)
	_show_overlay(overlay_dead, true)


func _revive() -> void:
	_show_overlay(overlay_dead, false)
	var ad: Dictionary = brain.peek_ad()
	var grant := func() -> void:
		var result := brain.on_revive_accepted()
		score = int(result.score)
		over = false
		busy = false
		if tray.size() > 3:
			tray = tray.slice(0, tray.size() - 3)
		else:
			tray.clear()
		if not brain.run.is_empty():
			brain.run.deathDealt = false
		for n in nodes.values():
			if is_instance_valid(n):
				n.set_dead(false)
		_paint_tray()
		_maybe_rig()
		Layout.rig_board(tiles, tray, "help", _rnd())
		_refresh_free()
		_refresh_scores()
	if AdService.is_live():
		AdService.show_rewarded(func(earned: bool) -> void:
			if earned:
				grant.call()
			else:
				_show_overlay(overlay_dead, true)
		)
	else:
		# Web / desktop demo: simulated ad. Closing it still grants the continue.
		_play_ad(ad, func(_skipped: bool) -> void:
			grant.call()
		)


func _finish_run() -> void:
	brain.on_revive_declined()
	_show_overlay(overlay_dead, false)
	_go_to_menu()


func _show_explain() -> void:
	for c in explain_body.get_children():
		c.queue_free()
	var info := brain.explain()
	for line in info.lines:
		var t := _label(str(line.title), font_black, 26, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		explain_body.add_child(t)
		var b := _label(str(line.body), font_bold, 20, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		explain_body.add_child(b)
	_show_overlay(overlay_explain, true)


func _toggle_mute() -> void:
	var next := not Sfx.is_muted()
	Sfx.set_muted(next)
	brain.set_muted(next)
	_update_mute()


func _update_mute() -> void:
	if mute_btn:
		mute_btn.text = "Sound off" if Sfx.is_muted() else "Sound on"


func _combo_word(n: int) -> String:
	if n <= 1:
		return "Good!"
	if n == 2:
		return "Great!"
	if n == 3:
		return "Excellent!"
	return "Unbelievable!"


func _toast(text: String) -> void:
	toast_text = text
	toast_t = 1.05
	if toast_lbl:
		toast_lbl.text = text
		toast_lbl.visible = true
		toast_lbl.modulate.a = 1.0
		toast_lbl.pivot_offset = toast_lbl.size * 0.5
		toast_lbl.scale = Vector2(0.42, 0.42)
		var tw := create_tween()
		tw.tween_property(toast_lbl, "scale", Vector2(1.1, 1.1), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(toast_lbl, "scale", Vector2.ONE, 0.12)


func _shake() -> void:
	shake_t = 0.28


func _burst_at(global_pt: Vector2, color: Color, n: int = 10) -> void:
	var local := fx.get_global_transform().affine_inverse() * global_pt if fx else global_pt
	n = mini(n, 14)
	for i in range(n):
		var a := TAU * float(i) / float(n) + randf() * 0.35
		var sp := 110.0 + randf() * 160.0
		particles.append({
			"kind": "shard",
			"x": local.x, "y": local.y,
			"vx": cos(a) * sp, "vy": sin(a) * sp - 80.0,
			"life": 1.0, "decay": 1.15 + randf() * 0.55,
			"size": 6.0 + randf() * 6.0, "color": color,
			"rot": randf() * TAU, "vr": (randf() - 0.5) * 10.0,
		})
	for i in range(6):
		var a2 := randf() * TAU
		var sp2 := 70.0 + randf() * 120.0
		particles.append({
			"kind": "spark",
			"x": local.x, "y": local.y,
			"vx": cos(a2) * sp2, "vy": sin(a2) * sp2 - 90.0,
			"life": 1.0, "decay": 1.4 + randf() * 0.5,
			"size": 5.0 + randf() * 3.0, "color": Color("#ffe27a"),
			"rot": 0.0, "vr": 0.0,
		})
	if particles.size() > 56:
		particles = particles.slice(particles.size() - 56)
	if fx:
		fx.queue_redraw()


func _tick_particles(delta: float) -> void:
	if particles.is_empty():
		return
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.x += float(p.vx) * delta
		p.y += float(p.vy) * delta
		p.vy = float(p.vy) + 300.0 * delta
		p.rot = float(p.get("rot", 0.0)) + float(p.get("vr", 0.0)) * delta
		p.life = float(p.life) - float(p.decay) * delta
		if float(p.life) <= 0.0:
			particles.remove_at(i)
		else:
			particles[i] = p
	if fx:
		fx.queue_redraw()


func _draw_fx() -> void:
	for p in particles:
		var c: Color = p.color
		c.a = clampf(float(p.life), 0.0, 1.0)
		var s := float(p.size) * (0.5 + float(p.life) * 0.5)
		var pos := Vector2(p.x, p.y)
		if str(p.get("kind", "shard")) == "spark":
			fx.draw_rect(Rect2(pos.x - s, pos.y - 1.2, s * 2.0, 2.4), c)
			fx.draw_rect(Rect2(pos.x - 1.2, pos.y - s, 2.4, s * 2.0), c)
		else:
			var xf := Transform2D(float(p.get("rot", 0.0)), pos)
			fx.draw_set_transform_matrix(xf)
			fx.draw_rect(Rect2(Vector2(-s * 0.5, -s * 0.35), Vector2(s, s * 0.7)), c)
			fx.draw_set_transform_matrix(Transform2D.IDENTITY)
	for f in floaters:
		var c2 := Color(1, 1, 1, clampf(float(f.life), 0, 1))
		fx.draw_string(font_black, Vector2(f.x, f.y), f.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 32, c2)


func _float_pts(n: int, global_pt: Vector2) -> void:
	var local := fx.get_global_transform().affine_inverse() * global_pt if fx else global_pt
	floaters.append({ "x": local.x, "y": local.y, "life": 1.0, "text": "+" + _fmt(n) })


func _tick_floaters(delta: float) -> void:
	if floaters.is_empty():
		return
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f.y = float(f.y) - 50.0 * delta
		f.life = float(f.life) - delta * 1.4
		if float(f.life) <= 0.0:
			floaters.remove_at(i)
		else:
			floaters[i] = f
	if fx:
		fx.queue_redraw()


func _play_ad(ad: Dictionary, cb: Callable) -> void:
	# Rebuild the ad card each time.
	for child in overlay_ad.get_children():
		if child is Panel or child is VBoxContainer or child is ColorRect:
			pass
	# Clear previous card (keep dim from _make_sheet: first child is dim).
	var keep := overlay_ad.get_child(0)
	for child in overlay_ad.get_children():
		if child != keep:
			child.queue_free()
	var tier := str(ad.get("id", "standard"))
	var pool: Array = []
	for c in CREATIVES:
		if c.value == tier:
			pool.append(c)
	if pool.is_empty():
		pool = CREATIVES.duplicate()
	var creative: Dictionary = pool[randi() % pool.size()]
	ad_duration = float(ad.get("seconds", 8))
	ad_can_skip_at = ad_duration if tier == "premium" else minf(3.0, ad_duration)
	ad_elapsed = 0.0
	var card := Panel.new()
	card.set_anchors_preset(PRESET_CENTER)
	card.anchor_left = 0.08
	card.anchor_right = 0.92
	card.anchor_top = 0.22
	card.anchor_bottom = 0.78
	var sb := StyleBoxFlat.new()
	sb.bg_color = creative.tone
	sb.set_corner_radius_all(24)
	card.add_theme_stylebox_override("panel", sb)
	overlay_ad.add_child(card)
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_FULL_RECT)
	col.offset_left = 28
	col.offset_right = -28
	col.offset_top = 28
	col.offset_bottom = -28
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)
	var kicker := _label("Simulated ad · nothing is for sale", font_bold, 16, Color(0.15, 0.12, 0.1, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(kicker)
	col.add_child(_label(str(creative.title), font_black, 40, Color(0.12, 0.1, 0.08), HORIZONTAL_ALIGNMENT_LEFT))
	var line := _label(str(creative.line), font_bold, 22, Color(0.15, 0.12, 0.1, 0.85), HORIZONTAL_ALIGNMENT_LEFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(line)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.15)
	bar_bg.custom_minimum_size = Vector2(0, 10)
	col.add_child(bar_bg)
	ad_bar = ColorRect.new()
	ad_bar.color = Color(0.12, 0.1, 0.08, 0.7)
	ad_bar.set_anchors_preset(PRESET_LEFT_WIDE)
	ad_bar.anchor_right = 1.0
	ad_bar.offset_right = 0
	ad_bar.pivot_offset = Vector2.ZERO
	ad_bar.scale = Vector2(0, 1)
	bar_bg.add_child(ad_bar)
	var legal := _label("Not a real advertisement. No product is for sale.", font_bold, 14, Color(0.15, 0.12, 0.1, 0.55), HORIZONTAL_ALIGNMENT_LEFT)
	legal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(legal)
	ad_skip = _ghost_button("Skip")
	ad_skip.visible = false
	ad_skip.add_theme_color_override("font_color", Color(0.12, 0.1, 0.08))
	ad_skip.pressed.connect(func(): _close_ad(true))
	col.add_child(ad_skip)
	ad_callback = cb
	ad_open = true
	_show_overlay(overlay_ad, true)


func _close_ad(skipped: bool) -> void:
	if not ad_open:
		return
	ad_open = false
	_show_overlay(overlay_ad, false)
	var cb := ad_callback
	ad_callback = Callable()
	if cb.is_valid():
		cb.call(skipped)


func _cmdline_value(flag: String) -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg == flag or arg.begins_with(flag + "="):
			if "=" in arg:
				return arg.split("=", true, 1)[1]
			return "1"
	return ""


func _maybe_auto_screenshot() -> void:
	var path := _cmdline_value("--screenshot")
	if path == "" or path == "1":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if _cmdline_value("--autoplay") != "":
		_start_game()
		await get_tree().create_timer(1.2).timeout
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
	get_tree().quit()



# --- decorative controls -------------------------------------------------

class CrownIcon extends Control:
	var _tex: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex = load("res://assets/ui/crown.png")

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if _tex:
			draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)


class GearButton extends Button:
	var _tex: Texture2D

	func _ready() -> void:
		flat = true
		text = ""
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_tex = load("res://assets/ui/gear.png")

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if _tex:
			var pad := size * 0.12
			draw_texture_rect(_tex, Rect2(pad, size - pad * 2.0), false)


class BoardFrame extends Control:
	var sparkles: Array = []

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Tight rounded navy board, closer to the official square cell well.
		BlockDraw.fill_round(self, r, 12.0, Color("#151a38"))
		BlockDraw.fill_round(self, r.grow(-3.0), 10.0, Color("#242c54"))
		# Small gold sparkles, original, scattered over the well.
		var inner := r.grow(-12.0)
		for s in sparkles:
			var p := Vector2(inner.position.x + float(s.x) * inner.size.x, inner.position.y + float(s.y) * inner.size.y)
			var gold := Color(1, 0.92, 0.45, float(s.a))
			var sz := float(s.s)
			draw_circle(p, sz * 0.45, gold)
			draw_line(p + Vector2(-sz, 0), p + Vector2(sz, 0), gold, 1.1)
			draw_line(p + Vector2(0, -sz), p + Vector2(0, sz), gold, 1.1)
