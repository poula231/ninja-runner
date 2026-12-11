extends CanvasLayer
# A centred panel used for pause and game over.

var on_pause_key := Callable()   # lets P / Esc close the pause menu
var _box: Control


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(title: String, subtitle: String, buttons: Array, color := Color(1, 0.86, 0.6)) -> void:
	close()
	_box = ColorRect.new()
	_box.color = Color(0.03, 0.01, 0.07, 0.65)
	_box.size = Vector2(1280, 720)
	add_child(_box)
	var v := VBoxContainer.new()
	v.size = Vector2(1280, 720)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	_box.add_child(v)
	var lines: Array = [[title, 84, color]]
	if subtitle != "":
		lines.append([subtitle, 32, Color.WHITE])
	for line in lines:
		var l := Global.label(line[0], line[1], line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var first: Button
	for b in buttons:
		var btn := Global.button(b[0], b[1], 520, 80, 46)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(btn)
		if first == null:
			first = btn
	if first:
		first.grab_focus.call_deferred()
	_box.modulate.a = 0.0
	create_tween().tween_property(_box, "modulate:a", 1.0, 0.3)


# SETTINGS page: music and effects volume, full screen. `back` runs when the player leaves.
func open_settings(back: Callable) -> void:
	close()
	on_pause_key = back
	_box = ColorRect.new()
	_box.color = Color(0.03, 0.01, 0.07, 0.94)
	_box.size = Vector2(1280, 720)
	add_child(_box)
	var v := VBoxContainer.new()
	v.size = Vector2(1280, 720)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	_box.add_child(v)
	var t := Global.label("SETTINGS", 84, Color(1, 0.86, 0.6))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var first := _slider(v, "MUSIC", Global.music_vol, func(x):
		Global.music_vol = x
		Global.apply_settings())
	_slider(v, "EFFECTS", Global.sfx_vol, func(x):
		Global.sfx_vol = x
		Global.apply_settings()
		_tick_sound())
	var fs := Global.button("", func(): pass, 520, 80, 46)
	fs.text = "FULL SCREEN:  " + ("ON" if Global.fullscreen else "OFF")
	fs.pressed.connect(func():
		Global.set_fullscreen(not Global.fullscreen)
		fs.text = "FULL SCREEN:  " + ("ON" if Global.fullscreen else "OFF"))
	fs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(fs)
	var done := Global.button("BACK", func():
		Global.save()
		back.call(), 520, 80, 46)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(done)
	first.grab_focus.call_deferred()


var _last_tick := 0


func _tick_sound() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_tick > 160:
		_last_tick = now
		Global.sfx("crystal", -8.0, 1.2)


func _slider(parent: Control, text: String, value: float, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	var l := Global.label(text, 40, Color.WHITE)
	l.custom_minimum_size = Vector2(230, 0)
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.custom_minimum_size = Vector2(380, 44)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.12, 0.08, 0.2)
	back.set_corner_radius_all(8)
	back.content_margin_top = 10
	back.content_margin_bottom = 10
	back.border_color = Color(1, 0.86, 0.6, 0.5)
	back.set_border_width_all(2)
	var fill := back.duplicate()
	fill.bg_color = Color(1, 0.78, 0.35)
	sl.add_theme_stylebox_override("slider", back)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var img := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	for y in 40:
		for x in 40:
			var d := Vector2(x - 19.5, y - 19.5).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(19.0 - d, 0.0, 1.0)) if d > 14.0 else Color(1, 0.95, 0.8, 1.0) if d > 11.0 else Color(0.35, 0.2, 0.5, 1.0) if d < 19.0 else Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	sl.add_theme_icon_override("grabber", tex)
	sl.add_theme_icon_override("grabber_highlight", tex)
	sl.value_changed.connect(on_change)
	row.add_child(sl)
	var pct := Global.label("%d%%" % roundi(value * 100.0), 34, Color(1, 0.86, 0.6))
	pct.custom_minimum_size = Vector2(110, 0)
	sl.value_changed.connect(func(x): pct.text = "%d%%" % roundi(x * 100.0))
	row.add_child(pct)
	parent.add_child(row)
	return sl


func _unhandled_input(event: InputEvent) -> void:
	if on_pause_key.is_valid() and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		on_pause_key.call()


func close() -> void:
	on_pause_key = Callable()
	if _box:
		_box.queue_free()
		_box = null


func is_open() -> bool:
	return _box != null
