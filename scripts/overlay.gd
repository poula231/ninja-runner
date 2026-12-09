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
	for line in [[title, 80, color], [subtitle, 32, Color.WHITE]]:
		var l := Global.label(line[0], line[1], line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var first: Button
	for b in buttons:
		var btn := Global.button(b[0], b[1], 340)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(btn)
		if first == null:
			first = btn
	if first:
		first.grab_focus.call_deferred()
	_box.modulate.a = 0.0
	create_tween().tween_property(_box, "modulate:a", 1.0, 0.3)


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
